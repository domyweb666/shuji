import SwiftUI
import UIKit

/// 根畫面掛一個：「有新版本」卡片和「新功能」頁都從這裡出來。只有它看著 UpdateNotice，根畫面不用跟著重算
struct UpdateNoticeHost: ViewModifier {
    @ObservedObject var notice: UpdateNotice
    let style: UpdateNoticeStyle
    /// app 自己正在跳別的框：卡片先不出現，等那個框關掉
    let blocked: Bool
    /// 鍵盤升著：卡片先收起來。不然字級放到最大時卡片比鍵盤高，會露出來擋住輸入框（放上面時一樣收，輸入框可能就在上面）
    @State private var typing = false
    /// 已經用 VoiceOver 唸過的那張：鍵盤收起、卡片再出現時不重唸
    @State private var spoken: UUID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL

    func body(content: Content) -> some View {
        content
            .overlay(alignment: anchor) { layer }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                typing = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidHideNotification)) { _ in
                typing = false
            }
            .sheet(item: $notice.whatsNew) { entry in
                WhatsNewSheet(app: notice.config.appName, entry: entry, style: style) { notice.whatsNew = nil }
                    .presentationDetents([.medium, .large])
                    .presentationDragIndicator(.visible)
                    .presentationCornerRadius(UpdateNoticeMetric.cardRadius)
            }
    }

    /// 現在要畫的那張：一次只跳一個
    private var showing: UpdateNotice.Found? {
        blocked || typing || notice.whatsNew != nil ? nil : notice.found
    }

    private var onTop: Bool {
        style.edge == .top
    }

    private var anchor: Alignment {
        onTop ? .top : .bottom
    }

    /// 沒有暗幕，卡片以外的地方照樣點得到
    private var layer: some View {
        ZStack(alignment: anchor) {
            if let found = showing {
                UpdateNoticeCard(
                    message: UpdateNoticeText.body(app: notice.config.appName, version: found.version), style: style,
                    onOpen: {
                        openURL(found.page)
                        notice.dismiss()
                    },
                    onClose: { notice.dismiss() }
                )
                .padding(.horizontal, UpdateNoticeMetric.gapL)
                .padding(onTop ? Edge.Set.top : Edge.Set.bottom, style.edgeGap)
                .transition(reduceMotion ? .opacity : .move(edge: onTop ? .top : .bottom).combined(with: .opacity))
                .onAppear { appeared(found) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: anchor)
        .ignoresSafeArea(.keyboard)
        .animation(reduceMotion ? UpdateNoticeMetric.fade : UpdateNoticeMetric.motion, value: showing)
    }

    private func appeared(_ found: UpdateNotice.Found) {
        notice.shown(found)
        guard spoken != found.id else { return }
        spoken = found.id
        let message = UpdateNoticeText.body(app: notice.config.appName, version: found.version)
        UIAccessibility.post(notification: .announcement, argument: "\(UpdateNoticeText.title)，\(message)")
    }
}

/// 「有新版本」那張卡
private struct UpdateNoticeCard: View {
    let message: String
    let style: UpdateNoticeStyle
    let onOpen: () -> Void
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: UpdateNoticeMetric.gapM) {
            HStack(alignment: .top, spacing: UpdateNoticeMetric.gapS) {
                VStack(alignment: .leading, spacing: UpdateNoticeMetric.gapXS) {
                    Text(UpdateNoticeText.title)
                        .font(style.titleFont)
                        .foregroundColor(style.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(style.bodyFont)
                        .foregroundColor(style.textSecondary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, UpdateNoticeMetric.gapM)
                closeButton
            }
            // 字放大到一排放不下時，兩顆改成上下排
            ViewThatFits(in: .horizontal) {
                HStack(spacing: UpdateNoticeMetric.gapS) {
                    laterButton(tight: true)
                    openButton(tight: true)
                }
                VStack(spacing: UpdateNoticeMetric.gapS) {
                    openButton(tight: false)
                    laterButton(tight: false)
                }
            }
            .padding(.trailing, UpdateNoticeMetric.gapM)
        }
        .padding(.leading, UpdateNoticeMetric.gapL)
        .padding(.trailing, UpdateNoticeMetric.gapXS)
        .padding(.top, UpdateNoticeMetric.gapXS)
        .padding(.bottom, UpdateNoticeMetric.gapL)
        .background(shape.fill(style.surface))
        .overlay(shape.strokeBorder(style.separator, lineWidth: UpdateNoticeMetric.hairline))
        .shadow(
            color: style.shadow.opacity(UpdateNoticeMetric.shadowOpacity),
            radius: UpdateNoticeMetric.shadowRadius, x: 0, y: UpdateNoticeMetric.shadowY
        )
        .contentShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape, onClose)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: UpdateNoticeMetric.cardRadius, style: .continuous)
    }

    private var closeButton: some View {
        Button(action: onClose) {
            Image(systemName: "xmark")
                .font(style.iconFont)
                .foregroundColor(style.textSecondary)
                .frame(width: UpdateNoticeMetric.touch, height: UpdateNoticeMetric.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(UpdateNoticePress())
        .accessibilityLabel(UpdateNoticeText.close)
        .accessibilityShowsLargeContentViewer {
            Label(UpdateNoticeText.close, systemImage: "xmark")
        }
    }

    /// tight＝一排的時候字不准換行，放不下就讓上面改成上下排；上下排時字可以換行
    private func openButton(tight: Bool) -> some View {
        UpdateNoticeBigButton(label: UpdateNoticeText.open, style: style, tight: tight, action: onOpen)
    }

    private func laterButton(tight: Bool) -> some View {
        Button(action: onClose) {
            Text(UpdateNoticeText.later)
                .font(style.bodyFont)
                .foregroundColor(style.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: tight, vertical: false)
                .padding(.horizontal, UpdateNoticeMetric.gapM)
                .frame(maxWidth: .infinity, minHeight: UpdateNoticeMetric.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(UpdateNoticePress())
    }
}

/// 「新功能」那頁：更新後第一次打開升起來一次
private struct WhatsNewSheet: View {
    let app: String
    let entry: WhatsNewEntry
    let style: UpdateNoticeStyle
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: UpdateNoticeMetric.gapM) {
                Text(UpdateNoticeText.whatsNew(app: app, version: entry.version))
                    .font(style.pageTitleFont)
                    .foregroundColor(style.textPrimary)
                    .padding(.bottom, UpdateNoticeMetric.gapS)
                    .accessibilityAddTraits(.isHeader)
                ForEach(entry.points, id: \.self) { point in
                    Text("・\(point)")
                        .font(style.bodyFont)
                        .foregroundColor(style.textPrimary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, UpdateNoticeMetric.gapXL)
            .padding(.vertical, UpdateNoticeMetric.gapXL + UpdateNoticeMetric.gapS)
        }
        .background(style.surface.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: CGFloat.zero) {
            UpdateNoticeBigButton(label: UpdateNoticeText.done, style: style, action: onClose)
                .padding(.horizontal, UpdateNoticeMetric.gapXL)
                .padding(.vertical, UpdateNoticeMetric.gapM)
                .background(style.surface.ignoresSafeArea(edges: .bottom))
        }
    }
}

/// 主按鈕：強調色的底
private struct UpdateNoticeBigButton: View {
    let label: String
    let style: UpdateNoticeStyle
    var tight = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(style.titleFont)
                .foregroundColor(style.onAccent)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: tight, vertical: false)
                .padding(.horizontal, UpdateNoticeMetric.gapL)
                .frame(maxWidth: .infinity, minHeight: UpdateNoticeMetric.touch)
                .background(RoundedRectangle(cornerRadius: UpdateNoticeMetric.radius).fill(style.accent))
        }
        .buttonStyle(UpdateNoticePress())
    }
}

/// 按住變淡
private struct UpdateNoticePress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? UpdateNoticeMetric.pressDim : 1)
    }
}
