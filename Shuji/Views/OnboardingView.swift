import SwiftUI

/// 還沒養的時候：一打開就是跟蛋對答，蛋坐在窗台上（TalkView）。沒有歡迎頁、沒有輪播
struct OnboardingView: View {
    @Environment(Store.self) private var store

    var body: some View {
        PlantFlow(prefill: store.state.queue.first ?? "")
    }
}

/// 養一個：跟蛋對答（選類別、選範本，題目都寫死在 app 裡），隨時可以改成自己填。首次設定、重新規劃、加一個共用
struct PlantFlow: View {
    /// 排隊的第一個：最小一步先帶好，從確認時間開始
    var prefill: String = ""
    /// 「不養了」之後關掉整頁。nil 是首次設定：沒地方回，回第 1 步重來
    var onExit: (() -> Void)? = nil
    var onDone: () -> Void = {}
    @State private var model = TalkModel()
    /// 有值就是自己填那兩格；答過的帶過去
    @State private var seed: TalkModel.ManualSeed? = nil
    @State private var loaded = false
    @State private var showRestore = false

    var body: some View {
        Group {
            if let seed {
                ManualPlantView(seed: seed, firstTime: onExit == nil, onBack: { self.seed = nil }, onCancel: quit,
                                onRestore: { showRestore = true }, onDone: onDone)
            } else {
                TalkView(model: model, firstTime: onExit == nil, onCancel: quit,
                         onManual: { seed = model.manualSeed }, onRestore: { showRestore = true }, onDone: onDone)
            }
        }
        .sheet(isPresented: $showRestore) { RestoreSheet() }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            #if DEBUG
            let demo = UserDefaults.standard.integer(forKey: "talkDemo")
            if demo > 0, onExit == nil {
                model = TalkModel.demo(demo)
                return
            }
            #endif
            if !prefill.isEmpty, !model.hasAnswers { model.start(floor: prefill) }
        }
    }

    /// 不養了：整頁關掉；首次設定回到第 1 步，什麼都清掉
    private func quit() {
        if let onExit {
            onExit()
            return
        }
        seed = nil
        model.restart()
        model.draft = ""
    }
}

/// 設定的「重新規劃習慣」：整頁蓋上來，種下去就回今天
struct ReplanView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PlantFlow(onExit: { dismiss() }, onDone: {
            // 設定在第二層（2026-12-22）：本來就在今天頁時換頁不會收掉第二層，自己收
            store.route = []
            store.page = 1
            dismiss()
        })
        .background(Theme.canvas.ignoresSafeArea())
        .environment(\.domyBottomInset, Sp.s8)
        .tint(Theme.accent)
    }
}

/// 今天頁切換選單的「加一個習慣」：整頁蓋上來，種下去時現在養的那些都留著，新的變成現在看的
struct AddHabitView: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PlantFlow(onExit: { dismiss() }, onDone: {
            store.route = []
            store.page = 1
            dismiss()
        })
        .background(Theme.canvas.ignoresSafeArea())
        .environment(\.domyBottomInset, Sp.s8)
        .tint(Theme.accent)
        .onAppear { store.addingHabit = true }
        .onDisappear { store.addingHabit = false }
    }
}

/// 跟蛋對答想下一個要養什麼：選類別、挑一個最小的，放進排隊，不動現在養著的
struct NextHabitSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var model = TalkModel()

    var body: some View {
        TalkView(model: model, queueOnly: true, onCancel: { dismiss() }, onDone: { dismiss() })
            .padding(.top, Sp.s3)
            .fullSheet()
            .tint(Theme.accent)
    }
}

/// 自己填：最小一步、掛在哪個瞬間後面，兩格，從空白填，免費。對答裡答過的帶過來；天數一律當中等難度。
/// 頂列跟對答同一種：左上「上一步」、中間兩個點、右上「取消」
struct ManualPlantView: View {
    @Environment(Store.self) private var store
    private let seed: TalkModel.ManualSeed
    /// 首次設定：第 2 步不放健康 App 那一列（新手先不看要付費的東西）
    private let firstTime: Bool
    private let onBack: () -> Void
    private let onCancel: () -> Void
    private let onRestore: (() -> Void)?
    private let onDone: () -> Void
    @State private var step: Int
    @State private var floor: String
    @State private var trigger: String
    @State private var showUnfit = false
    @State private var quitting = false
    /// 第 2 步選的「讓健康 App 幫我記」；沒選是 nil。開始養之後才寫進習慣
    @State private var health: HealthLink? = nil
    @FocusState private var focus: Field?

    enum Field { case floor, trigger }

    init(seed: TalkModel.ManualSeed, firstTime: Bool = false, onBack: @escaping () -> Void,
         onCancel: @escaping () -> Void, onRestore: (() -> Void)?, onDone: @escaping () -> Void) {
        self.seed = seed
        self.firstTime = firstTime
        self.onBack = onBack
        self.onCancel = onCancel
        self.onRestore = onRestore
        self.onDone = onDone
        _step = State(initialValue: seed.floor.isEmpty ? 1 : 2)
        _floor = State(initialValue: seed.floor)
        _trigger = State(initialValue: seed.trigger)
    }

    private var floorValue: String { floor.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var triggerValue: String { trigger.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            FlowTopBar(current: step, total: 2) {
                RoundIconButton("chevron.left", label: "上一步") { back() }
            } right: {
                RoundIconButton("xmark", label: "取消") { cancel() }
            }
            Group {
                if step == 1 { stepOne } else { stepTwo }
            }
        }
        .background(Theme.canvas.ignoresSafeArea())
        .sheet(isPresented: $showUnfit) { UnfitSheet() }
        .quitConfirm($quitting) { onCancel() }
    }

    private func back() {
        focus = nil
        if step == 2 { step = 1 } else { onBack() }
    }

    /// 答過或打過字才問一次「不種了」
    private func cancel() {
        focus = nil
        let typed = !seed.name.isEmpty || !floorValue.isEmpty || !triggerValue.isEmpty
        if typed { quitting = true } else { onCancel() }
    }

    /// 第 1 步打的那句，放在頁頂靠右的泡泡（第 2 項改法 2）
    @ViewBuilder
    private var said: some View {
        if !seed.name.isEmpty { AnswerBubble(text: seed.name) }
    }

    // MARK: 第 1 步

    private var stepOne: some View {
        DomyScreen {
            said
            DomyHeader(title: "養一個習慣", sub: "一次只養一個，養成了再養下一個。") { EmptyView() }
            VStack(alignment: .leading, spacing: Sp.s3) {
                fieldLabel("每天想多做的事，最小的那一步是？")
                bigInput("打開檔案寫一句", text: $floor, limit: 40, field: .floor)
                    .onSubmit { if canGoNext { goNext() } }
                Foot("小到最糟的一天也做得到，兩分鐘內做完。")
                if !store.state.queue.isEmpty {
                    Eyebrow("排隊中").padding(.top, Sp.s2)
                    ChipFlow(items: store.state.queue, accent: true, selected: floorValue) { floor = $0 }
                    Eyebrow("或從這些開始").padding(.top, Sp.s2)
                } else {
                    Eyebrow("從這些開始").padding(.top, Sp.s2)
                }
                ChipFlow(items: Phrases.floorExamples, selected: floorValue) { floor = $0 }
            }
            warnings(floor: floorValue, trigger: "")
            VStack(spacing: Sp.s2) {
                DomyButton("下一步", disabled: !canGoNext) { goNext() }
                if let onRestore {
                    DomyButton("從備份還原", variant: .quiet, size: .compact) { onRestore() }
                }
            }
        }
    }

    private var canGoNext: Bool { !floorValue.isEmpty && !Wording.isNegative(floorValue) }

    private func goNext() {
        step = 2
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { focus = .trigger }
    }

    // MARK: 第 2 步

    private var stepTwo: some View {
        DomyScreen {
            said
            DomyHeader(title: "掛在哪裡", sub: "找一個每天一定會發生的瞬間。") { EmptyView() }
            VStack(alignment: .leading, spacing: Sp.s3) {
                fieldLabel("「\(floorValue)」要接在每天哪個瞬間後面？")
                bigInput("起床喝完第一杯水", text: $trigger, limit: 30, field: .trigger)
                    .onSubmit { if !triggerValue.isEmpty { plant() } }
                Foot("一個瞬間，不是一段時間。「早上有空時」不算，「刷完牙」算。")
                ChipFlow(items: Phrases.triggerExamples, selected: triggerValue) { trigger = $0 }
                    .padding(.top, Sp.s2)
            }
            SwitchCard(trigger: triggerValue.isEmpty ? "＿＿" : triggerValue, floor: floorValue)
            if Wording.isFood(triggerValue) && !Wording.isFood(floorValue) {
                warnings(floor: "", trigger: triggerValue)
            }
            // 讓健康 App 幫我記（完整版第 6 項，HealthLinkRow.swift）：這裡只記著選了什麼，開始養才存
            if !firstTime {
                DomySection {
                    HealthLinkRow(link: health) { link in health = link }
                }
            }
            // 答完進今天頁是一顆蛋，做第一次才孵出來：最後一句先講
            Foot("做第一次，牠就孵出來。")
            DomyButton("開始養", disabled: triggerValue.isEmpty) { plant() }
        }
    }

    private func plant() {
        guard !floorValue.isEmpty, !triggerValue.isEmpty else { return }
        focus = nil
        Haptic.bloom()
        // 最小一步還是範本那一句，範本的名字和備案才跟著帶；改過就當作自己寫的。
        // 排隊裡同一句會在 Store.plant 拿掉；對手、擋開、犒賞那幾格由 HabitPresets 補上
        let kept: Bool = !seed.floor.isEmpty && floorValue == seed.floor
        store.plant(floor: floorValue, trigger: triggerValue,
                    estimatedDays: HabitDifficulty.medium.days,
                    name: kept ? seed.name : "", backup: kept ? seed.backup : "")
        // 選了健康 App：寫進剛開始養的那一個（Store.plant 之後 state.habit 就是它），今天已經達標就馬上記
        if let link = health {
            store.updateHabit { $0.health = link }
            let live: Store = store
            Task { @MainActor in
                await HealthReader.shared.sync(live)
            }
        }
        onDone()
    }

    // MARK: 零件

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .domyType(Ty.headline)
            .foregroundStyle(Theme.fg)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s1)
    }

    private func bigInput(_ placeholder: String, text: Binding<String>, limit: Int, field: Field) -> some View {
        TextField(placeholder, text: text)
            .focused($focus, equals: field)
            .submitLabel(.done)
            .autocorrectionDisabled()
            .onChange(of: text.wrappedValue) { _, v in
                if v.count > limit { text.wrappedValue = String(v.prefix(limit)) }
            }
            .font(Ty.title3.font.weight(.regular)) // 比一般輸入框大一級，越過 domyField 的字級
            .domyField(focused: focus == field)
    }

    /// 同原型 warnFor：否定句、太長、飲食體重
    @ViewBuilder
    private func warnings(floor fv: String, trigger tv: String) -> some View {
        let neg = Wording.isNegative(fv)
        let long = !neg && fv.count > 20
        let food = Wording.isFood(fv + tv)
        if neg || long || food {
            WarnBox {
                if neg { Text(Wording.negativeWarning) }
                else if long { Text(Wording.tooLongWarning) }
                if food {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Wording.foodWarning)
                        DomyButton("看說明", variant: .plain, size: .compact) { showUnfit = true }
                    }
                }
            }
        }
    }
}
