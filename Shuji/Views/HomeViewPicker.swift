import SwiftUI

/// 設定 → 窗外風景：第一格是每週自動換，下面十扇。十扇都看得到，沒買完整版的人點了開付費頁
struct HomeViewPicker: View {
    @Environment(Store.self) private var store
    @State private var paywall = false
    /// 點了哪一扇才開付費頁的：買成了就直接換成它
    @State private var wanted: HomeView? = nil
    private let purchases = Purchases.shared

    static let autoTitle = "每週自動換"

    private let columns: [GridItem] = [
        GridItem(.flexible(), spacing: Sp.s3, alignment: .top),
        GridItem(.flexible(), spacing: Sp.s3, alignment: .top),
    ]

    /// 現在套用的那一扇；沒買、退款、沒挑都是 nil（每週自動換）
    private var current: HomeView? { store.pickedHomeView }

    var body: some View {
        DomyScreen {
            DomySection(footer: "牠今天已經彈出去的話，換的風景明天才看得到。") {
                autoRow
            }
            VStack(alignment: .leading, spacing: Sp.s3) {
                HStack(spacing: Sp.s3) {
                    SectionTitle("自己挑")
                    Spacer(minLength: 0)
                    if !purchases.isFull { Chip("完整版") }
                }
                LazyVGrid(columns: columns, spacing: Sp.s4) {
                    ForEach(HomeView.allCases, id: \.self) { view in cell(view) }
                }
            }
        }
        .navigationTitle("窗外風景")
        .sheet(isPresented: $paywall, onDismiss: { paywallClosed() }) { PaywallSheet() }
    }

    private var autoRow: some View {
        let on: Bool = current == nil
        let traits: AccessibilityTraits = on ? .isSelected : []
        return Button { pick(nil) } label: {
            HStack(spacing: Sp.s3) {
                Text(HomeViewPicker.autoTitle).domyType(Ty.body).foregroundStyle(Theme.fg)
                Spacer(minLength: 0)
                if on { check }
            }
            .padding(.horizontal, Sp.s4)
            .frame(minHeight: Sz.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyRowPressStyle())
        .accessibilityAddTraits(traits)
    }

    private var check: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(Ty.body.font)
            .foregroundStyle(Theme.accent)
            .accessibilityHidden(true)
    }

    private func cell(_ view: HomeView) -> some View {
        let on: Bool = current == view
        let traits: AccessibilityTraits = on ? .isSelected : []
        return Button { tap(view) } label: {
            VStack(alignment: .leading, spacing: Sp.s2) {
                picture(view, on: on)
                HStack(spacing: Sp.s1) {
                    Text(view.title)
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.fg)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                    if on { check }
                }
                .padding(.horizontal, Sp.s1)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(DomyPressStyle())
        .accessibilityLabel(view.title)
        .accessibilityAddTraits(traits)
    }

    private func picture(_ view: HomeView, on: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: Rd.xl, style: .continuous)
        let border: Color = on ? Theme.accent : Color.clear
        return Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Image("View-" + view.rawValue).resizable().scaledToFill()
            }
            .clipShape(shape)
            .overlay { shape.strokeBorder(border, lineWidth: Sz.hairline * 3) }
    }

    private func tap(_ view: HomeView) {
        if purchases.isFull {
            pick(view)
        } else {
            wanted = view
            paywall = true
        }
    }

    /// nil 是每週自動換。沒買的人本來就是自動換，以前選過的留著不動
    private func pick(_ view: HomeView?) {
        guard purchases.isFull, view != current else { return }
        Haptic.select()
        store.updateSettings { $0.homeView = view?.rawValue }
    }

    private func paywallClosed() {
        if let wanted { pick(wanted) }
        wanted = nil
    }
}
