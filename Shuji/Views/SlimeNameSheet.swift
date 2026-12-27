import SwiftUI

/// 取名字的卡（docs/史萊姆-不無聊五樣-規格.md「取名字」，畫板 Fun-Name）。
/// 第一次做完、孵出來之後彈一次；點牠那張卡的「改名字」開同一張（renaming）。
/// 不打字也能過：主按鈕會寫「就叫紫水晶」。第一次的卡不管怎麼關都記成問過
struct SlimeNameSheet: View {
    var habitID: String
    /// 改名字：標題換一句、不畫副標、輸入框先填現在的名字
    var renaming: Bool = false
    /// 按了任何一顆之後叫：外面把卡收掉
    var onDone: () -> Void
    @Environment(Store.self) private var store
    @State private var text: String = ""
    /// 現在的名字只填一次，之後使用者清掉就讓它空著
    @State private var filled: Bool = false
    @FocusState private var typing: Bool

    private static let slimeWidth: CGFloat = 120 // domy-ignore: 插畫尺寸，照畫板 Fun-Name
    private static let slimeHeight: CGFloat = 108 // domy-ignore: 插畫尺寸

    private var slime: SlimeProfile? { store.state.slimeProfile(habitID, today: store.today) }

    var body: some View {
        let slime: SlimeProfile? = self.slime
        let kindName: String = slime?.kindName ?? "牠"
        let typed: String? = SlimeRule.cleanName(text)
        // 整張紙底，跟牠的卡同一種（PaperSheetFrame 在 SlimeCard.swift）
        PaperSheetFrame(spacing: Sp.s4) {
            if let slime {
                picture(slime.look)
            }
            VStack(spacing: Sp.s2) {
                SheetTitle(renaming ? "要叫牠什麼？" : "牠孵出來了，是一隻\(kindName)")
                if !renaming {
                    Text("要叫牠什麼？之後隨時可以改。")
                        .domyType(Ty.subheadline)
                        .foregroundStyle(Theme.sub)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(alignment: .leading, spacing: Sp.s2) {
                Eyebrow("名字")
                    .padding(.horizontal, Sp.s1)
                    .accessibilityHidden(true)
                TextField(kindName, text: $text)
                    .focused($typing)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
                    .onSubmit { confirm() }
                    .onChange(of: text) { _, v in
                        if v.count > SlimeRule.maxNameLength { text = String(v.prefix(SlimeRule.maxNameLength)) }
                    }
                    .domyField(focused: typing)
                    .accessibilityLabel("名字")
            }
            VStack(spacing: Sp.s2) {
                DomyButton("就叫\(typed ?? kindName)") { confirm() }
                DomyButton("先叫\(kindName)就好", variant: .plain, fullWidth: true) { keepKindName() }
            }
        }
        .onAppear { fill() }
        .onDisappear {
            // 第一次的卡直接往下滑掉也算問過，之後不再自己彈（已經記過的話這裡不會多存一次）
            if !renaming { store.markSlimeAsked(habitID) }
        }
    }

    /// 上面那隻小的牠。畫法跟每月問一句的卡（ResidentAskCard）一樣；標題已經講是誰，讀屏不另外念
    private func picture(_ look: SlimeLook) -> some View {
        let width: CGFloat = SlimeView.fitted(look.kind, width: SlimeNameSheet.slimeWidth,
                                              height: SlimeNameSheet.slimeHeight)
        // 成體以後頭上有草帽，地點的配件更早就有，高出位子的那一截留給它
        let tall: Bool = look.stage >= .adult || look.traits.contains { $0.gene == .place }
        let top: CGFloat = tall ? width * SlimeView.headroom : 0
        return SlimeView(look: look, width: width)
            .frame(maxWidth: .infinity)
            .padding(.top, top)
            .accessibilityHidden(true)
    }

    /// 改名字時先填現在取的名字；沒取過就空著，提示字是角色名
    private func fill() {
        guard renaming, !filled else { return }
        filled = true
        let current: String? = store.state.slimes.first(where: { $0.habit == habitID })?.name
        text = current ?? ""
    }

    /// 主按鈕、鍵盤的完成：有字就取這個名字；沒字就是用角色名
    private func confirm() {
        if let name: String = SlimeRule.cleanName(text) {
            store.renameSlime(habitID, to: name)
        } else {
            store.renameSlime(habitID, to: "")
            store.markSlimeAsked(habitID)
        }
        onDone()
    }

    /// 次按鈕：第一次是先不取；改名字時是把取的名字拿掉，回到角色名
    private func keepKindName() {
        if renaming {
            store.renameSlime(habitID, to: "")
        } else {
            store.markSlimeAsked(habitID)
        }
        onDone()
    }
}
