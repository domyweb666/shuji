import Foundation

// 窗外的落腳處（docs/玩法研究-GamRef-2026-12-22.md「彈出窗外」）：十扇窗、每扇五個，共五十張明信片。
// x、y 是窗景圖（816×994）寬高的比例，指牠腳踩的地方；size 是牠在那裡多寬（圖寬的倍數）；tilt 歪幾度；
// reach 是落腳處抓得住的半寬（圖寬的倍數），高的、窄的地方也要彈得到（FlingTests 會掃一遍）。
// 編號會存進存檔：改名字、句子、位置可以，編號不准改、不准刪。

/// 牠在那裡的表情
enum SpotFace: Equatable {
    case open, happy, shut, squeeze
}

struct HomeSpot: Identifiable, Equatable {
    var id: String
    var view: HomeView
    var name: String
    var x: Double
    var y: Double
    var size: Double
    var tilt: Double
    var face: SpotFace
    var reach: Double
    /// 第一次去，寫在明信片上
    var first: String
    /// 又去了一次，回來講這句
    var again: String

    static func of(_ view: HomeView) -> [HomeSpot] { all.filter { $0.view == view } }
    static func find(_ id: String) -> HomeSpot? { all.first { $0.id == id } }

    private static func make(_ view: HomeView, _ id: String, _ name: String, _ x: Double, _ y: Double, _ size: Double,
                             _ tilt: Double, _ face: SpotFace, _ reach: Double, _ first: String, _ again: String) -> HomeSpot {
        HomeSpot(id: "\(view.rawValue.lowercased()).\(id)", view: view, name: name, x: x, y: y, size: size, tilt: tilt,
                 face: face, reach: reach, first: first, again: again)
    }

    private static let daotian: [HomeSpot] = [
        make(.daotian, "palm", "檳榔樹上", 0.11, 0.335, 0.14, -6.0, .open, 0.1,
             "葉子很會晃，我抱著不放。", "上面有一顆檳榔，沒吃。"),
        make(.daotian, "peak", "山頂", 0.675, 0.24, 0.13, 0.0, .happy, 0.13,
             "我喊了一聲，山也喊了一聲。", "這次換山先喊。"),
        make(.daotian, "roof", "紅屋頂", 0.745, 0.505, 0.13, 5.0, .shut, 0.1,
             "瓦片熱熱的，剛好睡覺。", "屋子裡在煮飯，好香。"),
        make(.daotian, "rail", "鐵道上", 0.36, 0.605, 0.14, 0.0, .open, 0.13,
             "等了好久，沒有火車。", "火車來了！我有讓路。"),
        make(.daotian, "egret", "白鷺旁邊", 0.69, 0.85, 0.17, -4.0, .happy, 0.12,
             "牠單腳站。我沒有腳。", "牠看了我一眼，繼續站。"),
    ]

    private static let yinghua: [HomeSpot] = [
        make(.yinghua, "branch", "櫻花枝上", 0.63, 0.2, 0.14, 7.0, .happy, 0.12,
             "滿頭都是花瓣，先不拍掉。", "有一朵剛好開在我旁邊。"),
        make(.yinghua, "snow", "雪山頂", 0.468, 0.325, 0.13, 0.0, .squeeze, 0.1,
             "好冰，屁股好冰。", "這次有墊一片葉子。"),
        make(.yinghua, "bridge", "紅橋上", 0.5, 0.54, 0.15, 0.0, .open, 0.13,
             "橋上可以看到兩邊的水。", "有魚從橋下過去，我揮手了。"),
        make(.yinghua, "petal", "花瓣船上", 0.37, 0.778, 0.16, -5.0, .shut, 0.13,
             "漂著漂著就睡著了。", "今天換一片大的坐。"),
        make(.yinghua, "grass", "草地上", 0.9, 0.72, 0.17, 4.0, .happy, 0.12,
             "滾下去，再走上來。", "今天滾了四次。"),
    ]

    private static let shancheng: [HomeSpot] = [
        make(.shancheng, "lantern", "燈籠上", 0.7, 0.187, 0.12, -6.0, .open, 0.11,
             "坐上去，燈籠就歪了。", "晚上會亮，肚子暖暖的。"),
        make(.shancheng, "eaves", "老屋頂", 0.17, 0.378, 0.15, 0.0, .squeeze, 0.13,
             "下雨，屋頂好滑。", "找到一塊不滑的瓦。"),
        make(.shancheng, "far", "遠遠的屋頂", 0.52, 0.478, 0.12, 4.0, .happy, 0.11,
             "從這裡看，我家好小。", "有人在屋裡唱歌。"),
        make(.shancheng, "awning", "紅雨棚上", 0.87, 0.655, 0.16, -5.0, .happy, 0.12,
             "雨打在上面，咚咚咚。", "跳一下，雨棚也跳一下。"),
        make(.shancheng, "stairs", "石階上", 0.42, 0.79, 0.17, 0.0, .shut, 0.14,
             "爬到一半，先休息。", "數到第三十階，忘了。"),
    ]

    private static let haibian: [HomeSpot] = [
        make(.haibian, "light", "燈塔頂", 0.168, 0.225, 0.13, 4.0, .open, 0.11,
             "看得到家裡的窗戶。", "燈亮的時候，我變成黃的。"),
        make(.haibian, "cloud", "大雲上", 0.6, 0.32, 0.16, -5.0, .shut, 0.17,
             "踩下去沒有底，我坐邊邊。", "有一塊長得像地瓜。"),
        make(.haibian, "boat", "帆船上", 0.63, 0.605, 0.11, 9.0, .squeeze, 0.1,
             "坐船會暈，下次還要坐。", "船長是一隻海鷗。"),
        make(.haibian, "umbrella", "陽傘上", 0.12, 0.755, 0.16, 14.0, .happy, 0.11,
             "滑下來兩次。", "今天曬得有點QQ的。"),
        make(.haibian, "shell", "貝殼旁邊", 0.78, 0.89, 0.17, 0.0, .open, 0.12,
             "敲門，沒人在。", "撿到沙子，掉了一路。"),
    ]

    private static let yinxing: [HomeSpot] = [
        make(.yinxing, "treetop", "銀杏樹頂", 0.2, 0.165, 0.15, -5.0, .happy, 0.14,
             "整棵樹都是黃的，我不是。", "藏在葉子裡，沒人找到。"),
        make(.yinxing, "tower", "鐘樓上", 0.5, 0.312, 0.13, 0.0, .open, 0.1,
             "鐘響的時候，我抖了一下。", "這次有先摀耳朵。"),
        make(.yinxing, "yellow", "小銀杏樹上", 0.72, 0.3, 0.14, 6.0, .shut, 0.12,
             "葉子一直掉到我臉上。", "接到三片，都送樹了。"),
        make(.yinxing, "leaves", "葉子堆", 0.13, 0.835, 0.17, 0.0, .happy, 0.12,
             "跳進去，找不到自己。", "裡面還有一隻瓢蟲。"),
        make(.yinxing, "bench", "長椅上", 0.91, 0.81, 0.16, 0.0, .shut, 0.12,
             "旁邊的人在看書，我看他。", "今天整張椅子都是我的。"),
    ]

    private static let dingceng: [HomeSpot] = [
        make(.dingceng, "line", "曬衣繩上", 0.4, 0.297, 0.13, 3.0, .squeeze, 0.12,
             "跟襪子一起晃。", "我也是洗好的。"),
        make(.dingceng, "tank", "水塔頂", 0.845, 0.357, 0.14, 0.0, .open, 0.12,
             "夕陽在這裡最大顆。", "水塔裡有咕嚕聲。"),
        make(.dingceng, "shed", "綠棚子上", 0.68, 0.575, 0.14, -4.0, .happy, 0.12,
             "鐵皮踩起來會響。", "輕輕踩也會響。"),
        make(.dingceng, "wall", "矮牆上", 0.48, 0.765, 0.16, 0.0, .shut, 0.15,
             "牆還是溫的，趴著不想動。", "今天有一隻貓也在趴。"),
        make(.dingceng, "pot", "盆栽裡", 0.11, 0.875, 0.17, -6.0, .happy, 0.12,
             "我假裝是一顆種子。", "旁邊長出一片新葉子。"),
    ]

    private static let yundao: [HomeSpot] = [
        make(.yundao, "mill", "風車上", 0.315, 0.25, 0.13, 5.0, .squeeze, 0.11,
             "轉三圈，天在下面。", "這次轉五圈，沒有吐。"),
        make(.yundao, "balloon", "熱氣球裡", 0.665, 0.24, 0.12, -3.0, .happy, 0.11,
             "底下的雲看起來像飯。", "飛得很慢，剛好。"),
        make(.yundao, "islet", "小樹島", 0.14, 0.58, 0.13, 0.0, .open, 0.12,
             "這座島站我一個就滿了。", "樹長高了一點點。"),
        make(.yundao, "moon", "圓月島", 0.8, 0.567, 0.15, 0.0, .shut, 0.13,
             "離月亮很近，也不能吃。", "樹下很涼，睡了一下。"),
        make(.yundao, "sea", "雲海上", 0.38, 0.8, 0.18, -4.0, .happy, 0.16,
             "軟軟的，跟我一樣。", "走一步，沉一步。"),
    ]

    private static let xueye: [HomeSpot] = [
        make(.xueye, "chimney", "煙囪上", 0.51, 0.337, 0.12, 0.0, .happy, 0.1,
             "屁股熱熱的，不想下來。", "今天的煙是湯的味道。"),
        make(.xueye, "mount", "雪山頂", 0.335, 0.28, 0.13, -5.0, .squeeze, 0.12,
             "風好大，臉都歪了。", "在上面放了一顆小石頭。"),
        make(.xueye, "pine", "松樹頂", 0.8, 0.415, 0.14, 6.0, .open, 0.12,
             "雪掉下去，樹就彈起來。", "抖一抖，下了一場小雪。"),
        make(.xueye, "door", "小屋門口", 0.5, 0.615, 0.15, 0.0, .open, 0.13,
             "聞到湯的味道，在門口站了一下。", "門開了一點點，有光。"),
        make(.xueye, "snowman", "雪人旁邊", 0.27, 0.88, 0.17, 0.0, .happy, 0.13,
             "牠不講話，我也不講話。", "牠今天比較瘦。"),
    ]

    private static let jingyu: [HomeSpot] = [
        make(.jingyu, "whale", "鯨魚背上", 0.345, 0.262, 0.15, -6.0, .happy, 0.19,
             "牠不知道我在上面。", "今天牠唱歌，背會震。"),
        make(.jingyu, "fish", "魚群裡", 0.4, 0.52, 0.14, 8.0, .open, 0.14,
             "排隊排到一半，牠們轉彎了。", "我現在是第六隻。"),
        make(.jingyu, "jelly", "水母頭上", 0.815, 0.39, 0.14, 0.0, .open, 0.12,
             "不能摸。我摸了。", "跟牠學漂，學不會。"),
        make(.jingyu, "coral", "珊瑚裡", 0.13, 0.79, 0.17, -12.0, .shut, 0.12,
             "裡面有人在睡午覺。", "卡住一下下，已經好了。"),
        make(.jingyu, "star", "海星旁邊", 0.7, 0.9, 0.17, 0.0, .shut, 0.12,
             "牠一整天沒動，我也沒動。", "牠今天換了位置，差一點點。"),
    ]

    private static let baobing: [HomeSpot] = [
        make(.baobing, "cherry", "山尖上", 0.473, 0.18, 0.14, 7.0, .open, 0.12,
             "山尖好尖，只站得下我。", "今天有雲從腳下過去。"),
        make(.baobing, "flag", "冰旗上", 0.105, 0.37, 0.13, -9.0, .happy, 0.1,
             "有人以為我在賣冰。", "風一吹，我跟著轉了三圈。"),
        make(.baobing, "pudding", "大石頭上", 0.81, 0.605, 0.16, 0.0, .shut, 0.12,
             "石頭上有雪，坐下去涼涼的。", "我把雪拍平了，比較好坐。"),
        make(.baobing, "taro", "石頭堆", 0.32, 0.628, 0.14, 5.0, .open, 0.1,
             "這幾顆都不理我。", "找到一顆跟我一樣圓的。"),
        make(.baobing, "pearl", "雪地上", 0.7, 0.88, 0.17, -4.0, .happy, 0.12,
             "踩一步，留一個圓圓的印子。", "昨天的印子不見了，再踩一次。"),
    ]

    static let all: [HomeSpot] = daotian + yinghua + shancheng + haibian + yinxing
        + dingceng + yundao + xueye + jingyu + baobing
}
