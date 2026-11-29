import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system
    case english = "en"
    case traditionalChinese = "zh-Hant"

    var id: String { rawValue }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System Default"
        case .english: "English"
        case .traditionalChinese: "Traditional Chinese"
        }
    }

    var locale: Locale {
        if self == .system {
            return Locale(identifier: resourceContainerBundle.preferredLocalizations.first ?? Locale.current.identifier)
        }
        return Locale(identifier: rawValue)
    }

    private var resourceContainerBundle: Bundle {
        if Bundle.main.path(forResource: "en", ofType: "lproj") != nil {
            return .main
        }
        return .module
    }

    private var localizationBundle: Bundle {
        guard self != .system,
              let path = resourceContainerBundle.path(forResource: rawValue, ofType: "lproj"),
              let bundle = Bundle(path: path) else {
            return resourceContainerBundle
        }
        return bundle
    }

    func localizedString(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Localizable", bundle: localizationBundle, value: key, comment: "")
    }

    func localizedFormat(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: localizedString(key), locale: locale, arguments: arguments)
    }
}
