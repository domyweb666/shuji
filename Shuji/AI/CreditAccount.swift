import Foundation
import Security

/// 匿名帳號：一個 UUID，伺服器照它記免費的次數（docs/完整版買斷-規格.md）。
/// 存在 iCloud 鑰匙圈，換手機、重裝 app 都還在。鑰匙圈的名字還是舊的 credits，不能改，改了就對不到原本的帳號。
/// 走自己電腦的 Claude 不經過伺服器，不送帳號。
enum CreditAccount {
    private static let base: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "org.domyweb.shuji.credits",
        kSecAttrAccount as String: "account",
        kSecAttrSynchronizable as String: kCFBooleanTrue as Any,
    ]
    /// 鑰匙圈存不進去時的退路：只在這支手機
    private static let fallbackKey = "shuji.credits.account"

    @MainActor private static var cached: String?

    @MainActor static var id: String {
        if let cached { return cached }
        let found = load() ?? UserDefaults.standard.string(forKey: fallbackKey)
        let id = found ?? UUID().uuidString
        if found == nil, !save(id) { UserDefaults.standard.set(id, forKey: fallbackKey) }
        cached = id
        return id
    }

    private static func load() -> String? {
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data, let s = String(data: data, encoding: .utf8), !s.isEmpty else { return nil }
        return s
    }

    private static func save(_ id: String) -> Bool {
        var item = base
        item[kSecValueData as String] = Data(id.utf8)
        // 要跟著 iCloud 走就不能用 ThisDeviceOnly
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}
