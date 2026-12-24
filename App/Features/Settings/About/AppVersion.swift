import Foundation

enum AppVersion {
    /// "2.0".
    static var number: String { value("CFBundleShortVersionString") }
    static var build: String { value("CFBundleVersion") }

    private static func value(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
    }
}
