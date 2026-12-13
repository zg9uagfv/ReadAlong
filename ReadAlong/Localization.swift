import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en = "en"

    static let userDefaultsKey = "appLanguage"

    var id: Self { self }

    var resolved: ResolvedLanguage {
        switch self {
        case .zhHans:
            return .zhHans
        case .en:
            return .en
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? "en"
            return preferred.hasPrefix("zh") ? .zhHans : .en
        }
    }

    func displayName(in resolved: ResolvedLanguage) -> String {
        switch self {
        case .system:
            return resolved == .zhHans ? "跟随系统" : "System"
        case .zhHans:
            return "简体中文"
        case .en:
            return "English"
        }
    }

    func shortLabel(in resolved: ResolvedLanguage) -> String {
        switch self {
        case .system:
            return resolved == .zhHans ? "系统" : "Auto"
        case .zhHans:
            return "中文"
        case .en:
            return "EN"
        }
    }

    static func current() -> AppLanguage {
        guard let raw = UserDefaults.standard.string(forKey: userDefaultsKey),
              let language = AppLanguage(rawValue: raw) else {
            return .system
        }
        return language
    }

    static func currentResolved() -> ResolvedLanguage {
        current().resolved
    }
}

enum ResolvedLanguage: Equatable {
    case zhHans
    case en

    var locale: Locale {
        switch self {
        case .zhHans: return Locale(identifier: "zh-Hans")
        case .en: return Locale(identifier: "en-US")
        }
    }
}

@MainActor
final class LocalizationManager: ObservableObject {
    static let shared = LocalizationManager()

    @Published var language: AppLanguage {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: AppLanguage.userDefaultsKey)
        }
    }

    private init() {
        self.language = AppLanguage.current()
    }

    var resolved: ResolvedLanguage {
        language.resolved
    }

    var isChinese: Bool {
        resolved == .zhHans
    }

    var locale: Locale {
        resolved.locale
    }

    func t(_ zh: String, _ en: String) -> String {
        resolved == .zhHans ? zh : en
    }
}

enum L10n {
    static var isChinese: Bool {
        AppLanguage.currentResolved() == .zhHans
    }

    static func t(_ zh: String, _ en: String) -> String {
        AppLanguage.currentResolved() == .zhHans ? zh : en
    }
}
