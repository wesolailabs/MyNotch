import Foundation

enum NotchLanguage {
    // Use one language for the entire process, including AppKit panels and menus.
    static let initial = UserDefaults.standard.string(forKey: "notchLanguage") ?? "system"
    static let spanish = initial == "es" || (initial == "system" && Locale.preferredLanguages.first?.hasPrefix("es") == true)
    static let catalog = Bundle.main.url(forResource: spanish ? "es" : "en", withExtension: "lproj")
        .flatMap { Bundle(url: $0) } ?? Bundle.main

    static func select(_ value: String) {
        // This preference is scoped to the app's bundle identifier.
        if value == "system" {
            UserDefaults.standard.removeObject(forKey: "AppleLanguages")
        } else {
            UserDefaults.standard.set([value], forKey: "AppleLanguages")
        }
    }
}

func L(_ key: String) -> String {
    NotchLanguage.catalog.localizedString(forKey: key, value: key, table: nil)
}
