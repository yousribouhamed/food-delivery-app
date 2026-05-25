import SwiftUI

// MARK: - Language model

enum AppLang: String, CaseIterable, Hashable {
    case ar
    case en

    var isRTL: Bool { self == .ar }
    var layoutDirection: LayoutDirection { isRTL ? .rightToLeft : .leftToRight }
    var displayName: String { self == .ar ? "العربية" : "English" }
    var flag: String { self == .ar ? "🇩🇿" : "🇬🇧" }
    var locale: Locale { Locale(identifier: self == .ar ? "ar_DZ" : "en_US") }
}

// MARK: - Language store (Observable)

@Observable
final class LanguageStore {
    /// Shared singleton so non-View contexts (data models, static factories) can read
    /// the active language. Views should also inject this via .environment(...) so the
    /// observation framework re-renders them when `current` changes.
    static let shared = LanguageStore()

    var current: AppLang = .ar {
        didSet { LanguageStore._currentMirror = current }
    }

    /// Lightweight non-observed mirror used by the free `tr(...)` helper so calls in
    /// purely synchronous code (data struct factories) stay cheap.
    static var _currentMirror: AppLang = .ar

    /// Pick the right copy for the active language.
    func tr(_ ar: String, _ en: String) -> String {
        current == .ar ? ar : en
    }

    /// Mirror SF Symbol direction so chevrons feel natural in both layouts.
    /// Pass the Arabic variant (forward-pointing in RTL); we flip to backward in LTR.
    func chevron(forward: Bool = true) -> String {
        switch (current, forward) {
        case (.ar, true): return "chevron.right"   // visually back-arrow in RTL
        case (.en, true): return "chevron.right"   // forward arrow in LTR
        case (.ar, false): return "chevron.left"
        case (.en, false): return "chevron.left"
        }
    }

    /// "Back" chevron that always points opposite to reading direction.
    var backChevron: String { current == .ar ? "chevron.right" : "chevron.left" }
    /// Disclosure chevron that always points toward reading direction.
    var disclosureChevron: String { current == .ar ? "chevron.left" : "chevron.right" }
}

/// Global helper for non-View contexts (data struct factories, plain models).
/// Reads from `LanguageStore.shared.current` — these call sites are not observed
/// by SwiftUI, so wrap them in `static var { ... }` (not `static let`) if you need
/// the value to re-evaluate when the user switches language.
func tr(_ ar: String, _ en: String) -> String {
    LanguageStore._currentMirror == .ar ? ar : en
}

// MARK: - Convenience helpers

extension View {
    /// Apply the layout direction for the current language store.
    func appLayout(_ store: LanguageStore) -> some View {
        environment(\.layoutDirection, store.current.layoutDirection)
    }
}

// MARK: - Currency / price formatting

enum PriceFormat {
    static func amount(_ value: Double, lang: AppLang) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = value.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
        formatter.locale = lang.locale
        let n = formatter.string(from: NSNumber(value: value)) ?? "\(value)"
        return lang == .ar ? "\(n) دج" : "\(n) DA"
    }

    static func amount(_ value: Int, lang: AppLang) -> String {
        amount(Double(value), lang: lang)
    }
}
