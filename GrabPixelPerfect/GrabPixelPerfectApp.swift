import SwiftUI
import CoreText
import UserNotifications

@main
struct GrabPixelPerfectApp: App {
    @State private var auth = AuthStore()
    @State private var lang = LanguageStore()

    init() {
        AppFont.registerAll()
        UNUserNotificationCenter.current().delegate = PushDelegate.shared
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if auth.isAuthenticated {
                    MainTabView()
                        .transition(.opacity)
                } else {
                    AuthFlowView()
                        .transition(.opacity)
                }
            }
            .environment(auth)
            .environment(lang)
            .environment(\.layoutDirection, lang.current.layoutDirection)
            .environment(\.locale, lang.current.locale)
            .animation(.easeInOut(duration: 0.35), value: auth.isAuthenticated)
            .preferredColorScheme(.light)
            .task {
                PushNotifications.requestAuthorization()
            }
        }
    }
}

enum AppFont {
    static let regular = "thmanyahsans-Regular"
    static let medium = "thmanyahsans-Medium"
    static let bold = "thmanyahsans-Bold"

    static func registerAll() {
        for file in ["ThmanyahSans-Regular", "ThmanyahSans-Medium", "ThmanyahSans-Bold"] {
            guard let url = Bundle.main.url(forResource: file, withExtension: "otf") else { continue }
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
    }
}

extension Font {
    /// Returns Thmanyah Sans at the requested size, choosing Regular / Medium / Bold
    /// based on the requested weight. Falls back to system gracefully if missing.
    static func thmanyah(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let postScript: String
        switch weight {
        case .bold, .heavy, .black:
            postScript = AppFont.bold
        case .medium, .semibold:
            postScript = AppFont.medium
        default:
            postScript = AppFont.regular
        }
        return .custom(postScript, size: size)
    }

    // Backwards-compatible single-argument helpers.
    static func thmanyah(_ size: CGFloat) -> Font { thmanyah(size: size) }
    static func thmanyahMedium(_ size: CGFloat) -> Font { thmanyah(size: size, weight: .medium) }
    static func thmanyahBold(_ size: CGFloat) -> Font { thmanyah(size: size, weight: .bold) }
}
