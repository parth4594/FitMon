import Foundation

/// Values injected at build time from Config/Secrets.xcconfig (gitignored, mirrors the
/// repo's .env) via Info.plist. Nothing secret is hard-coded in source.
struct AppConfig {
    let supabaseURL: URL?
    let supabaseAnonKey: String
    let supabaseEmail: String
    let supabasePassword: String

    static let current = AppConfig(bundle: .main)

    init(bundle: Bundle) {
        func value(_ key: String) -> String {
            let raw = (bundle.object(forInfoDictionaryKey: key) as? String) ?? ""
            // Unset xcconfig variables come through as "" or as the literal "$(KEY)".
            return raw.hasPrefix("$(") ? "" : raw.trimmingCharacters(in: .whitespaces)
        }
        let host = value("SUPABASE_HOST")
        supabaseURL = host.isEmpty ? nil : URL(string: "https://\(host)")
        supabaseAnonKey = value("SUPABASE_ANON_KEY")
        supabaseEmail = value("SUPABASE_EMAIL")
        supabasePassword = value("SUPABASE_PASSWORD")
    }

    var isSupabaseConfigured: Bool {
        supabaseURL != nil && !supabaseAnonKey.isEmpty && !supabaseEmail.isEmpty && !supabasePassword.isEmpty
    }
}
