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

    static let privacyURL = URL(string: "https://konstantingreger.net/datenschutz/#randoo-iphone")!
    static let imprintURL = URL(string: "https://konstantingreger.net/impressum/")!
    static let webAppURL = URL(string: "https://demo.konstantingreger.net/randoo/")!
    static let mapCopyrightURL = URL(string: "https://www.openstreetmap.org/copyright")!

    /// Version and build as testers should quote them, "0.1.0 (3)".
    static var version: String { "\(value("CFBundleShortVersionString")) (\(value("CFBundleVersion")))" }

    private static func value(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String)?
            .trimmingCharacters(in: .whitespaces) ?? ""
    }
}
