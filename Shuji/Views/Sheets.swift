import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct SheetCloseKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// 這張卡右上有沒有 xmark（有的話 SheetTitle 左右讓開，標題才不會壓到圓鈕）
    var domySheetHasClose: Bool {
        get { self[SheetCloseKey.self] }
        set { self[SheetCloseKey.self] = newValue }
    }
}

/// 底部彈出卡共用的外框：卡底是牆（Theme.wall，跟頁底同一面牆）、卡裡的卡是紙、左右 20、內容離卡上緣 24、區塊之間 16。
/// 整張卡要紙底的（例：牠的卡）不用這個外框，自己 .presentationBackground(Theme.paper) 再加 .environment(\.domyOnPaper, true)。
/// 只有兩種高度，都只有一個停點、都不顯示把手：
/// - 預設：照內容高（跳過單、回來卡、竹籃的一顆、種到一半的、自動問、同意頁、匯出備份）
/// - full: true：整頁 .large（開始四問與週報、不順的時候、回答三題、季稽核、讓開始更容易、從備份還原、不適合）
/// close: true 時右上一顆 xmark 圓鈕，按了關掉；給整頁的卡和卡裡沒有按鈕的卡用。closeLabel 給讀屏念。
/// 所有卡都還是能往下滑、點暗幕關掉。
struct SheetFrame<Content: View>: View {
    var full: Bool
    var close: Bool
    var closeLabel: String
    var content: Content
    /// 量到內容之前先給一個差不多的高度
    @State private var fitHeight: CGFloat = 320 // domy-ignore: 量到之前的起始值
    @Environment(\.dismiss) private var dismiss

    /// fit 是舊參數：現在預設就照內容高，留著讓舊呼叫照樣能編譯，傳什麼都一樣
    init(full: Bool = false, fit: Bool = false, close: Bool = false, closeLabel: String = "關掉",
         @ViewBuilder content: () -> Content) {
        self.full = full
        self.close = close
        self.closeLabel = closeLabel
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Sp.s4) { content }
                .padding(.horizontal, Sz.screenMargin)
                .padding(.top, Sp.s6)
                .padding(.bottom, full ? Sp.s4 : Sp.s8)
                .frame(maxWidth: Theme.contentMaxWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .background {
                    GeometryReader { geo in
                        Color.clear.onChange(of: geo.size.height, initial: true) { _, v in fitHeight = v }
                    }
                }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) {
            if close {
                RoundIconButton("xmark", label: closeLabel) { dismiss() }
                    .padding(.top, Sp.s4)
                    .padding(.trailing, Sz.screenMargin)
            }
        }
        .environment(\.domySheetHasClose, close)
        .environment(\.domyInSheet, true)
        .presentationDetents(detents)
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(Rd.xxl)
        .presentationBackground(Theme.wall)
        .tint(Theme.accent)
    }

    /// 一個停點：整頁或照量到的內容高
    private var detents: Set<PresentationDetent> {
        full ? [.large] : [.height(fitHeight)]
    }
}

extension View {
    /// 不用 SheetFrame 的整頁彈出卡：只給 .large、拿掉把手、圓角 24、卡底是牆（Theme.wall）。
    /// 套在 .sheet { } 裡那個畫面的最外層。
    func fullSheet() -> some View {
        self
            .environment(\.domyInSheet, true)
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(Rd.xxl)
            .presentationBackground(Theme.wall)
    }
}

/// 彈出卡標題只有一種：title2、置中。離卡上緣 24 由 SheetFrame 給（放在卡的第一個）。
/// 卡右上有 xmark 時，左右各讓出一顆圓鈕的寬，標題保持置中又不壓到圓鈕。
struct SheetTitle: View {
    var text: String
    @Environment(\.domySheetHasClose) private var hasClose
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .domyType(Ty.title2)
            .foregroundStyle(Theme.fg)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, hasClose ? Sz.iconButton + Sp.s2 : Sp.s1)
            .frame(maxWidth: .infinity)
            .accessibilityAddTraits(.isHeader)
    }
}

struct SheetNote: View {
    var text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.fg2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Sp.s1)
    }
}

// MARK: 跳過一次

/// 今天頁的跳過單：點一個理由就記好
struct SkipSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        // 照內容高；卡裡有按鈕，不加 xmark（往下滑、點暗幕關掉＝今天不跳過）
        SheetFrame {
            SkipPicker(title: "今天跳過，因為") { reason in
                Haptic.select()
                store.skip(day: store.today, reason: reason)
                dismiss()
            }
        }
    }
}

/// 兩欄理由，點一下就記；最下面「不說理由」也是點了就記
struct SkipPicker: View {
    var title: String
    var quiet = "不說理由"
    var pick: (String) -> Void
    @Environment(Store.self) private var store

    private var rows: [[String]] {
        let all = store.state.settings.skipReasons
        return stride(from: 0, to: all.count, by: 2).map { Array(all[$0..<min($0 + 2, all.count)]) }
    }

    var body: some View {
        // 標題到理由格 24（section），理由格到「不說理由」12（group）
        VStack(spacing: Sp.s6) {
            SheetTitle(title)
            VStack(spacing: Sp.s3) {
                if !rows.isEmpty {
                    VStack(spacing: Sp.s3) {
                        ForEach(rows, id: \.self) { row in
                            HStack(spacing: Sp.s3) {
                                ForEach(row, id: \.self) { r in reasonButton(r) }
                                if row.count == 1 { Color.clear.frame(maxWidth: .infinity, maxHeight: 0) } // domy-ignore: 單數格補空位
                            }
                        }
                    }
                }
                DomyButton(quiet, variant: .plain, fullWidth: true) { pick("") }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func reasonButton(_ r: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        return Button { pick(r) } label: {
            Text(r)
                .domyType(Ty.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(Theme.fg)
                .padding(.horizontal, Sp.s3)
                .frame(maxWidth: .infinity, minHeight: Sp.s8 * 2)
                .background(Theme.paper, in: shape)
                .contentShape(shape)
        }
        .buttonStyle(DomyPressStyle())
    }
}

/// 設定 → 跳過的理由
struct SkipReasonsView: View {
    @Environment(Store.self) private var store
    @State private var text = ""
    @FocusState private var focused: Bool

    private var reasons: [String] { store.state.settings.skipReasons }

    var body: some View {
        DomyScreen {
            DomySection {
                ForEach(reasons, id: \.self) { r in reasonRow(r) }
                if reasons.count < Settings.maxSkipReasons { addRow }
            }
        }
    }

    private func reasonRow(_ r: String) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: Sp.s3) {
                Text(r).domyType(Ty.body).foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                DomyButton("移除", variant: .quiet, size: .compact) {
                    Haptic.remove()
                    withAnimation(Feel.change) { store.removeSkipReason(r) }
                }
                .accessibilityLabel("移除 \(r)")
            }
            .padding(.leading, Sp.s4)
            .padding(.trailing, Sp.s2)
            .frame(minHeight: Sz.row)
            RowSep()
        }
    }

    private var addRow: some View {
        HStack(spacing: Sp.s2) {
            TextField("加一個理由", text: $text)
                .focused($focused)
                .submitLabel(.done)
                .onSubmit { add() }
                .onChange(of: text) { _, v in
                    if v.count > Settings.maxSkipReasonLength { text = String(v.prefix(Settings.maxSkipReasonLength)) }
                }
                .domyField(focused: focused)
            DomyButton("加入", size: .compact, disabled: text.trimmingCharacters(in: .whitespaces).isEmpty) { add() }
        }
        .padding(Sp.s4)
    }

    private func add() {
        withAnimation(Feel.change) {
            _ = store.addSkipReason(text)
        }
        text = ""
    }
}

// MARK: 月曆點一天

struct DaySheet: View {
    var day: DayKey
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var skipping = false

    private var log: DayLog? { store.state.log(on: day) }
    private var isToday: Bool { day == store.today }

    private var status: String {
        guard let log else {
            if store.state.ledger(today: store.today).isLetGo(day) { return "放手測試" }
            return isToday ? "還沒做" : "沒做"
        }
        if log.t == .done { return "做了" }
        let reason = log.reason ?? ""
        return reason.isEmpty ? "跳過" : "跳過，\(reason)"
    }

    private var dayName: String {
        if isToday { return "今天" }
        return day == store.today.adding(-1) ? "昨天" : day.long
    }

    var body: some View {
        SheetFrame(fit: true) {
            if skipping {
                SkipPicker(title: "\(dayName)跳過，因為") { reason in
                    Haptic.select()
                    store.skip(day: day, reason: reason)
                    dismiss()
                }
            } else {
                VStack(spacing: Sp.s5) {
                    VStack(spacing: Sp.s1) {
                        Text(dayName)
                            .domyType(Ty.subheadline)
                            .foregroundStyle(Theme.fg2)
                        Text(status)
                            .domyType(Ty.title2)
                            .foregroundStyle(Theme.fg)
                            .multilineTextAlignment(.center)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if store.canEdit(day: day) { actions }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    @ViewBuilder
    private var actions: some View {
        if log != nil {
            DomyButton("復原", variant: .secondary) {
                Haptic.remove()
                store.undo(day: day)
                dismiss()
            }
        } else {
            HStack(spacing: Sp.s3) {
                // 今天有做要回今天頁按住，這裡不給記
                if !isToday {
                    DomyButton("有做") {
                        store.backfill(day: day)
                        dismiss()
                    }
                }
                DomyButton("跳過", variant: .secondary) {
                    withAnimation(Feel.transition) { skipping = true }
                }
            }
        }
    }
}

// 開始四問搬到 WeekView.swift：送出之後接著看「這週的田」。

// MARK: 讓開始更容易（從設定頁搬過來，卡住的時候才看）

struct TipsSheet: View {
    @Environment(Store.self) private var store

    var body: some View {
        SheetFrame(full: true, close: true) {
            SheetTitle("讓開始更容易")
            SheetNote("時機到的那一刻，手邊的阻力越小越好。三件前一晚就能做的事：")
            Card {
                ForEach(Array(Phrases.tips.enumerated()), id: \.offset) { i, tip in
                    if i > 0 { RowSep() }
                    HStack(alignment: .top, spacing: Sp.s3) {
                        Text("\(i + 1)")
                            .domyType(Ty.callout)
                            .foregroundStyle(Theme.strong)
                            .frame(width: Sp.s6, height: Sp.s6)
                            .background(Theme.soft, in: Circle())
                        Text(tip)
                            .domyType(Ty.body)
                            .foregroundStyle(Theme.fg)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, Sp.s4)
                    .padding(.vertical, Sp.s3)
                }
            }
        }
    }
}

// MARK: 什麼時候不適合用這個 app

struct UnfitSheet: View {
    @Environment(\.openURL) private var openURL

    var body: some View {
        SheetFrame(full: true, close: true) {
            SheetTitle("什麼時候不適合用這個 app")
            SheetNote("這個 app 幫你把一個新行為接到生活裡的固定瞬間。下面這些情況，單靠習慣設計不夠，先找專業的人看：")
            Card {
                RowLabel(text: "停不下來的渴望、量控制不了、不做會很難受（菸、酒、賭博、某些網路使用）")
                RowSep()
                RowLabel(text: "做某件事是為了壓下一個停不下來的念頭")
                RowSep()
                RowLabel(text: "拔頭髮、摳皮膚、咬指甲到受傷")
                RowSep()
                RowLabel(text: "跟飲食、體重、身形有關的目標")
                RowSep()
                RowLabel(text: "兩週以上對大部分事情都提不起勁")
            }
            Card {
                hotline("安心專線", number: "1925")
                RowSep()
                hotline("戒菸專線", number: "0800-63-63-63")
            }
            SheetNote("兩支都免付費，安心專線 24 小時有人接。也可以掛精神科、身心科，或找臨床心理師。")
        }
    }

    /// 一整列點了就撥號（tel: 連結），列高 52，號碼照原本的字
    private func hotline(_ name: String, number: String) -> some View {
        Button {
            if let url = UnfitSheet.telURL(number) { openURL(url) }
        } label: {
            HStack(spacing: Sp.s3) {
                Text(name).domyType(Ty.body).foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                Text(number)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.strong)
                    .monospacedDigit()
                    .fixedSize()
            }
            .padding(.horizontal, Sp.s4)
            .padding(.vertical, Sp.s3)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .accessibilityLabel("\(name)，\(number)")
        .accessibilityHint("點兩下撥號")
        .accessibilityAddTraits(.isLink)
    }

    /// 「0800-63-63-63」→ tel:0800636363。只留數字，沒有數字回 nil
    static func telURL(_ number: String) -> URL? {
        let digits = number.filter(\.isASCII).filter(\.isNumber)
        guard !digits.isEmpty else { return nil }
        return URL(string: "tel:\(digits)")
    }
}

// MARK: 匯出備份

struct ExportSheet: View {
    @Environment(Store.self) private var store
    @State private var fileURL: URL? = nil
    @State private var json = ""

    var body: some View {
        SheetFrame {
            SheetTitle("匯出備份")
            SheetNote("存成一個檔案，放到 iCloud 雲碟、傳給自己都可以。要還原時用「從備份還原」選這個檔，或把內容貼進去。")
            if let fileURL {
                ShareLink(item: fileURL, preview: SharePreview("習慣史萊姆備份", image: Image(systemName: "drop.fill"))) {
                    Text("分享備份檔")
                        .domyType(Ty.headline)
                        .foregroundStyle(Theme.onAccent)
                        .frame(maxWidth: .infinity)
                        .frame(height: Sz.button)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(DomyPressStyle())
            }
            DomyButton("複製成文字", variant: .secondary) {
                UIPasteboard.general.string = json
                store.show("複製好了。")
            }
            SheetNote("這段文字跟網頁原型的備份是同一種格式，兩邊可以互相還原。")
        }
        .onAppear { prepare() }
    }

    private func prepare() {
        json = store.exportJSON()
        let name = "習慣史萊姆備份-\(store.today.string).json"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        if let data = json.data(using: .utf8), (try? data.write(to: url, options: .atomic)) != nil {
            fileURL = url
        }
    }
}

// MARK: 從備份還原

struct RestoreSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var failed = false
    @State private var picking = false
    @FocusState private var editing: Bool

    var body: some View {
        SheetFrame(full: true, close: true) {
            SheetTitle("從備份還原")
            SheetNote("貼上之前匯出的那段文字，或選一個備份檔。目前的資料會被取代。")
            TextEditor(text: $text)
                .font(.system(Ty.footnote.textStyle, design: .monospaced))
                .scrollContentBackground(.hidden)
                .focused($editing)
                .frame(minHeight: 120) // domy-ignore: 貼上整段 JSON 的高度
                .autocorrectionDisabled()
                .domyField(focused: editing, error: failed)
            if failed {
                HStack(alignment: .top, spacing: Sp.s2) {
                    Image(systemName: "exclamationmark.circle").accessibilityHidden(true)
                    Text("這段讀不出來，確認是完整複製的那一整段。")
                }
                .domyType(Ty.footnote)
                .foregroundStyle(Theme.danger)
                .padding(.horizontal, Sp.s1)
            }
            DomyButton("選備份檔", variant: .secondary) { picking = true }
            DomyButton("還原") {
                if store.importJSON(text) {
                    dismiss()
                } else {
                    failed = true
                    Haptic.error()
                }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.json, .plainText, .text]) { result in
            guard case .success(let url) = result else { return }
            let ok = url.startAccessingSecurityScopedResource()
            defer { if ok { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url) {
                text = String(decoding: data, as: UTF8.self)
                failed = false
            }
        }
    }
}

// MARK: 畢業的那一隻（大家頁點開）、以前養成的舊紀錄

/// 養成了的一筆紀錄。型別名字是舊的（存檔裡這筆叫 Potato），畫的是畢業的那隻史萊姆
struct PotatoSheet: View {
    var potato: Potato
    /// 住了多久、或「等著重新養」。大家頁架子上那幾隻才有
    var stay: String? = nil
    @Environment(Store.self) private var store
    /// 換裝的卡疊在這張上面（畢業了照樣能換）
    @State private var dressing: Bool = false

    private static let slimeWidth: CGFloat = 120 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 108 // domy-ignore: 插畫尺寸

    /// 這筆紀錄是哪一隻。沒有習慣編號的舊紀錄對不到，就不畫
    private var slime: SlimeProfile? {
        guard let id: String = potato.habit else { return nil }
        return store.state.slimeProfile(id, today: store.today)
    }

    var body: some View {
        let slime: SlimeProfile? = self.slime
        // 照內容高；卡裡沒有按鈕，右上加 xmark。標題放最上面，跟其他卡同一種標題、跟 xmark 同一行
        SheetFrame(close: true) {
            SheetTitle(potato.floor)
            if let slime {
                portrait(slime)
            }
            Card {
                RowLabel(text: "時機", value: potato.trigger)
                RowSep()
                RowLabel(text: "做了", value: "\(potato.nodes) 天")
                RowSep()
                RowLabel(text: "回來", value: "\(potato.ret) 次")
                RowSep()
                RowLabel(text: "養了", value: "\(potato.planted.short) – \(potato.dug.short)")
            }
            if let slime {
                DomyButton("換裝", variant: .secondary) { dressing = true }
                    .sheet(isPresented: $dressing) {
                        OutfitSheet(habitID: slime.id, onDone: { dressing = false })
                    }
            }
        }
    }

    /// 牠自己：戴草帽的那一隻，下面名字、住了多久。紙底
    private func portrait(_ slime: SlimeProfile) -> some View {
        let look: SlimeLook = slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: PotatoSheet.slimeWidth, height: PotatoSheet.slimeHeight)
        return VStack(spacing: Sp.s2) {
            SlimeView(look: look, width: width)
                // 草帽高出位子，不要頂到紙的上緣
                .padding(.top, width * SlimeView.headroom)
                // 讀屏念牠的名字，不念角色名
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(slime.name)，\(look.stage.label)")
                .accessibilityAddTraits(.isImage)
            VStack(spacing: Sp.s1) {
                Text(slime.name)
                    .domyType(Ty.headline)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                if let stay {
                    Text(stay)
                        .domyType(Ty.footnote)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Sp.s4)
        .background(Theme.paper, in: RoundedRectangle(cornerRadius: Rd.xl, style: .continuous))
    }
}

// MARK: 養到一半的習慣

struct UnfinishedSheet: View {
    var item: UnfinishedHabit
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReplant = false

    var body: some View {
        SheetFrame {
            SheetTitle(item.habit.floor)
            Card {
                RowLabel(text: "時機", value: item.habit.trigger)
                RowSep()
                RowLabel(text: "做了", value: "\(item.done) 天")
                RowSep()
                RowLabel(text: "養了", value: "\(item.habit.planted.short) – \(item.end.short)")
            }
            VStack(spacing: Sp.s2) {
                DomyButton("現在養回來") {
                    // 還有位子就一起養，不用問；滿了才問要不要換掉現在的
                    if store.state.habit == nil || store.canAddHabit { replant() } else { confirmReplant = true }
                }
                DomyButton(queued ? "已經在排隊了" : "排進排隊", variant: .secondary, disabled: queued) {
                    store.queueUnfinished(item)
                    dismiss()
                }
            }
        }
        .alert("換掉現在養的？", isPresented: $confirmReplant) {
            Button("取消", role: .cancel) {}
            Button("養回來") { replant() }
        } message: {
            Text("「\(store.state.habit?.floor ?? "")」會先收起來，紀錄都留著。")
        }
    }

    private var queued: Bool { store.state.queue.contains(item.habit.floor) }

    private func replant() {
        dismiss()
        store.replantUnfinished(item)
    }
}
