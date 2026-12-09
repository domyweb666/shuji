import SwiftUI

/// AI：從設定推進來的一頁，只管連線。AI 幫的忙各自在用得到的時候出現，不列成選單（QC-0011）：
/// 漏掉說了理由 → 想下次怎麼辦；連著沒做 → 找哪裡卡住；放手中 → 想下一個。
/// 對答第 1 步右上「⋯」的「連電腦的 Claude」也開這一頁（對答裡開在彈出卡）。
struct AIHubView: View {
    /// 一打開就開相機：電腦重開過、對答裡按了「重新掃描」
    var scanFirst = false
    @Environment(Store.self) private var store
    @State private var scanning = false
    @State private var pasting = false
    @State private var draft = ""
    @State private var connecting = false
    @State private var problem: String? = nil
    @State private var shopping = false
    @State private var opened = false
    /// 連線中的那一次，按「取消」就停掉
    @State private var job: Task<Void, Never>? = nil
    /// 第幾次連。取消之後晚收尾的那一次不要把新的「連線中⋯」關掉
    @State private var attempt = 0
    @FocusState private var typing: Bool
    private let ai = AIClient.shared

    private var draftValue: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        DomyScreen {
            if let link = ai.bridge {
                DomySection {
                    RowLabel(text: "已連上", value: link.name)
                        .accessibilityElement(children: .combine)
                    RowSep()
                    RowButton(text: "斷開", chevron: false, tone: .danger) {
                        Haptic.remove()
                        withAnimation(Feel.change) { ai.disconnect() }
                    }
                }
                // 連著的時候重新掃描（電腦重開過）出錯：錯誤和「重新掃描」放這裡
                if connecting || problem != nil { status }
            } else {
                connectSection
            }
            if ai.serverReady {
                DomySection(footer: ai.bridge == nil ? "連電腦的 Claude 就不用點數。" : "連著電腦時不用點數。") {
                    RowButton(text: "AI 點數", value: Credits.shared.balanceText) { shopping = true }
                }
            }
        }
        .navigationTitle("AI")
        .fullScreenCover(isPresented: $scanning) { scanner }
        .sheet(isPresented: $shopping) { CreditsSheet() }
        .task { await Credits.shared.refresh() }
        .onAppear {
            guard scanFirst, !opened else { return }
            opened = true
            scan()
        }
    }

    // MARK: 連電腦

    private var connectSection: some View {
        VStack(spacing: Sp.s3) {
            // 出錯時主鈕換成「重新掃描」（一頁只一顆主鈕）
            if problem == nil || connecting {
                DomyButton(connecting ? "連線中⋯" : "連電腦的 Claude", disabled: connecting) { scan() }
            }
            if pasting {
                HStack(spacing: Sp.s2) {
                    TextField("http://192.168…", text: $draft)
                        .focused($typing)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { if !draftValue.isEmpty { connect(draftValue, scanned: false) } }
                        .domyField(focused: typing, error: problem != nil)
                        .accessibilityLabel("電腦上印的網址")
                    DomyButton("連線", size: .compact, disabled: draftValue.isEmpty || connecting) {
                        connect(draftValue, scanned: false)
                    }
                }
            } else if !connecting, problem == nil {
                DomyButton("貼網址", variant: .quiet, size: .compact) {
                    withAnimation(Feel.change) { pasting = true }
                    typing = true
                }
            }
            if connecting {
                // 連電腦最慢要等約 30 秒：旁邊一顆取消（第 6 項改法 6）
                DomyButton("取消", variant: .plain, size: .compact) { stopConnecting() }
            } else if problem != nil {
                status
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// 出錯那一句，下面直接一顆「重新掃描」開相機（第 2 項改法 6）。連線中只放「取消」
    @ViewBuilder
    private var status: some View {
        if connecting {
            HStack(spacing: Sp.s3) {
                ProgressView().tint(Theme.accent)
                Text("連線中⋯").domyType(Ty.subheadline).foregroundStyle(Theme.fg2)
                DomyButton("取消", variant: .plain, size: .compact) { stopConnecting() }
            }
            .frame(minHeight: Sz.touch)
        } else if let problem {
            VStack(spacing: Sp.s3) {
                WarnBox { Text(problem) }
                DomyButton("重新掃描") { scan() }
            }
        }
    }

    private var scanner: some View {
        QRScanner { text in
            scanning = false
            connect(text, scanned: true)
        }
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            RoundIconButton("xmark", label: "關掉") { scanning = false }
                .padding(Sz.screenMargin)
        }
    }

    /// 開相機；這台沒有相機掃描（模擬器、舊機）就改成貼網址
    private func scan() {
        problem = nil
        if QRScanner.isAvailable {
            scanning = true
        } else {
            withAnimation(Feel.change) { pasting = true }
            typing = true
        }
    }

    private func connect(_ raw: String, scanned: Bool) {
        guard !connecting else { return }
        typing = false
        problem = nil
        connecting = true
        attempt += 1
        let mine = attempt
        job = Task {
            defer {
                if attempt == mine {
                    connecting = false
                    job = nil
                }
            }
            do {
                let saved = try await ai.connect(raw, scanned: scanned)
                draft = ""
                pasting = false
                Haptic.bloom()
                if !saved { store.show("這次連上了，關掉 app 要再掃一次。") }
            } catch {
                // 按了取消：什麼都不說
                if Task.isCancelled || error is CancellationError { return }
                Haptic.error()
                problem = AIClient.failureMessage(for: error)
            }
        }
    }

    /// 取消連線：停掉那一次，回到沒按之前
    private func stopConnecting() {
        guard connecting else { return }
        job?.cancel()
        job = nil
        attempt += 1
        connecting = false
    }
}

/// 跟地瓜對答想下一個要種什麼，選好最小一步放進排隊，不動現在種著的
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
