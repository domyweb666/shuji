import SwiftUI

// 完整版的付費頁（docs/完整版買斷-規格.md「付費頁」）。不放史萊姆，也不放地瓜。
// 2026-12-23 介面重新規劃：只換底色與卡（牆底、紙卡），字一個都沒動。

/// 付費頁上的承諾句。多米逐字確認過才送審，要改先改規格
enum FullPromise {
    static let once = "付一次錢就好，不用每個月付。"
    static let free = "養史萊姆、看週報、放小工具，都不用錢。"
    static let habits = "可以一起養 5 隻。沒付錢是 2 隻。"
    static let view = "窗外的風景可以自己選。沒選的話，每個星期一會自己換。"
    static let plan = "AI 陪你想新習慣。每個月的次數用完，要等下個月。"
    static let audit = "每三個月，AI 陪你看看這個習慣要不要改。"

    struct Line: Identifiable, Equatable {
        var icon: String
        var text: String
        var id: String { text }
    }

    /// 買了多什麼。planning：伺服器接上了；auditing：AI 有任何一條路可走。用不到的不列
    static func lines(planning: Bool, auditing: Bool) -> [Line] {
        var out: [Line] = [
            Line(icon: "square.grid.2x2", text: FullPromise.habits),
            Line(icon: "photo", text: FullPromise.view),
        ]
        if planning { out.append(Line(icon: "text.bubble", text: FullPromise.plan)) }
        if auditing { out.append(Line(icon: "leaf", text: FullPromise.audit)) }
        return out
    }
}

struct PaywallSheet: View {
    private let purchases = Purchases.shared
    private let ai = AIClient.shared
    @Environment(\.dismiss) private var dismiss

    private var lines: [FullPromise.Line] {
        FullPromise.lines(planning: ai.serverReady, auditing: ai.isAvailable)
    }

    var body: some View {
        SheetFrame(full: true, close: true) {
            SheetTitle("習慣史萊姆完整版")
            Text(FullPromise.once)
                .domyType(Ty.subheadline)
                .foregroundStyle(Theme.sub)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
            Card {
                ForEach(lines) { line in
                    if line != lines.first { RowSep() }
                    row(line)
                }
            }
            Foot(FullPromise.free)
        }
        // 內容捲動，購買和恢復固定在底部
        .safeAreaInset(edge: .bottom, spacing: 0) { bottom }
        .onAppear { purchases.notice = nil }
        .task { await purchases.loadProduct() }
        .onChange(of: purchases.isFull) { _, full in
            if full { Haptic.bloom() }
        }
    }

    private func row(_ line: FullPromise.Line) -> some View {
        HStack(spacing: Sp.s3) {
            Image(systemName: line.icon)
                .font(Ty.callout.font)
                .foregroundStyle(Theme.strong)
                .frame(width: Sp.s8, height: Sp.s8)
                // 圖示後面的圓在紙卡上：用凹色，梅紫淡底只留給籤和選到的那一項
                .background(Theme.sunk, in: Circle())
                .accessibilityHidden(true)
            Text(line.text)
                .domyType(Ty.body)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Sp.s4)
        .padding(.vertical, Sp.s3)
        .accessibilityElement(children: .combine)
    }

    // MARK: 底部

    private var bottom: some View {
        VStack(spacing: Sp.s3) {
            message
            if purchases.isFull {
                DomyButton("好", size: .large) { dismiss() }
            } else {
                VStack(spacing: Sp.s2) {
                    DomyButton(buyTitle, size: .large, disabled: waiting) { tapBuy() }
                    DomyButton("恢復購買", variant: .quiet, size: .compact, disabled: purchases.busy) {
                        Task { await purchases.restore() }
                    }
                }
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.vertical, Sp.s3)
        .frame(maxWidth: Theme.contentMaxWidth)
        .frame(maxWidth: .infinity)
        .background(Theme.wall)
    }

    /// 出了問題用提醒框，其他是灰字
    @ViewBuilder
    private var message: some View {
        if let notice = purchases.notice {
            switch notice {
            case .info(let text): DomyInfoStrip(text: text)
            case .problem(let text): WarnBox { Text(text) }
            }
        } else if purchases.isFull {
            DomyInfoStrip(text: "已經是完整版了。")
        } else if purchases.priceMissing {
            WarnBox { Text("現在連不到 App Store，還讀不到價格。") }
        }
    }

    private var waiting: Bool {
        purchases.busy || (purchases.product == nil && !purchases.priceMissing)
    }

    private var buyTitle: String {
        if purchases.busy { return "處理中⋯" }
        if let p = purchases.product { return "購買 \(p.displayPrice)" }
        return purchases.priceMissing ? "點一下重試" : "讀取價格⋯"
    }

    /// 價格還沒讀到就再讀一次，不跳付款
    private func tapBuy() {
        Task {
            if purchases.product == nil {
                await purchases.loadProduct()
            } else {
                await purchases.buy()
            }
        }
    }
}

/// AI 說要完整版才能用時，失敗那句下面這一顆
struct FullVersionButton: View {
    @State private var showing = false

    var body: some View {
        DomyButton("看完整版", variant: .secondary) { showing = true }
            .sheet(isPresented: $showing) { PaywallSheet() }
    }
}
