import SwiftUI

/// 架子牆（2026-12-25 房間三面牆，docs/房間三面牆-規格.md 第二節；原本叫大家、更早叫農場）：養過的每一隻都在這面牆上。
/// 由上到下：軟木板（最近的明信片）、帽架（現在看的那隻的穿戴）、木架（上層組是在養的與擺飾，下層組是畢業的與紀念品，
/// 排不下往下加層）、回來的小花、地板上的紙箱（再養一隻、之後想養的、收起來的、以前養成的）與矮櫃（抽屜、成就貼紙，
/// 2026-12-27 排法 A 從窗台的木櫃搬過來）。
/// 零件在 ShelfWallParts.swift，軟木板／帽架／木板／紙箱的外觀在 RoomShelfKit.swift。
/// 完整版可以換牠們的位子、在架上擺東西（規則在 Core/FarmArrange.swift，編輯畫面在 FarmDecorate.swift）：點架上的東西進去。
/// 沒買的人照這裡自動排，點架上的東西開付費頁；退款之後擺好的留在存檔，畫面回到自動排
struct FarmView: View {
    /// 當成左右滑的第 0 頁（2026-12-22 三頁重排）。
    /// false 是推進第二層的舊畫法（Route.farm／Route.basket 留著當保險），畫同一面牆，標題交給導覽列
    var paged: Bool = false
    @Environment(Store.self) private var store
    @Environment(\.domyBottomInset) private var bottomInset
    /// 正在問哪一隻
    @State private var asking: SlimeResident?
    /// 正在看哪一隻畢業的（不能問的那些，開牠的卡）
    @State private var looking: SlimeResident?
    /// 軟木板上點開的那張明信片
    @State private var card: Postcard?
    /// 紙箱那張卡開著沒
    @State private var boxOpen: Bool = false
    /// 在紙箱按了「再養一隻」：等卡收起來再開對答或付費頁
    @State private var wantsAdd: Bool = false
    /// 「再養一隻」的整頁對答
    @State private var adding: Bool = false
    /// 養滿了又沒買，按「再養一隻」
    @State private var habitPaywall: Bool = false
    /// 帽架那面牆開著沒
    @State private var dressing: Bool = false
    /// 正在擺東西（完整版）
    @State private var editing: Bool
    /// 沒買的人點了架上的東西
    @State private var paywall: Bool = false
    private let purchases = Purchases.shared

    /// arranging：一進來就在擺東西（截圖用）
    init(paged: Bool = false, arranging: Bool = false) {
        self.paged = paged
        _editing = State(initialValue: arranging)
    }

    /// 回來的小花最多畫幾朵（第三批）。核心不設上限，這裡管
    static let flowerSlots = 12
    /// 擺東西的畫面一層架子坐幾隻（FarmEditor 還是等寬的格子）。寬度加總（375 寬的手機）：頁寬 335，架子左右各 8 剩 319。
    /// 在養的兩格、中間隔 8，一格 155，位子 104 放得下；畢業的三格、隔兩個 8，一格 101，位子 84 放得下
    static let raisingPerShelf = 2
    static let graduatesPerShelf = 3

    var body: some View {
        let today: DayKey = store.today
        // 擺的東西只有完整版看得到：沒買、退款就照原本自動排
        let full: Bool = purchases.can(.decor)
        let data: ShelfWallData = ShelfWallData.make(store.state, today: today, decor: full,
                                                     outfit: purchases.can(.outfit))
        let arranging: Bool = editing && full
        page(data, arranging: arranging)
            .sheet(item: $asking) { resident in
                ResidentAskCard(resident: resident, onDone: { asking = nil })
            }
            .sheet(item: $looking) { resident in
                PotatoSheet(potato: resident.potato, stay: resident.waiting ? "等著重新養" : resident.stay)
            }
            .sheet(item: $card) { one in
                PostcardSheet(card: one, onKeep: { card = nil })
            }
            .sheet(isPresented: $boxOpen, onDismiss: { boxClosed() }) {
                BoxSheet(onAdd: { askToAdd() })
            }
            .sheet(isPresented: $paywall, onDismiss: { paywallClosed() }) {
                PaywallSheet(from: .decor)
            }
            .sheet(isPresented: $habitPaywall) {
                PaywallSheet()
            }
            .fullScreenCover(isPresented: $adding) {
                AddHabitView()
            }
            .fullScreenCover(isPresented: $dressing) {
                OutfitWall(habitID: store.state.habit?.id ?? "", onDone: { dressing = false })
            }
            // 在紙箱裡把收起來的養回來，會跳回窗台：紙箱那張卡跟著收
            .onChange(of: store.page) { _, now in
                if now != 0 { boxOpen = false }
            }
    }

    /// 照自己排的順序（FarmLayout.order）。沒佈置過、沒買就是原本的先後
    static func arranged<T: Identifiable>(_ list: [T], by layout: FarmLayout?) -> [T] where T.ID == String {
        guard let layout, !layout.order.isEmpty else { return list }
        let ids: [String] = FarmArrange.sorted(list.map(\.id), by: layout.order)
        return ids.compactMap { id in list.first { $0.id == id } }
    }

    /// 平常是那面牆；擺東西的時候換成編輯畫面
    @ViewBuilder
    private func page(_ data: ShelfWallData, arranging: Bool) -> some View {
        if arranging {
            editor(data)
        } else if paged {
            wall(data)
        } else {
            wall(data)
                .navigationTitle("架子")
        }
    }

    // MARK: 擺東西

    /// 點架上的東西：買了就進編輯，沒買開付費頁
    private func startArranging() {
        if purchases.can(.decor) {
            editing = true
        } else {
            paywall = true
        }
    }

    /// 付費頁關掉：買成了直接進編輯
    private func paywallClosed() {
        if purchases.can(.decor) { editing = true }
    }

    /// 擺東西的畫面：只有架子和托盤，右上「好了」
    @ViewBuilder
    private func editor(_ data: ShelfWallData) -> some View {
        if paged {
            DomyScreen(title: "擺東西", sub: nil, trailing: {
                DomyButton("好了", size: .compact) { editing = false }
            }) {
                FarmEditor(raising: data.raising, residents: data.residents, owned: data.owned)
            }
        } else {
            DomyScreen {
                FarmEditor(raising: data.raising, residents: data.residents, owned: data.owned)
            }
            .navigationTitle("擺東西")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("好了") { editing = false }
                }
            }
        }
    }

    // MARK: 那面牆

    /// 地板、紙箱、矮櫃固定在最下面（跟另外兩面牆同一條地板線），上面那段牆才捲，紙箱與矮櫃不會跑到分頁膠囊後面。
    /// 先試軟木板兩列；放不下換一列、間隔收緊；還是放不下才捲
    private func wall(_ data: ShelfWallData) -> some View {
        GeometryReader { geo in
            // 這一頁的原點就在安全區下面，所以 top 是 0
            let room = RoomLayout(size: geo.size, top: 0, bottomInset: bottomInset)
            VStack(spacing: 0) {
                ViewThatFits(in: .vertical) {
                    if room.corkRows > 1 {
                        wallContent(data, room: room, rows: room.corkRows)
                    }
                    wallContent(data, room: room, rows: 1)
                    ScrollView {
                        wallContent(data, room: room, rows: 1)
                            .padding(.bottom, Sp.s6)
                            .frame(maxWidth: .infinity)
                    }
                    .scrollIndicators(.hidden)
                    .mask { wallFade }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                floorStrip
                    .padding(.horizontal, Sz.screenMargin)
                    .frame(maxWidth: Theme.contentMaxWidth)
                RoomFloor(height: room.floorHeight)
            }
            .overlay(alignment: .bottomLeading) {
                box(room)
            }
        }
        .wallPage()
    }

    /// 捲動的牆最下面淡出，東西不會在紙箱上面被硬切一刀
    private var wallFade: some View {
        VStack(spacing: 0) {
            Theme.shadow
            LinearGradient(colors: [Theme.shadow, Color.clear], startPoint: .top, endPoint: .bottom)
                .frame(height: Sp.s6)
        }
    }

    /// rows：軟木板幾列
    private func wallContent(_ data: ShelfWallData, room: RoomLayout, rows: Int) -> some View {
        let today: DayKey = store.today
        // 一層能排多寬：牆寬 − 56（左右各 20，木板裡左右各 8）
        let limit: CGFloat = max(0, room.contentWidth - Sz.screenMargin * 2 - Sp.s2 * 2)
        let asleep: (String) -> Bool = { id in store.state.didLog(id, on: today) }
        return VStack(spacing: 0) {
            cork(data.cards, rows: rows, today: today)
            rack(data.watching)
                .padding(.top, rows > 1 ? ShelfWallSize.rackGap : ShelfWallSize.rackGapTight)
            if data.empty {
                emptyLine
            }
            ShelfWallRows(items: data.upper, seat: data.upperSeat, limit: limit, asleep: asleep,
                          onRaising: { open($0.id) }, onResident: { tap($0) }, onThings: { startArranging() })
                .padding(.top, ShelfWallSize.shelfGap)
            ShelfWallRows(items: data.lower, seat: data.lowerSeat, limit: limit, asleep: asleep,
                          onRaising: { open($0.id) }, onResident: { tap($0) }, onThings: { startArranging() })
                .padding(.top, ShelfWallSize.shelfGap)
            if data.flowers > 0 {
                // 停了一陣子再回來記，每一次一朵。原本在地板條右邊，位子讓給矮櫃，搬到畢業的那一層下面
                FarmFlowers(count: data.flowers)
                    .padding(.top, ShelfWallSize.shelfGap)
            }
        }
        .padding(.horizontal, Sz.screenMargin)
        .padding(.top, room.wallTop)
        .frame(maxWidth: Theme.contentMaxWidth)
        // 牆上的小字封頂在 xxLarge
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: 軟木板

    /// 最近拿到的幾張（牆夠高 6 張兩列，不夠 3 張一列），不足的是空圖釘。點一張看那張，點板子看全部
    private func cork(_ cards: [Postcard], rows: Int, today: DayKey) -> some View {
        let slots: Int = rows > 1 ? RoomRule.corkSlots : RoomRule.corkRow
        let pinned: [Postcard?] = RoomRule.corkboard(cards, slots: slots)
        return Corkboard(cards: pinned,
                         isNew: { one in RoomRule.isNew(one, today: today) },
                         onCard: { one in card = one },
                         onAll: { store.route.append(.postcards) },
                         look: { one in store.state.slimeProfile(one.habit, today: one.day)?.look })
    }

    // MARK: 帽架

    /// 牆上那一排：現在用的前 4 件（收掉的不掛，Wardrobe.all），現在看的那隻戴著的那件鉤子是空的。點了攤開整面帽架。
    /// 沒有在看的那隻、或牠還是蛋：畫著但不能點
    @ViewBuilder
    private func rack(_ watching: SlimeProfile?) -> some View {
        let hatched: Bool = rackHatched(watching)
        let hooks: [OutfitItem?] = rackHooks(watching)
        if hatched {
            HatRack(items: hooks, onTap: { _ in dressing = true })
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("帽架")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { dressing = true }
        } else {
            HatRack(items: hooks, onTap: { _ in })
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("帽架")
                .accessibilityHint("孵出來才能戴")
        }
    }

    /// 現在看的那隻孵出來了沒（沒有在看的也算沒有）
    private func rackHatched(_ watching: SlimeProfile?) -> Bool {
        guard let watching else { return false }
        return watching.look.stage != .egg
    }

    /// 牆上那一排掛哪幾件：目錄前幾件，戴著的那件換成空鉤子（nil）
    private func rackHooks(_ watching: SlimeProfile?) -> [OutfitItem?] {
        var wornIDs: [String] = []
        if let watching, let worn: SlimeOutfit = watching.look.worn(full: purchases.can(.outfit)) {
            for slot in OutfitSlot.allCases {
                if let id: String = worn[slot] { wornIDs.append(id) }
            }
        }
        var hooks: [OutfitItem?] = []
        for item in Wardrobe.all.prefix(ShelfWallSize.hooks) {
            if wornIDs.contains(item.id) {
                hooks.append(nil)
            } else {
                hooks.append(item)
            }
        }
        return hooks
    }

    // MARK: 木架

    /// 一隻都沒有的時候牆上那一行字
    private var emptyLine: some View {
        Text("你養的史萊姆都會在這裡")
            .domyType(Ty.subheadline)
            .foregroundStyle(Theme.sub)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .padding(.top, Sp.s4)
    }

    /// 點在養的：換成看牠，回到窗台
    private func open(_ id: String) {
        if id != store.state.habit?.id { store.switchHabit(to: id) }
        store.route = []
        store.page = 1
    }

    /// 點畢業的：可以問的開每月問一句，其他的開牠的卡
    private func tap(_ resident: SlimeResident) {
        if resident.due && !resident.waiting {
            asking = resident
        } else {
            looking = resident
        }
    }

    // MARK: 地板、紙箱、矮櫃

    /// 木架下面到地板線那一條（高 60，不捲）：左邊空給紙箱，隔 12，右邊靠右是矮櫃（抽屜、成就貼紙）。
    /// 寬度加總：393 寬的手機內容 353，紙箱 116、隔 12，剩 225，矮櫃 212（貼紙 3 張）放得下；
    /// 375 寬（iPhone SE）剩 207，矮櫃自己改成貼紙 2 張的 176
    private var floorStrip: some View {
        HStack(alignment: .bottom, spacing: Sp.s3) {
            Color.clear
                .frame(width: ShelfWallSize.boxWidth, height: ShelfWallSize.boxClear)
                .accessibilityHidden(true)
            ShelfLowCabinet()
                .frame(maxWidth: .infinity, alignment: .bottomTrailing)
        }
    }

    /// 紙箱：離左邊 24，底壓過地板線 18
    private func box(_ room: RoomLayout) -> some View {
        StorageBox { boxOpen = true }
            .padding(.leading, room.contentLeft + RoomSize.boxLeft)
            .padding(.bottom, max(0, room.floorHeight - RoomSize.boxSink))
    }

    /// 紙箱裡按了「再養一隻」：先收卡
    private func askToAdd() {
        wantsAdd = true
        boxOpen = false
    }

    /// 紙箱那張卡收好了：還有位子開整頁對答，滿了又沒買開付費頁（跟窗台的加一個同一套）
    private func boxClosed() {
        guard wantsAdd else { return }
        wantsAdd = false
        if store.canAddHabit {
            adding = true
        } else if !purchases.isFull {
            habitPaywall = true
        }
    }

    /// 在養的那一格木板下的字：蛋還沒有名字。架上的和擺東西的畫面都用這個
    static func raisingName(_ slime: SlimeProfile) -> String {
        slime.look.stage == .egg ? "還沒孵" : slime.name
    }

    /// 幾個一層（擺東西的畫面在養的、畢業的都用）
    static func chunks<T>(_ list: [T], by size: Int) -> [[T]] {
        let step: Int = max(1, size)
        var out: [[T]] = []
        var i = 0
        while i < list.count {
            out.append(Array(list[i..<min(i + step, list.count)]))
            i += step
        }
        return out
    }
}

/// 架子上面那行小字：「在養的」「畢業的」
struct ShelfTitle: View {
    var text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .domyType(Ty.footnote)
            .fontWeight(.semibold)
            .foregroundStyle(Theme.sub)
            .padding(.horizontal, Sp.s1)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 一層架子：一排格子，木板墊在後面。每格自己把木板那一段空出來（ShelfSeat），木板下面是那一格的字
struct Shelf<Content: View>: View {
    /// 木板上面那一段多高（牠坐的地方）
    var seat: CGFloat
    @ViewBuilder var content: Content

    var body: some View {
        HStack(alignment: .top, spacing: Sp.s2) { content }
            .padding(.horizontal, Sp.s2)
            .background(alignment: .top) {
                WoodPlank().padding(.top, seat)
            }
    }
}

/// 這一層沒坐滿補的空位，每格才會一樣寬
struct FarmGap: View {
    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: Sz.hairline)
            .accessibilityHidden(true)
    }
}

/// 格子裡的固定數字
enum FarmSize {
    /// 在養的：位子多寬、最高多高（照畫板 Everyone，寬 104）
    static let raisingSlot: CGFloat = 104 // domy-ignore: 插畫尺寸
    static let raisingTallest: CGFloat = 96 // domy-ignore: 插畫尺寸
    /// 畢業的：一層三隻，小一點（照畫板 Everyone，寬 84）
    static let graduateSlot: CGFloat = 84 // domy-ignore: 插畫尺寸
    static let graduateTallest: CGFloat = 78 // domy-ignore: 插畫尺寸
    /// 腳往木板裡坐下去多少，看起來才是坐在木板上
    static let sit: CGFloat = 3 // domy-ignore: 插畫位置
    static let dot: CGFloat = 10 // domy-ignore: 可以問的小圓點
    /// 小花多大、那一排多高、一個位子多寬（頁窄的時候照頁寬平分）
    static let flower: CGFloat = 18 // domy-ignore: 插畫尺寸
    static let flowerRow: CGFloat = 26 // domy-ignore: 插畫尺寸，花加上下錯開
    static let flowerStep: CGFloat = 26 // domy-ignore: 插畫位置
    /// 第幾朵放第幾個位子（0 是最左邊）：從中間往兩邊，多一朵原本的不會移位
    static let flowerOrder: [Int] = [5, 6, 3, 8, 1, 10, 4, 7, 2, 9, 0, 11] // domy-ignore: 插畫位置
    /// 每個位子高低錯開幾點、歪多少（弧度）。寫死的，不用亂數
    static let flowerRise: [CGFloat] = [2, -3, 1, -2, 3, -1, 2, -3, 0, 3, -2, 1] // domy-ignore: 插畫位置
    static let flowerTurn: [Double] = [0.2, -0.3, 0.5, 0.1, -0.4, 0.3, -0.1, 0.4, -0.5, 0.2, -0.2, 0.6] // domy-ignore: 插畫位置

    /// 木板上面那一段多高：草帽、配件高出位子的那一截也算進去。同一層每格一樣高，腳才會在同一條線上。
    /// crowned: false 是這幾層沒有人頭上有東西（在養的都還沒到成體），不留那一截
    static func seat(slot: CGFloat, tallest: CGFloat, crowned: Bool = true) -> CGFloat {
        (crowned ? slot * SlimeView.headroom : 0) + tallest
    }

    /// 在養的這幾隻有沒有人頭上有東西：地點配件（小芽、旗子、鉛筆），或戴著帽子、頭上的小東西。
    /// outfit 是穿戴現在能不能用（Purchases.shared.can(.outfit)），沒買的不畫穿戴，也就不用留
    static func crowned(_ looks: [SlimeLook], outfit: Bool) -> Bool {
        looks.contains { look in
            look.traits.contains(where: { $0.gene == .place }) || look.topped(full: outfit)
        }
    }

    /// 擺東西的架子：木板上面那一段多高。最高的吊飾 75、最高的擺飾 61，都放得下
    static let decorSeat: CGFloat = 80 // domy-ignore: 插畫尺寸
    /// 架上的紀念品畫多大（窗台上是 26，架子上放大）
    static let keepsake: CGFloat = 44 // domy-ignore: 插畫尺寸
}

/// 回來的小花：畢業的架子下面一排（跟著牆一起捲），位子固定。花只是擺著，不能點
private struct FarmFlowers: View {
    /// 實際幾朵，讀屏念這個；畫的時候最多 FarmView.flowerSlots
    var count: Int
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let garden: Theme.Garden = Theme.garden(scheme)
        // 直接長在牆上：用深一階的小花瓣色，淺色的牆上才看得出來
        let petalColor: Color = garden.flowerPetalSmall
        let slots: Int = min(FarmView.flowerSlots, FarmSize.flowerOrder.count)
        let shown: Int = max(0, min(count, slots))
        let order: [Int] = FarmSize.flowerOrder
        let rise: [CGFloat] = FarmSize.flowerRise
        let turn: [Double] = FarmSize.flowerTurn
        let r: CGFloat = FarmSize.flower / 2
        let widest: CGFloat = FarmSize.flowerStep
        Canvas { ctx, size in
            let step: CGFloat = min(widest, size.width / CGFloat(slots))
            let left: CGFloat = (size.width - step * CGFloat(slots)) / 2
            for i in 0..<shown {
                let slot: Int = order[i]
                var g = ctx
                g.translateBy(x: left + step * (CGFloat(slot) + 0.5), y: size.height / 2 + rise[slot % rise.count])
                g.rotate(by: .radians(turn[slot % turn.count]))
                for k in 0..<5 {
                    var petal = g
                    petal.rotate(by: .radians(Double(k) * 2 * Double.pi / 5))
                    petal.fill(Path(ellipseIn: CGRect(x: -r * 0.4, y: -r, width: r * 0.8, height: r)),
                               with: .color(petalColor))
                }
                g.fill(Path(ellipseIn: CGRect(x: -r * 0.3, y: -r * 0.3, width: r * 0.6, height: r * 0.6)),
                       with: .color(garden.flowerCore))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: FarmSize.flowerRow)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("花 \(count) 朵")
        .accessibilityAddTraits(.isImage)
    }
}

/// 架子上的一格：牠坐在木板上，木板那一段空出來（木板由 Shelf 墊在後面），下面是字。
/// 在養的、畢業的格子共用；整格都是可點的範圍
struct ShelfSeat<Words: View>: View {
    var look: SlimeLook
    /// 位子多寬、最高多高
    var slot: CGFloat
    var tallest: CGFloat
    var asleep: Bool
    /// 頭上要不要留草帽、配件那一截；要跟這一層 Shelf 的 seat 用同一個值，木板才對得上
    var crowned: Bool = true
    @ViewBuilder var words: Words

    var body: some View {
        let width: CGFloat = SlimeView.fitted(look.kind, width: slot, height: tallest)
        VStack(spacing: 0) {
            // 坐著不動：一整面牆都在動會很吵，也耗電
            SlimeView(look: look, width: width, asleep: asleep, moving: false)
                .offset(y: FarmSize.sit)
                .frame(maxWidth: .infinity)
                .frame(height: FarmSize.seat(slot: slot, tallest: tallest, crowned: crowned), alignment: .bottom)
            Color.clear
                .frame(height: HomeSize.plank)
                .accessibilityHidden(true)
            // 木板到字 8，兩行字之間 4
            VStack(spacing: Sp.s1) { words }
                .frame(maxWidth: .infinity)
                .padding(.top, Sp.s2)
        }
        .frame(maxWidth: .infinity, minHeight: Sz.touch)
        .contentShape(Rectangle())
    }
}

// MARK: - 每月問一句

/// 問居民一句「最近還在嗎」。大家頁點格子、打開 app 自動跳的那張（WeekView 的 BasketAsk）都用這張
struct ResidentAskCard: View {
    var resident: SlimeResident
    var onDone: () -> Void
    @Environment(Store.self) private var store

    private static let slimeWidth: CGFloat = 140 // domy-ignore: 插畫尺寸
    private static let slimeHeight: CGFloat = 124 // domy-ignore: 插畫尺寸

    var body: some View {
        let look: SlimeLook = resident.slime.look
        let width: CGFloat = SlimeView.fitted(look.kind, width: ResidentAskCard.slimeWidth,
                                              height: ResidentAskCard.slimeHeight)
        // 現在算一次：格子帶進來的那份可能是改名字之前的
        let slime: SlimeProfile = store.state.slimeProfile(resident.id, today: store.today) ?? resident.slime
        SheetFrame {
            SlimeView(look: look, width: width)
                .frame(maxWidth: .infinity)
                // 草帽高出位子，不要頂到卡的上緣
                .padding(.top, width * SlimeView.headroom)
                // 讀屏念牠的名字，不念角色名
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(slime.name)，\(look.stage.label)")
                .accessibilityAddTraits(.isImage)
            // 取過名字的才多這一行；沒取過的卡跟原本一樣
            if slime.name != slime.kindName {
                Text(slime.name)
                    .domyType(Ty.subheadline)
                    .foregroundStyle(Theme.sub)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
            }
            Text("「\(resident.potato.floor)」\n最近還在嗎？")
                .domyType(Ty.title2)
                .foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
                .padding(.bottom, Sp.s2)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: Sp.s2) {
                DomyButton("還在，跟平常一樣") { answer(true) }
                DomyButton("最近掉了，想重新養", variant: .secondary) { answer(false) }
            }
        }
    }

    private func answer(_ still: Bool) {
        store.answerBasket(resident.potato, still: still)
        onDone()
    }
}
