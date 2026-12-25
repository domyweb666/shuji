import Foundation
import HealthKit

/// 跟健康 App 拿資料（完整版第 6 項）。只讀走路步數和睡眠，不寫入；規則都在 Core/HealthSync.swift。
/// 什麼時候算：app 回到前景補算最近 7 天；另外請系統在有新資料時叫醒 app（系統不保證會叫）。
/// 沒有任何習慣交給健康 App 的時候，這裡完全不碰 HealthKit，也不會跳權限。
/// 健康 App 不會告訴 app「讀取」有沒有被允許：沒允許就是讀到空的，當成沒達標，那天照舊可以自己按。
@MainActor
final class HealthReader {
    static let shared = HealthReader()

    private let health: HKHealthStore? = HKHealthStore.isHealthDataAvailable() ? HKHealthStore() : nil
    /// 已經請系統盯著的種類（一種只掛一次）
    private var watching: Set<HealthKind> = []
    private var syncing = false
    /// 算到一半又有人叫：這一輪算完再算一次
    private var again = false

    private init() {}

    /// 這台裝置有沒有健康 App
    var available: Bool { health != nil }

    private static func sampleType(_ kind: HealthKind) -> HKSampleType {
        switch kind {
        case .steps: return HKQuantityType(.stepCount)
        case .sleep: return HKCategoryType(.sleepAnalysis)
        }
    }

    // MARK: 權限

    /// 選了種類才問，只問那一種、只要讀取。系統問過一次就不會再跳。
    /// 回 false 是這台裝置沒有健康 App 或問的過程出錯；使用者按了不允許這裡看不出來
    func ask(_ kind: HealthKind) async -> Bool {
        guard let health else { return false }
        let read: Set<HKObjectType> = [HealthReader.sampleType(kind)]
        let share: Set<HKSampleType> = []
        do {
            try await health.requestAuthorization(toShare: share, read: read)
            return true
        } catch {
            return false
        }
    }

    // MARK: 什麼時候算

    /// app 一開起來（含被系統在背景叫醒）：已經交給健康 App 的種類先掛上去，新資料來了才收得到
    func launched(_ store: Store) {
        guard health != nil else { return }
        watch(HealthSync.kinds(store.state))
    }

    /// 回到前景：等「買了沒」問完，補算最近 7 天
    func foreground(_ store: Store) async {
        guard health != nil, !HealthSync.kinds(store.state).isEmpty else { return }
        await Purchases.shared.ready()
        await sync(store)
    }

    /// 補算最近 7 天，達標的日子記下去。沒買完整版、沒有習慣交給健康 App 就不做
    func sync(_ store: Store) async {
        guard health != nil, Purchases.shared.can(.health) else { return }
        let kinds: Set<HealthKind> = HealthSync.kinds(store.state)
        guard !kinds.isEmpty else { return }
        if syncing {
            again = true
            return
        }
        syncing = true
        defer { syncing = false }
        repeat {
            again = false
            await pass(store, kinds: HealthSync.kinds(store.state))
        } while again
        watch(HealthSync.kinds(store.state))
    }

    private func pass(_ store: Store, kinds: Set<HealthKind>) async {
        var calendar = Calendar.current
        calendar.timeZone = store.timeZone()
        let today: DayKey = store.today
        var data = HealthData()
        if kinds.contains(.steps) {
            for day in HealthSync.days(today: today) {
                guard let window = HealthSync.stepWindow(day, calendar: calendar) else { continue }
                if let n = await steps(window) { data.steps[day] = n }
            }
        }
        if kinds.contains(.sleep), let range = HealthSync.sleepRange(today: today, calendar: calendar) {
            data.sleep = await sleep(range)
        }
        // 讀資料那一下可能換日了，用現在的今天再算
        let due: [HealthDue] = HealthSync.due(state: store.state, today: store.today, data: data, calendar: calendar)
        for item in due {
            store.recordExternal(habitId: item.habit, day: item.day, source: .health)
        }
    }

    // MARK: 讀

    /// 這段時間的步數總和。系統自己會把手機和手錶重複的那一段去掉
    private func steps(_ window: HealthSpan) async -> Double? {
        guard let health else { return nil }
        let predicate: NSPredicate = HKQuery.predicateForSamples(withStart: window.start, end: window.end,
                                                                 options: .strictStartDate)
        let type: HKQuantityType = HKQuantityType(.stepCount)
        return await withCheckedContinuation { (continuation: CheckedContinuation<Double?, Never>) in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate,
                                          options: .cumulativeSum) { _, result, _ in
                let sum: Double? = result?.sumQuantity()?.doubleValue(for: HKUnit.count())
                continuation.resume(returning: sum)
            }
            health.execute(query)
        }
    }

    /// 這段時間裡睡著的每一段（在床上但醒著的不算）。來源重疊的留給 HealthSync 去掉
    private func sleep(_ range: HealthSpan) async -> [HealthSpan] {
        guard let health else { return [] }
        let predicate: NSPredicate = HKQuery.predicateForSamples(withStart: range.start, end: range.end, options: [])
        let type: HKCategoryType = HKCategoryType(.sleepAnalysis)
        let asleep: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue,
        ]
        return await withCheckedContinuation { (continuation: CheckedContinuation<[HealthSpan], Never>) in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: HKObjectQueryNoLimit,
                                      sortDescriptors: nil) { _, samples, _ in
                var spans: [HealthSpan] = []
                for sample in samples ?? [] {
                    guard let s = sample as? HKCategorySample, asleep.contains(s.value) else { continue }
                    spans.append(HealthSpan(start: s.startDate, end: s.endDate))
                }
                continuation.resume(returning: spans)
            }
            health.execute(query)
        }
    }

    // MARK: 新資料來了叫我

    /// 請系統在這幾種有新資料時通知（app 開著馬上到；關著的時候系統看情況叫醒，不保證）
    private func watch(_ kinds: Set<HealthKind>) {
        guard let health else { return }
        for kind in kinds where !watching.contains(kind) {
            watching.insert(kind)
            let type: HKSampleType = HealthReader.sampleType(kind)
            let query = HKObserverQuery(sampleType: type, predicate: nil) { _, done, error in
                Task { @MainActor in
                    if error == nil, let store = Store.live {
                        await HealthReader.shared.sync(store)
                        // 在背景被叫醒的：等存檔寫完才跟系統說好了
                        Store.flush()
                    }
                    done()
                }
            }
            health.execute(query)
            health.enableBackgroundDelivery(for: type, frequency: .hourly) { _, _ in }
        }
    }
}
