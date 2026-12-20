import Foundation

/// App Store 上的最新版本，和它的頁面
struct UpdateRelease: Equatable {
    let version: String
    let page: URL
}

/// 問 Apple 的 iTunes Lookup：只帶 Bundle ID 和地區，不帶任何使用者資料
enum UpdateLookup {
    struct BadStatus: Error {}

    /// 整趟最多等幾秒
    static let limit: Double = 10
    private static let pageHosts: Set = ["apps.apple.com", "itunes.apple.com"]

    private struct Reply: Decodable {
        let resultCount: Int
        let results: [Found]
    }

    private struct Found: Decodable {
        let version: String?
        let trackViewUrl: String?
        let trackId: Int?
    }

    static func request(bundleID: String, country: String) -> URLRequest? {
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "itunes.apple.com"
        parts.path = "/lookup"
        parts.queryItems = [URLQueryItem(name: "bundleId", value: bundleID), URLQueryItem(name: "country", value: country)]
        return parts.url.map { URLRequest(url: $0, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: limit) }
    }

    /// 每次開一個不留 cookie、不留快取的連線，用完就收
    static func load(_ request: URLRequest) async throws -> Data {
        let setup = URLSessionConfiguration.ephemeral
        setup.urlCache = nil
        setup.timeoutIntervalForRequest = limit
        setup.timeoutIntervalForResource = limit
        let session = URLSession(configuration: setup)
        defer { session.finishTasksAndInvalidate() }
        let (data, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw BadStatus() }
        return data
    }

    /// 讀不懂、沒有這個 app（還沒上架、這個地區沒有）、版本號不是數字、湊不出頁面：一律 nil，當作沒有新版本
    static func parse(_ data: Data, country: String) -> UpdateRelease? {
        guard let reply = try? JSONDecoder().decode(Reply.self, from: data), reply.resultCount > 0,
              let found = reply.results.first, let version = found.version, AppVersion.compare(version, version) != nil,
              let page = trusted(found.trackViewUrl) ?? found.trackId.flatMap({ storePage(String($0), country: country) })
        else { return nil }
        return UpdateRelease(version: version, page: page)
    }

    /// 沒有數字 ID（還沒上架，只有測試鈕會遇到）：開這個地區的 App Store 首頁
    static func storePage(_ storeID: String, country: String) -> URL? {
        let front = "https://apps.apple.com/\(country)"
        return URL(string: storeID.isEmpty ? front : "\(front)/app/id\(storeID)")
    }

    /// 外面來的網址先驗：只准 https、只准 App Store 的網域
    private static func trusted(_ text: String?) -> URL? {
        guard let text, let parts = URLComponents(string: text), parts.scheme?.lowercased() == "https",
              let host = parts.host?.lowercased(), pageHosts.contains(host)
        else { return nil }
        return parts.url
    }
}
