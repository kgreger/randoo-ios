import Foundation

/// Settings baked into Info.plist from Config/*.xcconfig at build time.
enum AppConfig {
    static let supabaseURL: URL = {
        let host = value("SupabaseHost")
        guard !host.isEmpty, let url = URL(string: "https://\(host)") else {
            fatalError("SupabaseHost is missing. Fill in Config/Secrets.xcconfig.")
        }
        return url
    }()

    static let supabaseKey: String = {
        let key = value("SupabasePublishableKey")
        guard !key.isEmpty else {
            fatalError("SupabasePublishableKey is missing. Fill in Config/Secrets.xcconfig.")
        }
        return key
    }()

    static let mapStyleURL: URL = URL(string: value("MapStyleURL"))
        ?? URL(string: "https://tiles.openfreemap.org/styles/liberty")!

    private static func value(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }
}
