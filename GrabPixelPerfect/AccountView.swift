import SwiftUI
import MapKit
import CoreLocation

// MARK: - Public entry

struct AccountView: View {
    var body: some View {
        NavigationStack {
            AccountContent()
        }
    }
}

// MARK: - Routes & model

enum AccountRoute: Hashable {
    case orders, offers, vouchers, help, about, addresses
    case settings, updateEmail, updatePassword, updatePhone
    case addAddress
    case liveChat, emailSupport
}

// MARK: - Saved addresses store

struct SavedAddressEntry: Identifiable, Hashable {
    enum Label: String, CaseIterable, Hashable {
        case home, work, other

        var iconName: String {
            switch self {
            case .home: return "house.fill"
            case .work: return "briefcase.fill"
            case .other: return "mappin.and.ellipse"
            }
        }

        func displayName(_ lang: LanguageStore) -> String {
            switch self {
            case .home: return lang.tr("المنزل", "Home")
            case .work: return lang.tr("المكتب", "Office")
            case .other: return lang.tr("آخر", "Other")
            }
        }
    }

    let id: UUID
    var label: Label
    var title: String
    var subtitle: String
    var latitude: Double
    var longitude: Double

    init(
        id: UUID = UUID(),
        label: Label,
        title: String,
        subtitle: String,
        latitude: Double,
        longitude: Double
    ) {
        self.id = id
        self.label = label
        self.title = title
        self.subtitle = subtitle
        self.latitude = latitude
        self.longitude = longitude
    }
}

@Observable
final class AddressStore {
    var entries: [SavedAddressEntry] = AddressStore.seed()

    func add(_ entry: SavedAddressEntry) {
        entries.insert(entry, at: 0)
    }

    func remove(_ entry: SavedAddressEntry) {
        entries.removeAll { $0.id == entry.id }
    }

    func remove(at offsets: IndexSet) {
        entries.remove(atOffsets: offsets)
    }

    private static func seed() -> [SavedAddressEntry] {
        [
            SavedAddressEntry(
                label: .home,
                title: "Myvilla Langkawi Hotel",
                subtitle: "Jalan Bohor Tempoyak, Kedawang, Langkawi",
                latitude: 6.3175,
                longitude: 99.7350
            ),
            SavedAddressEntry(
                label: .work,
                title: "Cenang Plaza",
                subtitle: "Jalan Pantai Cenang, Kedawang, Langkawi",
                latitude: 6.3041,
                longitude: 99.7268
            )
        ]
    }
}

struct UserProfile {
    let name: String
    let email: String
    let phone: String

    var initial: String { String(name.prefix(1)) }

    static var sample: UserProfile {
        UserProfile(
            name: tr("محمد علي", "Mohamed Ali"),
            email: "mohamed.ali@example.com",
            phone: "+213 555 123 456"
        )
    }
}

// MARK: - Account content

private struct AccountContent: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AuthStore.self) private var auth

    private var user: UserProfile {
        if let u = auth.currentUser {
            return UserProfile(name: u.name, email: UserProfile.sample.email, phone: u.phone)
        }
        return UserProfile.sample
    }

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                profileHeader
                menuCard
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("حسابي", "My account"))
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: AccountRoute.self) { route in
            switch route {
            case .orders:       OrderHistoryView()
            case .offers:       OffersScreen()
            case .vouchers:     VouchersScreen()
            case .help:         HelpScreen()
            case .about:        AboutAppScreen()
            case .addresses:    AddressesScreen()
            case .addAddress:   AddAddressScreen()
            case .settings:     SettingsScreen()
            case .updateEmail:  UpdateEmailScreen()
            case .updatePassword: UpdatePasswordScreen()
            case .updatePhone:  UpdatePhoneScreen()
            case .liveChat:     LiveChatScreen()
            case .emailSupport: EmailSupportScreen()
            }
        }
    }

    // MARK: Profile header

    private var profileHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(colors: [accentGreen, darkGreen],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                    )
                    .frame(width: 72, height: 72)
                Text(user.initial)
                    .font(.thmanyah(size: 28, weight: .heavy))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(user.name)
                    .font(.thmanyah(size: 18, weight: .heavy))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                Text(user.email)
                    .font(.thmanyah(size: 13))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(user.phone)
                    .font(.thmanyah(size: 13))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            NavigationLink(value: AccountRoute.settings) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(surfaceTint, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    // MARK: Menu card

    private var menuCard: some View {
        VStack(spacing: 0) {
            menuLink(.orders,
                     icon: "bag.fill",
                     iconColor: darkGreen,
                     title: lang.tr("طلباتي", "My orders"),
                     subtitle: lang.tr("تابع طلباتك السابقة", "Track your past orders"))
            divider
            menuLink(.offers,
                     icon: "tag.fill",
                     iconColor: Color(red: 0.96, green: 0.45, blue: 0.0),
                     title: lang.tr("العروض", "Offers"),
                     subtitle: lang.tr("اكتشف خصومات حصرية", "Discover exclusive deals"))
            divider
            menuLink(.vouchers,
                     icon: "ticket.fill",
                     iconColor: Color(red: 0.85, green: 0.32, blue: 0.13),
                     title: lang.tr("القسائم", "Vouchers"),
                     subtitle: lang.tr("قسائم الخصم الخاصة بك", "Your discount vouchers"))
            divider
            menuLink(.addresses,
                     icon: "location.fill",
                     iconColor: Color(red: 0.16, green: 0.55, blue: 0.95),
                     title: lang.tr("العناوين", "Addresses"),
                     subtitle: lang.tr("إدارة عناوين التوصيل", "Manage delivery addresses"))
            divider
            menuLink(.help,
                     icon: "questionmark.bubble.fill",
                     iconColor: Color(red: 0.16, green: 0.55, blue: 0.95),
                     title: lang.tr("الدعم", "Support"),
                     subtitle: lang.tr("تواصل مع فريق الدعم", "Contact support team"))
            divider
            menuLink(.about,
                     icon: "info.circle.fill",
                     iconColor: Color(white: 0.4),
                     title: lang.tr("عن التطبيق", "About app"),
                     subtitle: lang.tr("الإصدار والمعلومات القانونية", "Version & legal"))
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    private var divider: some View {
        Divider()
            .overlay(Color.black.opacity(0.05))
            .padding(.leading, 70)
    }

    private func menuLink(_ route: AccountRoute, icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        NavigationLink(value: route) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 40, height: 40)
                    .background(iconColor.opacity(0.15), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)

                Image(systemName: lang.disclosureChevron)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared placeholder screen

private struct ComingSoonScreen: View {
    @Environment(LanguageStore.self) private var lang

    let title: String
    let systemImage: String
    let message: String

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: systemImage)
                .font(.system(size: 52))
                .foregroundStyle(darkGreen)
                .frame(width: 96, height: 96)
                .background(surfaceTint, in: Circle())

            Text(title)
                .font(.thmanyah(size: 22, weight: .heavy))
                .foregroundStyle(.black)

            Text(message)
                .font(.thmanyah(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Text(lang.tr("قريباً", "Coming soon"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(darkGreen)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(surfaceTint, in: Capsule())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.965))
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - About app

private struct AboutAppScreen: View {
    @Environment(LanguageStore.self) private var lang

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 22) {
                VStack(spacing: 12) {
                    Image("AppIconArtwork")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
                    Text("Grab")
                        .font(.thmanyah(size: 26, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(lang.tr("الإصدار 1.0.0 (1)", "Version 1.0.0 (1)"))
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 16)

                VStack(spacing: 0) {
                    aboutRow(lang.tr("شروط الاستخدام", "Terms of use"), icon: "doc.text.fill")
                    aboutDivider
                    aboutRow(lang.tr("سياسة الخصوصية", "Privacy policy"), icon: "lock.shield.fill")
                    aboutDivider
                    aboutRow(lang.tr("تقييم التطبيق على App Store", "Rate the app on the App Store"), icon: "star.fill")
                    aboutDivider
                    aboutRow(lang.tr("مشاركة التطبيق", "Share app"), icon: "square.and.arrow.up.fill")
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 18))
                .shadow(color: .black.opacity(0.04), radius: 6, y: 2)

                Text("Made with ❤️ in Algeria")
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("عن التطبيق", "About app"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var aboutDivider: some View {
        Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 60)
    }

    private func aboutRow(_ title: String, icon: String) -> some View {
        Button { } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(surfaceTint, in: Circle())
                Text(title)
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                Spacer()
                Image(systemName: lang.disclosureChevron)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Settings

private struct SettingsScreen: View {
    @Environment(LanguageStore.self) private var lang

    @State private var orderNotifications = true
    @State private var promoNotifications = false

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                sectionTitle(lang.tr("الحساب", "Account"))
                accountCard

                sectionTitle(lang.tr("الإشعارات", "Notifications"))
                notificationsCard

                sectionTitle(lang.tr("التطبيق", "App"))
                appCard

                signOutButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .background(.white)
        .navigationTitle(lang.tr("الإعدادات", "Settings"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionTitle(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.top, 4)
    }

    private var accountCard: some View {
        VStack(spacing: 0) {
            settingsLink(value: AccountRoute.updateEmail,
                         icon: "envelope.fill",
                         title: lang.tr("تحديث البريد الإلكتروني", "Update email"),
                         subtitle: UserProfile.sample.email)
            rowDivider
            settingsLink(value: AccountRoute.updatePhone,
                         icon: "phone.fill",
                         title: lang.tr("تحديث رقم الهاتف", "Update phone number"),
                         subtitle: UserProfile.sample.phone)
            rowDivider
            settingsLink(value: AccountRoute.updatePassword,
                         icon: "lock.fill",
                         title: lang.tr("تحديث كلمة المرور", "Update password"),
                         subtitle: lang.tr("آخر تحديث: قبل 3 أشهر", "Last updated: 3 months ago"))
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private var notificationsCard: some View {
        VStack(spacing: 0) {
            ToggleRow(title: lang.tr("إشعارات الطلبات", "Order notifications"),
                      subtitle: lang.tr("تنبيهات حالة طلبك مباشرةً", "Live order status alerts"),
                      icon: "bell.badge.fill",
                      tint: accentGreen, darkTint: darkGreen,
                      isOn: $orderNotifications)
            rowDivider
            ToggleRow(title: lang.tr("العروض الترويجية", "Promotional offers"),
                      subtitle: lang.tr("عروض حصرية وتنبيهات تخفيضات", "Exclusive offers & sale alerts"),
                      icon: "megaphone.fill",
                      tint: accentGreen, darkTint: darkGreen,
                      isOn: $promoNotifications)
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private var appCard: some View {
        VStack(spacing: 0) {
            languageRow
            rowDivider
            infoRow(icon: "moon.fill", title: lang.tr("المظهر", "Appearance"), value: lang.tr("تلقائي", "Auto"))
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    /// iOS 26 native menu (`Menu` w/ Picker) anchored on the row.
    /// Tapping the row opens a context-menu sheet with both language options;
    /// selection updates the shared `LanguageStore` and the entire app re-renders.
    private var languageRow: some View {
        Menu {
            Picker(lang.tr("اللغة", "Language"), selection: Bindable(lang).current) {
                ForEach(AppLang.allCases, id: \.self) { option in
                    Label {
                        Text(option.displayName)
                    } icon: {
                        Text(option.flag)
                    }
                    .tag(option)
                }
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "globe")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(surfaceTint, in: Circle())
                Text(lang.tr("اللغة", "Language"))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                Spacer()
                HStack(spacing: 6) {
                    Text(lang.current.flag)
                        .font(.system(size: 14))
                    Text(lang.current.displayName)
                        .font(.thmanyah(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .menuStyle(.button)
        .menuOrder(.fixed)
    }

    @Environment(AuthStore.self) private var auth

    private var signOutButton: some View {
        Button { auth.signOut() } label: {
            HStack(spacing: 10) {
                Image(systemName: "rectangle.portrait.and.arrow.right")
                    .font(.system(size: 15, weight: .semibold))
                Text(lang.tr("تسجيل الخروج", "Sign out"))
                    .font(.thmanyah(size: 16, weight: .heavy))
            }
            .foregroundStyle(Color(red: 0.86, green: 0.16, blue: 0.16))
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
        .padding(.top, 12)
    }

    private var rowDivider: some View {
        Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
    }

    private func settingsLink(value: AccountRoute, icon: String, title: String, subtitle: String) -> some View {
        NavigationLink(value: value) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(surfaceTint, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: lang.disclosureChevron)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func infoRow(icon: String, title: String, value: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 36, height: 36)
                .background(surfaceTint, in: Circle())
            Text(title)
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
            Spacer()
            Text(value)
                .font(.thmanyah(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            Image(systemName: lang.disclosureChevron)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

private struct ToggleRow: View {
    let title: String
    let subtitle: String
    let icon: String
    let tint: Color
    let darkTint: Color
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(darkTint)
                .frame(width: 36, height: 36)
                .background(tint.opacity(0.18), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                Text(subtitle)
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(tint)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Update Email

private struct UpdateEmailScreen: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(\.dismiss) private var dismiss
    @State private var newEmail = ""
    @State private var verificationCode = ""
    @State private var codeSent = false
    @State private var savedBanner = false
    @FocusState private var emailFocused: Bool
    @FocusState private var codeFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text(lang.tr("سنرسل رمز التحقق إلى بريدك الجديد لتأكيد التغيير.", "We'll send a verification code to your new email to confirm the change."))
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)

                infoCard(lang.tr("البريد الحالي", "Current email"), value: UserProfile.sample.email,
                         icon: "envelope.badge.fill")

                fieldGroup(title: lang.tr("البريد الإلكتروني الجديد", "New email")) {
                    HStack(spacing: 10) {
                        Image(systemName: "envelope.fill")
                            .foregroundStyle(.secondary)
                        TextField("name@example.com", text: $newEmail)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .focused($emailFocused)
                            .font(.thmanyah(size: 15))
                            .foregroundStyle(.black)
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(emailFocused ? accentGreen : Color.black.opacity(0.06), lineWidth: 1.2)
                    }
                }

                if codeSent {
                    fieldGroup(title: lang.tr("رمز التحقق المرسل", "Verification code sent")) {
                        HStack(spacing: 10) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(.secondary)
                            TextField("0000", text: $verificationCode)
                                .keyboardType(.numberPad)
                                .focused($codeFocused)
                                .font(.thmanyah(size: 17, weight: .heavy))
                                .foregroundStyle(.black)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(codeFocused ? accentGreen : Color.black.opacity(0.06), lineWidth: 1.2)
                        }

                        Label("تم إرسال الرمز إلى \(newEmail)", systemImage: "checkmark.seal.fill")
                            .font(.thmanyah(size: 12, weight: .semibold))
                            .foregroundStyle(darkGreen)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Color(white: 0.965))
        .safeAreaInset(edge: .bottom) { primaryButton }
        .navigationTitle(lang.tr("تحديث البريد", "Update email"))
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .top) {
            if savedBanner {
                successToast(lang.tr("تم تحديث البريد بنجاح", "Email updated successfully"))
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private var primaryButton: some View {
        Button {
            if codeSent, verificationCode.count >= 4 {
                withAnimation { savedBanner = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    dismiss()
                }
            } else if isValidEmail {
                withAnimation {
                    codeSent = true
                }
                codeFocused = true
            }
        } label: {
            Text(codeSent ? lang.tr("تأكيد التغيير", "Confirm change") : lang.tr("إرسال رمز التحقق", "Send Verification Code"))
                .font(.thmanyah(size: 17, weight: .heavy))
                .foregroundStyle(canProceed ? darkGreen : Color(white: 0.55))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(canProceed ? accentGreen : Color(white: 0.92),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!canProceed)
        .padding(16)
        .background(.white)
        .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
    }

    private var isValidEmail: Bool {
        let trimmed = newEmail.trimmingCharacters(in: .whitespaces)
        return trimmed.contains("@") && trimmed.contains(".") && trimmed.count > 5
            && trimmed != UserProfile.sample.email
    }

    private var canProceed: Bool {
        codeSent ? verificationCode.count >= 4 : isValidEmail
    }

    private func fieldGroup<C: View>(title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)
            content()
        }
    }

    private func infoCard(_ title: String, value: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 36, height: 36)
                .background(surfaceTint, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                Text(value)
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
            }
            Spacer()
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private func successToast(_ message: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(darkGreen)
            Text(message)
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.black)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(accentGreen.opacity(0.3)), in: .capsule)
    }
}

// MARK: - Update Password

private struct UpdatePasswordScreen: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(\.dismiss) private var dismiss
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var showNew = false
    @State private var showConfirm = false
    @State private var saved = false

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text(lang.tr("اختر كلمة مرور قوية لا تستخدمها في حسابات أخرى.", "Pick a strong password you don't use on other accounts."))
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)

                passwordField(lang.tr("كلمة المرور الحالية", "Current password"),
                              binding: $currentPassword,
                              visible: .constant(false),
                              icon: "lock.fill",
                              showToggle: false)

                passwordField(lang.tr("كلمة المرور الجديدة", "New password"),
                              binding: $newPassword,
                              visible: $showNew,
                              icon: "lock.rotation",
                              showToggle: true)

                if !newPassword.isEmpty {
                    strengthMeter
                        .transition(.opacity)
                    requirementList
                        .transition(.opacity)
                }

                passwordField(lang.tr("تأكيد كلمة المرور الجديدة", "Confirm new password"),
                              binding: $confirmPassword,
                              visible: $showConfirm,
                              icon: "checkmark.shield.fill",
                              showToggle: true)

                if !confirmPassword.isEmpty, confirmPassword != newPassword {
                    Label(lang.tr("كلمتا المرور غير متطابقتين", "Passwords don't match"), systemImage: "exclamationmark.triangle.fill")
                        .font(.thmanyah(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.86, green: 0.36, blue: 0.0))
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
            .animation(.easeInOut(duration: 0.2), value: newPassword)
            .animation(.easeInOut(duration: 0.2), value: confirmPassword)
        }
        .background(Color(white: 0.965))
        .safeAreaInset(edge: .bottom) { saveButton }
        .navigationTitle(lang.tr("تحديث كلمة المرور", "Update password"))
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .top) {
            if saved {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(darkGreen)
                    Text(lang.tr("تم تحديث كلمة المرور بنجاح", "Password updated successfully"))
                        .font(.thmanyah(size: 13, weight: .heavy))
                        .foregroundStyle(.black)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(.regular.tint(accentGreen.opacity(0.3)), in: .capsule)
                .padding(.top, 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private func passwordField(_ title: String,
                               binding: Binding<String>,
                               visible: Binding<Bool>,
                               icon: String,
                               showToggle: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(.secondary)

                Group {
                    if visible.wrappedValue {
                        TextField("", text: binding)
                    } else {
                        SecureField("", text: binding)
                    }
                }
                .font(.thmanyah(size: 15, weight: .semibold))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(.black)

                if showToggle {
                    Button { visible.wrappedValue.toggle() } label: {
                        Image(systemName: visible.wrappedValue ? "eye.slash.fill" : "eye.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(.white, in: RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            }
        }
    }

    private var strengthMeter: some View {
        let level = strengthLevel
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { i in
                    Capsule()
                        .fill(i < level ? strengthColor(level) : Color(white: 0.9))
                        .frame(height: 4)
                }
            }
            Text(strengthLabel(level))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(strengthColor(level))
        }
    }

    private var requirementList: some View {
        VStack(alignment: .leading, spacing: 6) {
            req(lang.tr("٨ أحرف على الأقل", "At least 8 characters"), ok: newPassword.count >= 8)
            req(lang.tr("حرف كبير وحرف صغير", "Upper & lower case"),
                ok: newPassword.range(of: "[A-Z]", options: .regularExpression) != nil
                    && newPassword.range(of: "[a-z]", options: .regularExpression) != nil)
            req(lang.tr("رقم واحد على الأقل", "At least one digit"),
                ok: newPassword.range(of: "[0-9]", options: .regularExpression) != nil)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(surfaceTint.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
    }

    private func req(_ text: String, ok: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 12))
                .foregroundStyle(ok ? darkGreen : .secondary)
            Text(text)
                .font(.thmanyah(size: 12))
                .foregroundStyle(ok ? .black : .secondary)
        }
    }

    private var strengthLevel: Int {
        var score = 0
        if newPassword.count >= 8 { score += 1 }
        if newPassword.range(of: "[A-Z]", options: .regularExpression) != nil
            && newPassword.range(of: "[a-z]", options: .regularExpression) != nil {
            score += 1
        }
        if newPassword.range(of: "[0-9]", options: .regularExpression) != nil { score += 1 }
        if newPassword.range(of: "[^A-Za-z0-9]", options: .regularExpression) != nil { score += 1 }
        return score
    }

    private func strengthColor(_ level: Int) -> Color {
        switch level {
        case 0, 1: return Color(red: 0.86, green: 0.24, blue: 0.22)
        case 2: return Color(red: 0.95, green: 0.62, blue: 0.10)
        case 3: return Color(red: 0.13, green: 0.58, blue: 0.32)
        default: return darkGreen
        }
    }

    private func strengthLabel(_ level: Int) -> String {
        switch level {
        case 0, 1: return lang.tr("ضعيفة", "Weak")
        case 2: return lang.tr("متوسطة", "Medium")
        case 3: return lang.tr("قوية", "Strong")
        default: return lang.tr("ممتازة", "Excellent")
        }
    }

    private var canSave: Bool {
        !currentPassword.isEmpty
            && strengthLevel >= 2
            && newPassword == confirmPassword
            && newPassword.count >= 8
    }

    private var saveButton: some View {
        Button {
            withAnimation { saved = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                dismiss()
            }
        } label: {
            Text(lang.tr("حفظ التغيير", "Save change"))
                .font(.thmanyah(size: 17, weight: .heavy))
                .foregroundStyle(canSave ? darkGreen : Color(white: 0.55))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(canSave ? accentGreen : Color(white: 0.92),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
        .padding(16)
        .background(.white)
        .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
    }
}

// MARK: - Offers

private struct OffersScreen: View {
    @Environment(LanguageStore.self) private var lang

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private struct Offer: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let badge: String
        let icon: String
        let gradient: [Color]
        let expiry: String
    }

    private var offers: [Offer] { [
        Offer(title: lang.tr("خصم 50% على البيتزا", "50% off pizza"),
              subtitle: lang.tr("صالح على جميع أصناف Pizza Hut المختارة", "Valid on all selected Pizza Hut items"),
              badge: "50%",
              icon: "flame.fill",
              gradient: [Color(red: 0.95, green: 0.27, blue: 0.27), Color(red: 0.86, green: 0.14, blue: 0.14)],
              expiry: lang.tr("ينتهي خلال 3 أيام", "Ends in 3 days")),
        Offer(title: lang.tr("توصيل مجاني", "Free delivery"),
              subtitle: lang.tr("على أول طلبك من اليوم بدون حد أدنى", "On your first order today, no minimum"),
              badge: lang.tr("مجاني", "Free"),
              icon: "scooter",
              gradient: [Color(red: 0.345, green: 0.898, blue: 0.0), Color(red: 0.13, green: 0.58, blue: 0.32)],
              expiry: lang.tr("ينتهي اليوم", "Ends today")),
        Offer(title: lang.tr("خصم 200 دج", "200 DA off"),
              subtitle: lang.tr("للطلبات أكثر من 1,500 دج من المطاعم المختارة", "On orders above 1,500 DA from selected restaurants"),
              badge: "−200",
              icon: "tag.fill",
              gradient: [Color(red: 0.96, green: 0.62, blue: 0.18), Color(red: 0.85, green: 0.45, blue: 0.10)],
              expiry: lang.tr("ينتهي خلال 5 أيام", "Ends in 5 days")),
        Offer(title: lang.tr("اشترِ 1 واحصل على 1", "Buy 1 Get 1"),
              subtitle: lang.tr("على البرغر المختار من Five Guys", "On selected Five Guys burgers"),
              badge: "BOGO",
              icon: "gift.fill",
              gradient: [Color(red: 0.43, green: 0.20, blue: 0.86), Color(red: 0.32, green: 0.12, blue: 0.74)],
              expiry: lang.tr("نهاية الأسبوع", "Weekend")),
        Offer(title: lang.tr("كاش باك 5%", "5% cashback"),
              subtitle: lang.tr("عند الدفع بالبطاقة الائتمانية على جميع الطلبات", "When paying by credit card on all orders"),
              badge: "5%",
              icon: "creditcard.fill",
              gradient: [Color(red: 0.16, green: 0.55, blue: 0.95), Color(red: 0.10, green: 0.36, blue: 0.82)],
              expiry: lang.tr("عرض مستمر", "Ongoing offer"))
    ] }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                bannerHeader

                ForEach(offers) { offer in
                    offerCard(offer)
                }
            }
            .padding(16)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("العروض", "Offers"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var bannerHeader: some View {
        HStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 22))
                .foregroundStyle(darkGreen)
                .frame(width: 48, height: 48)
                .background(surfaceTint, in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(lang.tr("عروض حصرية لك", "Exclusive offers for you"))
                    .font(.thmanyah(size: 16, weight: .heavy))
                    .foregroundStyle(.black)
                Text(lang.tr("اكتشف أحدث العروض من مطاعمك المفضلة", "Discover the latest offers from your favorite restaurants"))
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer()
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private func offerCard(_ offer: Offer) -> some View {
        Button { } label: {
            HStack(spacing: 14) {
                ZStack {
                    LinearGradient(colors: offer.gradient, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: offer.icon)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 76, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .overlay(alignment: .topTrailing) {
                    Text(offer.badge)
                        .font(.thmanyah(size: 10, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.black.opacity(0.5), in: Capsule())
                        .padding(5)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(offer.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    Text(offer.subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    HStack(spacing: 4) {
                        Image(systemName: "clock.fill").font(.system(size: 9))
                        Text(offer.expiry).font(.thmanyah(size: 11, weight: .heavy))
                    }
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(surfaceTint, in: Capsule())
                    .padding(.top, 2)
                }

                Spacer(minLength: 0)

                Image(systemName: lang.disclosureChevron)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(12)
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Vouchers

private struct VouchersScreen: View {
    @Environment(LanguageStore.self) private var lang

    @State private var copiedCode: String?

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private struct Voucher: Identifiable {
        let id = UUID()
        let code: String
        let title: String
        let value: String
        let expiry: String
        let active: Bool
    }

    private var vouchers: [Voucher] { [
        Voucher(code: "WELCOME50", title: lang.tr("ترحيب بالعملاء الجدد", "Welcome new customers"), value: lang.tr("خصم 50 دج", "50 DA off"), expiry: lang.tr("صالح حتى 15 يونيو", "Valid until June 15"), active: true),
        Voucher(code: "FREESHIP", title: lang.tr("توصيل مجاني", "Free delivery"), value: lang.tr("0 دج توصيل", "Free delivery"), expiry: lang.tr("صالح حتى 30 مايو", "Valid until May 30"), active: true),
        Voucher(code: "GRAB100", title: lang.tr("خصم على الطلب", "Order discount"), value: lang.tr("−100 دج", "−100 DA"), expiry: lang.tr("صالح حتى 10 يوليو", "Valid until July 10"), active: true),
        Voucher(code: "RAMADAN20", title: lang.tr("عرض رمضان", "Ramadan offer"), value: lang.tr("خصم 20%", "20% off"), expiry: lang.tr("انتهى الصلاحية", "Expired"), active: false)
    ] }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text("لديك \(vouchers.filter { $0.active }.count) قسائم نشطة")
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.secondary)

                let activeList = vouchers.filter { $0.active }
                if !activeList.isEmpty {
                    sectionTitle(lang.tr("القسائم المتاحة", "Available vouchers"))
                    ForEach(activeList) { voucherCard($0) }
                }

                let expiredList = vouchers.filter { !$0.active }
                if !expiredList.isEmpty {
                    sectionTitle(lang.tr("منتهية الصلاحية", "Expired"))
                        .padding(.top, 6)
                    ForEach(expiredList) { voucherCard($0) }
                }
            }
            .padding(16)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("القسائم", "Vouchers"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.thmanyah(size: 13, weight: .heavy))
            .foregroundStyle(.secondary)
    }

    private func voucherCard(_ v: Voucher) -> some View {
        let activeColor = v.active ? darkGreen : Color(white: 0.55)
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text(v.title)
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                Text(v.value)
                    .font(.thmanyah(size: 20, weight: .heavy))
                    .foregroundStyle(activeColor)
                HStack(spacing: 4) {
                    Image(systemName: "clock.fill").font(.system(size: 9))
                    Text(v.expiry).font(.thmanyah(size: 11, weight: .semibold))
                }
                .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)

            DashedVerticalLine()
                .stroke(activeColor.opacity(0.4), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
                .frame(width: 1)
                .padding(.vertical, 14)

            VStack(spacing: 10) {
                Text(v.code)
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Button {
                    guard v.active else { return }
                    UIPasteboard.general.string = v.code
                    withAnimation { copiedCode = v.code }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                        if copiedCode == v.code {
                            withAnimation { copiedCode = nil }
                        }
                    }
                } label: {
                    Text(copiedCode == v.code ? lang.tr("تم النسخ", "Copied") : (v.active ? lang.tr("نسخ الكود", "Copy code") : lang.tr("منتهي", "Expired")))
                        .font(.thmanyah(size: 11, weight: .heavy))
                        .foregroundStyle(v.active ? darkGreen : .secondary)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(v.active ? surfaceTint : Color(white: 0.9), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!v.active)
            }
            .padding(14)
            .frame(width: 130)
        }
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
        .opacity(v.active ? 1 : 0.6)
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

private struct DashedVerticalLine: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return p
    }
}

// MARK: - Help

private struct HelpScreen: View {
    @Environment(LanguageStore.self) private var lang

    @State private var expandedFAQ: String?

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private struct FAQ: Identifiable {
        let id: String
        let q: String
        let a: String
    }

    private var faqs: [FAQ] { [
        FAQ(id: "order",
            q: lang.tr("كيف أطلب طعاماً؟", "How do I order food?"),
            a: lang.tr("تصفّح المطاعم من الصفحة الرئيسية، اختر طبقك المفضل، أضِفه إلى السلة، ثم اضغط على «المتابعة إلى الدفع» لإتمام الطلب.", "Browse restaurants from the home screen, pick your favorite dish, add it to your cart, then tap \"Continue to checkout\" to place your order.")),
        FAQ(id: "cancel",
            q: lang.tr("كيف ألغي طلباً؟", "How do I cancel an order?"),
            a: lang.tr("يمكنك إلغاء الطلب مباشرة بعد التأكيد من شاشة التتبع. بعد بدء المطعم في تحضير الطلب، يُرجى التواصل مع الدعم لإلغائه.", "You can cancel right after confirmation from the tracking screen. Once the restaurant starts preparing, please contact support to cancel.")),
        FAQ(id: "payment",
            q: lang.tr("ما طرق الدفع المتاحة؟", "What payment methods are available?"),
            a: lang.tr("نقبل الدفع نقداً عند الاستلام، البطاقات الائتمانية، وبطاقات الخصم. يمكنك إضافة بطاقات جديدة من شاشة الدفع.", "We accept cash on delivery, credit cards, and debit cards. You can add new cards from the checkout screen.")),
        FAQ(id: "eta",
            q: lang.tr("متى يصل الطلب؟", "When will my order arrive?"),
            a: lang.tr("يعتمد الوصول على المسافة ووقت التحضير. عادةً تصل الطلبات خلال 25–40 دقيقة.", "Arrival depends on distance and prep time. Orders typically arrive within 25–40 minutes.")),
        FAQ(id: "driver",
            q: lang.tr("كيف أتواصل مع السائق؟", "How do I contact the driver?"),
            a: lang.tr("من شاشة تتبع الطلب، اضغط على زر الاتصال بجانب اسم السائق للتحدث معه مباشرةً.", "From the order tracking screen, tap the call button next to the driver's name to call them directly.")),
        FAQ(id: "address",
            q: lang.tr("هل يمكنني تعديل عنوان التوصيل؟", "Can I change the delivery address?"),
            a: lang.tr("نعم، من شاشة الدفع اضغط على «تغيير» بجانب عنوان التوصيل لاختيار عنوان آخر أو تحديد موقع جديد على الخريطة.", "Yes, from the checkout screen tap \"Change\" next to the delivery address to pick another address or a new spot on the map."))
    ] }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 16) {
                quickActionsCard
                faqSection
                emergencyCard
            }
            .padding(16)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("الدعم", "Support"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(lang.tr("كيف يمكننا مساعدتك؟", "How can we help you?"))
                .font(.thmanyah(size: 16, weight: .heavy))
                .foregroundStyle(.black)
            HStack(spacing: 10) {
                quickAction(
                    route: nil,
                    icon: "phone.fill",
                    label: lang.tr("اتصال", "Call"),
                    color: darkGreen
                )
                quickAction(
                    route: .liveChat,
                    icon: "message.fill",
                    label: lang.tr("دردشة مباشرة", "Live chat"),
                    color: Color(red: 0.16, green: 0.55, blue: 0.95)
                )
                quickAction(
                    route: .emailSupport,
                    icon: "envelope.fill",
                    label: lang.tr("بريد", "Email"),
                    color: Color(red: 0.96, green: 0.45, blue: 0.0)
                )
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    @ViewBuilder
    private func quickAction(route: AccountRoute?, icon: String, label: String, color: Color) -> some View {
        if let route {
            NavigationLink(value: route) { quickActionLabel(icon: icon, label: label, color: color) }
                .buttonStyle(.plain)
        } else {
            Button { } label: { quickActionLabel(icon: icon, label: label, color: color) }
                .buttonStyle(.plain)
        }
    }

    private func quickActionLabel(icon: String, label: String, color: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 46, height: 46)
                .background(color.opacity(0.15), in: Circle())
            Text(label)
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private var faqSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.tr("الأسئلة الشائعة", "FAQ"))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)

            VStack(spacing: 0) {
                ForEach(Array(faqs.enumerated()), id: \.element.id) { i, faq in
                    faqRow(faq)
                    if i < faqs.count - 1 {
                        Divider()
                            .overlay(Color.black.opacity(0.05))
                            .padding(.leading, 16)
                    }
                }
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 18))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
    }

    private func faqRow(_ faq: FAQ) -> some View {
        let expanded = expandedFAQ == faq.id
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.22)) {
                    expandedFAQ = expanded ? nil : faq.id
                }
            } label: {
                HStack {
                    Text(faq.q)
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.black)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(darkGreen)
                }
                .padding(14)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            if expanded {
                Text(faq.a)
                    .font(.thmanyah(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 14)
            }
        }
    }

    private var emergencyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.shield.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(Color(red: 0.86, green: 0.36, blue: 0.0))
                Text(lang.tr("هل لديك حالة طارئة؟", "Have an emergency?"))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
            }
            Text(lang.tr("للإبلاغ عن مشكلة عاجلة في الطلب أو سلامة السائق، تواصل مع خط الطوارئ على مدار الساعة.", "For urgent issues with your order or driver safety, call our 24/7 emergency line."))
                .font(.thmanyah(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.leading)
            Button { } label: {
                HStack(spacing: 8) {
                    Image(systemName: "phone.connection.fill")
                    Text(lang.tr("خط الطوارئ 24/7", "24/7 emergency line"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Color(red: 0.86, green: 0.16, blue: 0.16), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

// MARK: - Update Phone

private struct UpdatePhoneScreen: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(\.dismiss) private var dismiss
    @State private var selectedCountry: CountryCode = .defaultCountry
    @State private var phoneNumber = ""
    @State private var verificationCode = ""
    @State private var codeSent = false
    @State private var saved = false
    @State private var showCountryPicker = false
    @FocusState private var phoneFocused: Bool
    @FocusState private var codeFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                Text(lang.tr("سنرسل رمز تحقق عبر رسالة SMS إلى رقمك الجديد لتأكيد التغيير.", "We'll send a verification SMS to your new number to confirm the change."))
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)

                infoCard(lang.tr("الرقم الحالي", "Current number"),
                         value: UserProfile.sample.phone,
                         icon: "phone.badge.checkmark.fill")

                fieldGroup(title: lang.tr("رقم الهاتف الجديد", "New phone number")) {
                    HStack(spacing: 0) {
                        Button {
                            showCountryPicker = true
                        } label: {
                            HStack(spacing: 6) {
                                Text(selectedCountry.flag)
                                    .font(.system(size: 18))
                                Text(selectedCountry.dialCode)
                                    .font(.thmanyah(size: 15, weight: .heavy))
                                    .foregroundStyle(.black)
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 50)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)

                        Rectangle()
                            .fill(Color.black.opacity(0.08))
                            .frame(width: 1, height: 30)

                        TextField("5xx xxx xxx", text: $phoneNumber)
                            .keyboardType(.phonePad)
                            .focused($phoneFocused)
                            .font(.thmanyah(size: 15, weight: .semibold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .frame(height: 50)
                    }
                    .background(.white, in: RoundedRectangle(cornerRadius: 14))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(phoneFocused ? accentGreen : Color.black.opacity(0.06), lineWidth: 1.2)
                    }
                }

                if codeSent {
                    fieldGroup(title: lang.tr("رمز التحقق", "Verification code")) {
                        HStack(spacing: 10) {
                            Image(systemName: "key.fill")
                                .foregroundStyle(.secondary)
                            TextField("0000", text: $verificationCode)
                                .keyboardType(.numberPad)
                                .focused($codeFocused)
                                .font(.thmanyah(size: 17, weight: .heavy))
                                .foregroundStyle(.black)
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 50)
                        .background(.white, in: RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(codeFocused ? accentGreen : Color.black.opacity(0.06), lineWidth: 1.2)
                        }

                        Label("تم إرسال الرمز إلى \(selectedCountry.dialCode) \(phoneNumber)",
                              systemImage: "checkmark.seal.fill")
                            .font(.thmanyah(size: 12, weight: .semibold))
                            .foregroundStyle(darkGreen)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 16)
        }
        .background(Color(white: 0.965))
        .safeAreaInset(edge: .bottom) { primaryButton }
        .sheet(isPresented: $showCountryPicker) {
            CountryCodePicker(selected: $selectedCountry)
        }
        .overlay(alignment: .top) {
            if saved {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(darkGreen)
                    Text(lang.tr("تم تحديث رقم الهاتف بنجاح", "Phone number updated successfully"))
                        .font(.thmanyah(size: 13, weight: .heavy))
                        .foregroundStyle(.black)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .glassEffect(.regular.tint(accentGreen.opacity(0.3)), in: .capsule)
                .padding(.top, 12)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .navigationTitle(lang.tr("تحديث رقم الهاتف", "Update phone number"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var primaryButton: some View {
        Button {
            if codeSent, verificationCode.count >= 4 {
                withAnimation { saved = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    dismiss()
                }
            } else if phoneNumber.count >= 6 {
                withAnimation { codeSent = true }
                codeFocused = true
            }
        } label: {
            Text(codeSent ? lang.tr("تأكيد الرقم", "Confirm number") : lang.tr("إرسال رمز التحقق", "Send Verification Code"))
                .font(.thmanyah(size: 17, weight: .heavy))
                .foregroundStyle(canProceed ? darkGreen : Color(white: 0.55))
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(canProceed ? accentGreen : Color(white: 0.92),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!canProceed)
        .padding(16)
        .background(.white)
        .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
    }

    private var canProceed: Bool {
        codeSent ? verificationCode.count >= 4 : phoneNumber.count >= 6
    }

    private func fieldGroup<C: View>(title: String, @ViewBuilder content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.thmanyah(size: 13, weight: .heavy)).foregroundStyle(.secondary)
            content()
        }
    }

    private func infoCard(_ title: String, value: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 36, height: 36)
                .background(surfaceTint, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.thmanyah(size: 12)).foregroundStyle(.secondary)
                Text(value).font(.thmanyah(size: 15, weight: .heavy)).foregroundStyle(.black)
            }
            Spacer()
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 16))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

// MARK: - Country code picker

private struct CountryCodePicker: View {
    @Environment(LanguageStore.self) private var lang

    @Binding var selected: CountryCode
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)

    private var filtered: [CountryCode] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return CountryCode.all }
        return CountryCode.all.filter { c in
            c.name.localizedCaseInsensitiveContains(q) || c.dialCode.contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: 0) {
                    ForEach(filtered) { country in
                        Button {
                            selected = country
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                Text(country.flag).font(.system(size: 22))
                                Text(country.name)
                                    .font(.thmanyah(size: 15, weight: .semibold))
                                    .foregroundStyle(.black)
                                Spacer()
                                Text(country.dialCode)
                                    .font(.thmanyah(size: 14, weight: .heavy))
                                    .foregroundStyle(.secondary)
                                if country.id == selected.id {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(darkGreen)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 14)
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                    }
                }
            }
            .background(.white)
            .searchable(text: $query, prompt: lang.tr("ابحث عن بلد", "Search country"))
            .navigationTitle(lang.tr("اختر البلد", "Choose country"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("إلغاء", "Cancel")) { dismiss() }
                }
            }
        }
    }
}

struct CountryCode: Identifiable, Hashable {
    let id: String
    let flag: String
    let name: String
    let dialCode: String

    static var defaultCountry: CountryCode {
        CountryCode(id: "DZ", flag: "🇩🇿", name: tr("الجزائر", "Algeria"), dialCode: "+213")
    }

    static var all: [CountryCode] { [
        CountryCode(id: "DZ", flag: "🇩🇿", name: tr("الجزائر", "Algeria"), dialCode: "+213"),
        CountryCode(id: "SA", flag: "🇸🇦", name: tr("السعودية", "Saudi Arabia"), dialCode: "+966"),
        CountryCode(id: "AE", flag: "🇦🇪", name: tr("الإمارات", "UAE"), dialCode: "+971"),
        CountryCode(id: "EG", flag: "🇪🇬", name: tr("مصر", "Egypt"), dialCode: "+20"),
        CountryCode(id: "MA", flag: "🇲🇦", name: tr("المغرب", "Morocco"), dialCode: "+212"),
        CountryCode(id: "TN", flag: "🇹🇳", name: tr("تونس", "Tunisia"), dialCode: "+216"),
        CountryCode(id: "KW", flag: "🇰🇼", name: tr("الكويت", "Kuwait"), dialCode: "+965"),
        CountryCode(id: "QA", flag: "🇶🇦", name: tr("قطر", "Qatar"), dialCode: "+974"),
        CountryCode(id: "BH", flag: "🇧🇭", name: tr("البحرين", "Bahrain"), dialCode: "+973"),
        CountryCode(id: "OM", flag: "🇴🇲", name: tr("عُمان", "Oman"), dialCode: "+968"),
        CountryCode(id: "JO", flag: "🇯🇴", name: tr("الأردن", "Jordan"), dialCode: "+962"),
        CountryCode(id: "LB", flag: "🇱🇧", name: tr("لبنان", "Lebanon"), dialCode: "+961"),
        CountryCode(id: "IQ", flag: "🇮🇶", name: tr("العراق", "Iraq"), dialCode: "+964"),
        CountryCode(id: "YE", flag: "🇾🇪", name: tr("اليمن", "Yemen"), dialCode: "+967"),
        CountryCode(id: "SY", flag: "🇸🇾", name: tr("سوريا", "Syria"), dialCode: "+963"),
        CountryCode(id: "LY", flag: "🇱🇾", name: tr("ليبيا", "Libya"), dialCode: "+218"),
        CountryCode(id: "SD", flag: "🇸🇩", name: tr("السودان", "Sudan"), dialCode: "+249"),
        CountryCode(id: "PS", flag: "🇵🇸", name: tr("فلسطين", "Palestine"), dialCode: "+970"),
        CountryCode(id: "TR", flag: "🇹🇷", name: tr("تركيا", "Türkiye"), dialCode: "+90"),
        CountryCode(id: "FR", flag: "🇫🇷", name: "France", dialCode: "+33"),
        CountryCode(id: "GB", flag: "🇬🇧", name: "United Kingdom", dialCode: "+44"),
        CountryCode(id: "US", flag: "🇺🇸", name: "United States", dialCode: "+1"),
        CountryCode(id: "CA", flag: "🇨🇦", name: "Canada", dialCode: "+1"),
        CountryCode(id: "DE", flag: "🇩🇪", name: "Germany", dialCode: "+49"),
        CountryCode(id: "IT", flag: "🇮🇹", name: "Italy", dialCode: "+39"),
        CountryCode(id: "ES", flag: "🇪🇸", name: "Spain", dialCode: "+34")
    ] }
}

// MARK: - Addresses

private struct AddressesScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AddressStore.self) private var store

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                NavigationLink(value: AccountRoute.addAddress) {
                    HStack(spacing: 12) {
                        Image(systemName: "plus")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(darkGreen)
                            .frame(width: 38, height: 38)
                            .background(accentGreen, in: Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            Text(lang.tr("إضافة عنوان جديد", "Add a new address"))
                                .font(.thmanyah(size: 16, weight: .heavy))
                                .foregroundStyle(.black)
                            Text(lang.tr("اختر من الخريطة أو الموقع الحالي", "Pick from map or current location"))
                                .font(.thmanyah(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: lang.current.isRTL ? "chevron.left" : lang.disclosureChevron)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(14)
                    .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.05), radius: 6, y: 2)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)

                if store.entries.isEmpty {
                    emptyState
                } else {
                    ForEach(store.entries) { entry in
                        addressCard(entry)
                    }
                }
            }
            .padding(16)
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("العناوين", "Addresses"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "mappin.slash")
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(.secondary)
            Text(lang.tr("لا توجد عناوين محفوظة", "No saved addresses"))
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
            Text(lang.tr("أضف عنوانك الأول لتسريع عمليات الطلب.", "Add your first address to speed up future orders."))
                .font(.thmanyah(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.vertical, 32)
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    @ViewBuilder
    private func addressCard(_ entry: SavedAddressEntry) -> some View {
        HStack(spacing: 12) {
            Image(systemName: entry.label.iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 42, height: 42)
                .background(surfaceTint, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(entry.label.displayName(lang))
                        .font(.thmanyah(size: 12, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(surfaceTint, in: Capsule())
                    Text(entry.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                }
                Text(entry.subtitle)
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)

            Button {
                withAnimation(.easeInOut(duration: 0.18)) { store.remove(entry) }
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 0.86, green: 0.16, blue: 0.16))
                    .frame(width: 36, height: 36)
                    .background(Color(red: 0.86, green: 0.16, blue: 0.16).opacity(0.10), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }
}

// MARK: - Add new address screen (full-screen map + liquid-glass bottom sheet)

private struct AddAddressScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AddressStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var locationManager = LocationProbe()
    @State private var completer = AddressSearchCompleter()
    @State private var camera: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 6.3175, longitude: 99.7350),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    )
    @State private var pinnedCoordinate = CLLocationCoordinate2D(latitude: 6.3175, longitude: 99.7350)
    @State private var placeTitle = ""
    @State private var placeSubtitle = ""
    @State private var buildingName = ""
    @State private var street = ""
    @State private var floor = ""
    @State private var label: SavedAddressEntry.Label = .home
    @State private var isLocating = false
    @State private var isSearching = false
    @State private var searchQuery = ""
    @State private var lookupTask: Task<Void, Never>?
    @State private var resolveTask: Task<Void, Never>?
    /// When set, we ignore the next `onMapCameraChange` so the address
    /// fields we just populated from a search result don't get overwritten
    /// by Apple's reverse-geocoder once the recenter animation lands.
    @State private var suppressNextCameraReverse = false
    @FocusState private var searchFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private let compactSheetHeight: CGFloat = 440

    private var canSave: Bool {
        !placeTitle.isEmpty && !buildingName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        GeometryReader { proxy in
            let topSafe = proxy.safeAreaInsets.top
            let bottomSafe = proxy.safeAreaInsets.bottom
            let sheetHeight: CGFloat = isSearching
                ? proxy.size.height - topSafe - 8
                : compactSheetHeight + bottomSafe

            mapLayer
                .overlay(alignment: .topLeading) {
                    if !isSearching {
                        floatingBackButton
                            .padding(.leading, 16)
                            .padding(.top, topSafe + 8)
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .center) {
                    if !isSearching {
                        centerPin
                            // Push the pin into the centre of the visible
                            // map slice (above the sheet).
                            .offset(y: -(sheetHeight / 2) + topSafe / 2)
                            .allowsHitTesting(false)
                            .transition(.opacity)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if !isSearching {
                        currentLocationFAB
                            .padding(.trailing, 16)
                            .padding(.bottom, sheetHeight + 12)
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                .overlay(alignment: .bottom) {
                    bottomSheet(height: sheetHeight, bottomInset: bottomSafe)
                }
                .animation(.spring(response: 0.42, dampingFraction: 0.85), value: isSearching)
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .onAppear { reverseLookup(pinnedCoordinate) }
        .onChange(of: locationManager.coordinate?.latitude) { _, _ in
            guard let coord = locationManager.coordinate else { return }
            isLocating = false
            recenter(on: coord)
        }
    }

    // MARK: Map layer

    /// Full-bleed map. We use a fixed centre pin so users align the map
    /// under it — the Uber / Bolt pattern. Camera changes drive the
    /// reverse-geocode that fills the place fields in the sheet.
    private var mapLayer: some View {
        Map(position: $camera, interactionModes: isSearching ? [] : [.pan, .zoom])
            .mapStyle(.standard(elevation: .realistic))
            .onMapCameraChange(frequency: .onEnd) { ctx in
                guard !isSearching else { return }
                pinnedCoordinate = ctx.camera.centerCoordinate
                if suppressNextCameraReverse {
                    suppressNextCameraReverse = false
                } else {
                    reverseLookup(pinnedCoordinate)
                }
            }
            .ignoresSafeArea()
            .blur(radius: isSearching ? 4 : 0)
            .opacity(isSearching ? 0.65 : 1)
    }

    private var centerPin: some View {
        VStack(spacing: 0) {
            Image(systemName: "mappin")
                .font(.system(size: 36, weight: .black))
                .foregroundStyle(darkGreen)
                .shadow(color: .black.opacity(0.3), radius: 5, y: 3)
            Ellipse()
                .fill(darkGreen.opacity(0.28))
                .frame(width: 18, height: 6)
                .blur(radius: 1)
                .offset(y: -2)
        }
    }

    private var floatingBackButton: some View {
        Button { dismiss() } label: {
            Image(systemName: lang.backChevron)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(.black)
                .frame(width: 42, height: 42)
        }
        .glassEffect(.regular.tint(.white.opacity(0.7)).interactive(), in: .circle)
        .buttonStyle(.plain)
    }

    private var currentLocationFAB: some View {
        Button(action: requestCurrentLocation) {
            Group {
                if isLocating {
                    ProgressView().tint(darkGreen).scaleEffect(0.85)
                } else {
                    Image(systemName: "location.fill")
                        .font(.system(size: 16, weight: .heavy))
                        .foregroundStyle(darkGreen)
                }
            }
            .frame(width: 48, height: 48)
        }
        .glassEffect(.regular.tint(.white.opacity(0.85)).interactive(), in: .circle)
        .buttonStyle(.plain)
    }

    // MARK: Bottom sheet

    private func bottomSheet(height: CGFloat, bottomInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            handleBar

            if isSearching {
                searchModeContent
                    .transition(.opacity)
            } else {
                formModeContent(bottomInset: bottomInset)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: 28,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 28,
                style: .continuous
            )
            .fill(.ultraThinMaterial)
            .overlay {
                UnevenRoundedRectangle(
                    topLeadingRadius: 28,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 28,
                    style: .continuous
                )
                .fill(Color.white.opacity(0.55))
            }
        }
        .overlay(alignment: .top) {
            UnevenRoundedRectangle(
                topLeadingRadius: 28,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 28,
                style: .continuous
            )
            .stroke(Color.white.opacity(0.6), lineWidth: 0.5)
        }
        .shadow(color: .black.opacity(0.14), radius: 18, y: -2)
    }

    private var handleBar: some View {
        Capsule()
            .fill(Color.black.opacity(0.18))
            .frame(width: 42, height: 5)
            .padding(.top, 10)
            .padding(.bottom, 4)
    }

    // MARK: Form mode (compact)

    private func formModeContent(bottomInset: CGFloat) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                searchTrigger
                fieldsGroup
                labelPicker
                saveButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, bottomInset + 16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var searchTrigger: some View {
        Button {
            withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) {
                isSearching = true
            }
            // Let the sheet animate up before we focus, otherwise the
            // keyboard jumps in awkwardly during the transition.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                searchFocused = true
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 38, height: 38)
                    .background(surfaceTint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    if placeTitle.isEmpty {
                        Text(lang.tr("ابحث عن موقع", "Search for a location"))
                            .font(.thmanyah(size: 15, weight: .heavy))
                            .foregroundStyle(.secondary)
                    } else {
                        Text(placeTitle)
                            .font(.thmanyah(size: 15, weight: .heavy))
                            .foregroundStyle(.black)
                            .lineLimit(1)
                        if !placeSubtitle.isEmpty {
                            Text(placeSubtitle)
                                .font(.thmanyah(size: 12))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(darkGreen)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var fieldsGroup: some View {
        VStack(spacing: 10) {
            inlineField(
                title: lang.tr("اسم المبنى", "Building name"),
                icon: "building.2.fill",
                placeholder: lang.tr("مثل: فيلا الرياض", "e.g. Riyadh Villa"),
                text: $buildingName
            )
            inlineField(
                title: lang.tr("الشارع", "Street"),
                icon: "road.lanes",
                placeholder: lang.tr("مثل: شارع الأمل", "e.g. Hope Street"),
                text: $street
            )
            inlineField(
                title: lang.tr("الطابق", "Floor"),
                icon: "stairs",
                placeholder: lang.tr("مثل: 3", "e.g. 3"),
                text: $floor,
                keyboard: .numberPad
            )
        }
    }

    private func inlineField(title: String,
                             icon: String,
                             placeholder: String,
                             text: Binding<String>,
                             keyboard: UIKeyboardType = .default) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 36, height: 36)
                .background(surfaceTint, in: Circle())

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.thmanyah(size: 11, weight: .heavy))
                    .foregroundStyle(.secondary)
                TextField(placeholder, text: text)
                    .keyboardType(keyboard)
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        }
    }

    private var labelPicker: some View {
        HStack(spacing: 8) {
            ForEach(SavedAddressEntry.Label.allCases, id: \.self) { option in
                let isSelected = label == option
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { label = option }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: option.iconName)
                            .font(.system(size: 12, weight: .semibold))
                        Text(option.displayName(lang))
                            .font(.thmanyah(size: 13, weight: .heavy))
                    }
                    .foregroundStyle(isSelected ? darkGreen : .black)
                    .padding(.horizontal, 12)
                    .frame(height: 40)
                    .frame(maxWidth: .infinity)
                    .background(
                        isSelected ? accentGreen : Color.white.opacity(0.9),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .overlay {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(isSelected ? darkGreen : Color.black.opacity(0.06), lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var saveButton: some View {
        Button(action: save) {
            Text(lang.tr("حفظ العنوان", "Save address"))
                .font(.thmanyah(size: 16, weight: .heavy))
                .foregroundStyle(canSave ? darkGreen : Color(white: 0.5))
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(canSave ? accentGreen : Color(white: 0.88),
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!canSave)
    }

    // MARK: Search mode (expanded)

    private var searchModeContent: some View {
        VStack(spacing: 12) {
            liquidSearchBar
                .padding(.horizontal, 16)
                .padding(.top, 6)

            useCurrentLocationRow
                .padding(.horizontal, 16)

            Divider()
                .overlay(Color.black.opacity(0.06))
                .padding(.horizontal, 16)

            suggestionsList
        }
    }

    private var liquidSearchBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.secondary)

                TextField(lang.tr("ابحث عن مكان أو عنوان", "Search a place or address"),
                          text: $searchQuery)
                    .font(.thmanyah(size: 16))
                    .foregroundStyle(.black)
                    .focused($searchFocused)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onChange(of: searchQuery) { _, new in
                        completer.update(query: new, near: currentRegion())
                    }

                if !searchQuery.isEmpty {
                    Button {
                        searchQuery = ""
                        completer.clear()
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .glassEffect(.regular.tint(.white.opacity(0.55)).interactive(), in: .capsule)

            Button {
                closeSearch()
            } label: {
                Text(lang.tr("إلغاء", "Cancel"))
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(darkGreen)
            }
            .buttonStyle(.plain)
        }
    }

    private var useCurrentLocationRow: some View {
        Button {
            requestCurrentLocation()
            closeSearch()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "location.fill")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(darkGreen, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.tr("استخدم موقعي الحالي", "Use my current location"))
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(lang.tr("نحدد موقعك تلقائياً", "We'll detect your location automatically"))
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                if isLocating {
                    ProgressView().tint(darkGreen)
                }
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var suggestionsList: some View {
        ScrollView(.vertical, showsIndicators: false) {
            LazyVStack(alignment: .leading, spacing: 0) {
                if searchQuery.trimmingCharacters(in: .whitespaces).isEmpty {
                    emptyStateHint(
                        icon: "magnifyingglass",
                        title: lang.tr("ابدأ الكتابة للبحث", "Start typing to search"),
                        message: lang.tr("اكتب اسم منطقة، شارع، أو معلم.",
                                         "Try a neighbourhood, street, or landmark.")
                    )
                } else if completer.results.isEmpty {
                    emptyStateHint(
                        icon: "questionmark.circle",
                        title: lang.tr("لا توجد نتائج", "No results"),
                        message: lang.tr("جرب صياغة أخرى لكلمة البحث.",
                                         "Try a different search term.")
                    )
                } else {
                    ForEach(Array(completer.results.enumerated()), id: \.offset) { _, result in
                        suggestionRow(result)
                        Divider()
                            .overlay(Color.black.opacity(0.05))
                            .padding(.leading, 66)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private func suggestionRow(_ completion: MKLocalSearchCompletion) -> some View {
        Button {
            selectCompletion(completion)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(darkGreen)
                    .frame(width: 38, height: 38)
                    .background(surfaceTint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(completion.title)
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    if !completion.subtitle.isEmpty {
                        Text(completion.subtitle)
                            .font(.thmanyah(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 0)

                Image(systemName: lang.disclosureChevron)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func emptyStateHint(icon: String, title: String, message: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(.secondary)
            Text(title)
                .font(.thmanyah(size: 14, weight: .heavy))
                .foregroundStyle(.black)
            Text(message)
                .font(.thmanyah(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 48)
    }

    // MARK: Actions

    private func closeSearch() {
        searchFocused = false
        searchQuery = ""
        completer.clear()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.85)) {
            isSearching = false
        }
    }

    private func selectCompletion(_ completion: MKLocalSearchCompletion) {
        resolveTask?.cancel()
        resolveTask = Task {
            let request = MKLocalSearch.Request(completion: completion)
            let search = MKLocalSearch(request: request)
            do {
                let response = try await search.start()
                guard !Task.isCancelled, let item = response.mapItems.first else { return }
                let coord = item.placemark.coordinate
                await MainActor.run {
                    placeTitle = item.name ?? completion.title
                    let parts: [String?] = [
                        item.placemark.thoroughfare,
                        item.placemark.subLocality,
                        item.placemark.locality
                    ]
                    let joined = parts.compactMap { $0 }.joined(separator: ", ")
                    placeSubtitle = joined.isEmpty ? completion.subtitle : joined
                    if street.trimmingCharacters(in: .whitespaces).isEmpty,
                       let road = item.placemark.thoroughfare {
                        street = road
                    }
                    pinnedCoordinate = coord
                    suppressNextCameraReverse = true
                    recenter(on: coord, autoReverse: false)
                    closeSearch()
                }
            } catch {
                // Resolution failed (offline, etc) — stay in search mode.
            }
        }
    }

    private func requestCurrentLocation() {
        isLocating = true
        locationManager.requestOnce()
    }

    private func recenter(on coordinate: CLLocationCoordinate2D, autoReverse: Bool = true) {
        withAnimation(.easeInOut(duration: 0.35)) {
            camera = .region(MKCoordinateRegion(
                center: coordinate,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            ))
        }
        pinnedCoordinate = coordinate
        if autoReverse {
            reverseLookup(coordinate)
        }
    }

    private func reverseLookup(_ coordinate: CLLocationCoordinate2D) {
        lookupTask?.cancel()
        lookupTask = Task {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(location)
                guard !Task.isCancelled, let place = placemarks.first else { return }
                await MainActor.run {
                    placeTitle = place.name ?? place.thoroughfare ?? lang.tr("موقع محدد", "Selected location")
                    let parts: [String?] = [place.thoroughfare, place.subLocality, place.locality]
                    placeSubtitle = parts.compactMap { $0 }.joined(separator: ", ")
                    if street.trimmingCharacters(in: .whitespaces).isEmpty,
                       let road = place.thoroughfare {
                        street = road
                    }
                }
            } catch {
                // Offline / restricted — leave fields as they are.
            }
        }
    }

    private func currentRegion() -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: pinnedCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
    }

    private func save() {
        let detailParts: [String] = [
            buildingName.trimmingCharacters(in: .whitespaces),
            street.trimmingCharacters(in: .whitespaces),
            floor.trimmingCharacters(in: .whitespaces).isEmpty
                ? ""
                : lang.tr("الطابق \(floor)", "Floor \(floor)")
        ].filter { !$0.isEmpty }

        let combinedSubtitle = detailParts.isEmpty ? placeSubtitle : detailParts.joined(separator: " · ")

        let entry = SavedAddressEntry(
            label: label,
            title: placeTitle.isEmpty ? lang.tr("موقع محدد", "Selected location") : placeTitle,
            subtitle: combinedSubtitle,
            latitude: pinnedCoordinate.latitude,
            longitude: pinnedCoordinate.longitude
        )
        store.add(entry)
        dismiss()
    }
}

// MARK: - Address search completer (MKLocalSearch wrapper)

@Observable
final class AddressSearchCompleter: NSObject, MKLocalSearchCompleterDelegate {
    var results: [MKLocalSearchCompletion] = []

    @ObservationIgnored
    private lazy var completer: MKLocalSearchCompleter = {
        let c = MKLocalSearchCompleter()
        c.delegate = self
        c.resultTypes = [.address, .pointOfInterest]
        return c
    }()

    func update(query: String, near region: MKCoordinateRegion?) {
        if let region { completer.region = region }
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            clear()
        } else {
            completer.queryFragment = trimmed
        }
    }

    func clear() {
        results = []
        completer.cancel()
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        results = completer.results
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        results = []
    }
}

// MARK: - Lightweight CLLocationManager wrapper

@Observable
final class LocationProbe: NSObject, CLLocationManagerDelegate {
    var coordinate: CLLocationCoordinate2D?
    var authorizationStatus: CLAuthorizationStatus = .notDetermined

    @ObservationIgnored private lazy var manager: CLLocationManager = {
        let m = CLLocationManager()
        m.desiredAccuracy = kCLLocationAccuracyHundredMeters
        m.delegate = self
        return m
    }()

    func requestOnce() {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        manager.requestLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        coordinate = loc.coordinate
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Swallow — UI will simply stop spinning and stay on the default pin.
    }
}

// MARK: - Live chat screen

/// In-app live chat — mirrors the pattern from Uber Eats / Talabat / DoorDash:
/// agent avatar + name in nav title, typing indicator, message bubbles with
/// timestamps, and tap-able quick-reply chips for the most common requests.
struct LiveChatScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss

    @State private var messages: [ChatMessage] = []
    @State private var draft: String = ""
    @State private var agentTyping = true
    @FocusState private var inputFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)
    private let agentBlue = Color(red: 0.16, green: 0.55, blue: 0.95)

    private let agentName = "Sarah"

    private var quickReplies: [QuickReply] {
        [
            QuickReply(id: "where", text: lang.tr("أين طلبي؟", "Where's my order?")),
            QuickReply(id: "wrong", text: lang.tr("عنصر مفقود أو خاطئ", "Missing or wrong item")),
            QuickReply(id: "refund", text: lang.tr("طلب استرداد", "Refund request")),
            QuickReply(id: "driver", text: lang.tr("مشكلة مع السائق", "Driver issue"))
        ]
    }

    var body: some View {
        VStack(spacing: 0) {
            statusBanner
            messageList
            quickReplyBar
            composer
        }
        .background(Color(white: 0.965))
        .navigationTitle(agentName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 1) {
                    Text(agentName)
                        .font(.thmanyah(size: 16, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(agentTyping
                        ? lang.tr("يكتب الآن…", "typing…")
                        : lang.tr("متصل الآن", "online")
                    )
                    .font(.thmanyah(size: 11))
                    .foregroundStyle(agentTyping ? darkGreen : .secondary)
                    .id(agentTyping)
                    .transition(.opacity)
                }
            }
        }
        .onAppear { startGreeting() }
    }

    // MARK: Status banner

    private var statusBanner: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(darkGreen)
                    .frame(width: 8, height: 8)
                Circle()
                    .stroke(darkGreen.opacity(0.4), lineWidth: 4)
                    .frame(width: 14, height: 14)
            }
            Text(lang.tr("فريق الدعم متاح 24/7 · زمن الرد ~2 دقيقة", "Support live 24/7 · ~2 min reply time"))
                .font(.thmanyah(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.white)
        .overlay(alignment: .bottom) {
            Divider().overlay(Color.black.opacity(0.05))
        }
    }

    // MARK: Message list

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    ForEach(messages) { message in
                        bubble(message)
                            .id(message.id)
                    }
                    if agentTyping {
                        typingBubble
                            .id("typing")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 12)
            }
            .onChange(of: messages.count) { _, _ in
                withAnimation(.easeOut(duration: 0.25)) {
                    if agentTyping {
                        proxy.scrollTo("typing", anchor: .bottom)
                    } else if let last = messages.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
            .onChange(of: agentTyping) { _, _ in
                if agentTyping {
                    withAnimation(.easeOut(duration: 0.25)) {
                        proxy.scrollTo("typing", anchor: .bottom)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func bubble(_ message: ChatMessage) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.sender == .agent {
                agentAvatar
            } else {
                Spacer(minLength: 40)
            }

            VStack(alignment: message.sender == .agent ? .leading : .trailing, spacing: 3) {
                Text(message.text)
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(message.sender == .agent ? .black : .white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        message.sender == .agent
                            ? AnyShapeStyle(Color.white)
                            : AnyShapeStyle(darkGreen),
                        in: bubbleShape(for: message.sender)
                    )
                    .overlay {
                        if message.sender == .agent {
                            bubbleShape(for: .agent)
                                .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        }
                    }
                Text(message.timestamp)
                    .font(.thmanyah(size: 10))
                    .foregroundStyle(.secondary)
            }

            if message.sender == .user {
                userAvatar
            } else {
                Spacer(minLength: 40)
            }
        }
    }

    private func bubbleShape(for sender: ChatSender) -> some Shape {
        UnevenRoundedRectangle(
            topLeadingRadius: 18,
            bottomLeadingRadius: sender == .agent ? 4 : 18,
            bottomTrailingRadius: sender == .user ? 4 : 18,
            topTrailingRadius: 18,
            style: .continuous
        )
    }

    private var agentAvatar: some View {
        ZStack {
            Circle().fill(agentBlue).frame(width: 30, height: 30)
            Text(String(agentName.prefix(1)))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.white)
        }
    }

    private var userAvatar: some View {
        ZStack {
            Circle()
                .fill(LinearGradient(colors: [accentGreen, darkGreen], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 30, height: 30)
            Image(systemName: "person.fill")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(.white)
        }
    }

    private var typingBubble: some View {
        HStack(alignment: .bottom, spacing: 8) {
            agentAvatar
            TypingDots(color: .secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(.white, in: bubbleShape(for: .agent))
                .overlay {
                    bubbleShape(for: .agent)
                        .stroke(Color.black.opacity(0.06), lineWidth: 1)
                }
            Spacer(minLength: 40)
        }
    }

    // MARK: Quick reply chips

    @ViewBuilder
    private var quickReplyBar: some View {
        if messages.count <= 2 && !agentTyping {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(quickReplies) { reply in
                        Button {
                            send(reply.text)
                        } label: {
                            Text(reply.text)
                                .font(.thmanyah(size: 13, weight: .heavy))
                                .foregroundStyle(darkGreen)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(surfaceTint, in: Capsule())
                                .overlay { Capsule().stroke(darkGreen.opacity(0.25), lineWidth: 1) }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
            }
            .background(.white)
            .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
        }
    }

    // MARK: Composer

    private var composer: some View {
        HStack(spacing: 8) {
            Button { } label: {
                Image(systemName: "paperclip")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 42, height: 42)
                    .background(Color(white: 0.96), in: Circle())
            }
            .buttonStyle(.plain)

            TextField(
                lang.tr("اكتب رسالتك…", "Type your message…"),
                text: $draft,
                axis: .vertical
            )
            .font(.thmanyah(size: 15))
            .foregroundStyle(.black)
            .lineLimit(1...4)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .focused($inputFocused)

            Button {
                let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { return }
                send(text)
                draft = ""
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 42, height: 42)
                    .background(
                        draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? Color(white: 0.8) : darkGreen,
                        in: Circle()
                    )
            }
            .buttonStyle(.plain)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.white)
        .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
    }

    // MARK: Conversation logic

    private func startGreeting() {
        guard messages.isEmpty else { return }
        agentTyping = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            agentTyping = false
            withAnimation(.easeOut(duration: 0.22)) {
                messages.append(ChatMessage(
                    sender: .agent,
                    text: lang.tr(
                        "مرحباً \(UserProfile.sample.name.split(separator: " ").first.map(String.init) ?? "")! 👋 أنا \(agentName) من فريق دعم Grab. كيف يمكنني مساعدتك اليوم؟",
                        "Hi \(UserProfile.sample.name.split(separator: " ").first.map(String.init) ?? "")! 👋 I'm \(agentName) from Grab support. How can I help you today?"
                    ),
                    timestamp: Self.now()
                ))
            }
        }
    }

    private func send(_ text: String) {
        withAnimation(.easeOut(duration: 0.18)) {
            messages.append(ChatMessage(sender: .user, text: text, timestamp: Self.now()))
        }
        replyTo(text)
    }

    /// Pattern-match the user message to a canned reply (mirrors how real-app
    /// triage bots work before handing off to a human agent).
    private func replyTo(_ text: String) {
        agentTyping = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
            agentTyping = false
            let lower = text.lowercased()
            let reply: String
            if lower.contains("where") || lower.contains("أين") || lower.contains("eta") {
                reply = lang.tr(
                    "سأتحقق من حالة طلبك الآن — يبدو أن السائق على بُعد 15 دقيقة. هل ترى موقعه في تطبيق التتبع؟",
                    "Let me check your order — looks like the driver is about 15 min away. Can you see them in the tracking screen?"
                )
            } else if lower.contains("missing") || lower.contains("wrong") || lower.contains("مفقود") || lower.contains("خاطئ") {
                reply = lang.tr(
                    "آسفة لذلك 🙏 سنعالج الأمر فوراً. هل يمكنك تأكيد العناصر المفقودة لأبدأ إجراء التعويض؟",
                    "I'm sorry about that 🙏 We'll fix it right away. Can you confirm which items are missing so I can start the refund?"
                )
            } else if lower.contains("refund") || lower.contains("استرداد") {
                reply = lang.tr(
                    "بالتأكيد. سأبدأ طلب الاسترداد — يصل المبلغ إلى بطاقتك خلال 1–3 أيام عمل. هل ترغب في الاسترداد الكامل أم الجزئي؟",
                    "Of course. I'll start the refund — funds return to your card in 1–3 business days. Full or partial refund?"
                )
            } else if lower.contains("driver") || lower.contains("سائق") {
                reply = lang.tr(
                    "أخبريني المزيد — هل المشكلة في التواصل أم في طريقة التوصيل؟ سأتدخل مباشرة إذا لزم الأمر.",
                    "Tell me more — is the issue communication or the delivery itself? I can step in directly if needed."
                )
            } else {
                reply = lang.tr(
                    "تمام، تم تدوين ملاحظتك. سأبحث في الأمر وأعود إليك خلال دقائق قليلة.",
                    "Got it, I've made a note. Let me look into this and get back to you in a few minutes."
                )
            }
            withAnimation(.easeOut(duration: 0.22)) {
                messages.append(ChatMessage(sender: .agent, text: reply, timestamp: Self.now()))
            }
        }
    }

    private static func now() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: Date())
    }
}

// MARK: - Chat data + helpers

private enum ChatSender { case user, agent }

private struct ChatMessage: Identifiable {
    let id = UUID()
    let sender: ChatSender
    let text: String
    let timestamp: String
}

private struct QuickReply: Identifiable {
    let id: String
    let text: String
}

private struct TypingDots: View {
    let color: Color
    @State private var phase: Int = 0

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<3, id: \.self) { i in
                Circle()
                    .fill(color.opacity(phase == i ? 1 : 0.35))
                    .frame(width: 6, height: 6)
            }
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 0.35, repeats: true) { t in
                phase = (phase + 1) % 3
                if phase == 0 { /* keep timer running */ }
                _ = t // suppress unused warning
            }
        }
    }
}

// MARK: - Email support screen

/// Email composer — same pattern as DoorDash / Uber Eats web help forms:
/// subject, optional order reference, message body, attachment placeholder,
/// then a success state once sent.
private struct EmailSupportScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss

    @State private var topic: EmailTopic = .order
    @State private var subject: String = ""
    @State private var orderID: String = ""
    @State private var message: String = ""
    @State private var attachmentName: String?
    @State private var isSending = false
    @State private var didSend = false
    @FocusState private var focusedField: Field?

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private enum Field { case subject, orderID, message }

    private var canSend: Bool {
        !subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        Group {
            if didSend { successState } else { formState }
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("راسلنا عبر البريد", "Email support"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    // MARK: Form state

    private var formState: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                introCard
                topicPicker
                subjectField
                orderIDField
                messageField
                attachmentRow
                sendButton
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var introCard: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "envelope.badge.fill")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color(red: 0.96, green: 0.45, blue: 0.0), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(lang.tr("سنرد خلال 24 ساعة", "We reply within 24 hours"))
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                Text(lang.tr(
                    "للأمور العاجلة، نوصي بالدردشة المباشرة — متوسط الرد 2 دقيقة.",
                    "For urgent issues we recommend live chat — average reply 2 min."
                ))
                .font(.thmanyah(size: 12))
                .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private var topicPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("الموضوع", "Topic"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            FlowChipRow(items: EmailTopic.allCases.map { $0 }, selected: $topic) { topic in
                topic.title(lang)
            }
        }
    }

    private var subjectField: some View {
        labeledField(label: lang.tr("العنوان", "Subject")) {
            TextField(lang.tr("لخّص المشكلة بكلمات قليلة", "Briefly describe the issue"), text: $subject)
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
                .focused($focusedField, equals: .subject)
        }
    }

    private var orderIDField: some View {
        labeledField(label: lang.tr("رقم الطلب (اختياري)", "Order number (optional)")) {
            TextField("#12345", text: $orderID)
                .font(.thmanyah(size: 15))
                .foregroundStyle(.black)
                .focused($focusedField, equals: .orderID)
                .keyboardType(.asciiCapable)
        }
    }

    private var messageField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("التفاصيل", "Details"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)

            ZStack(alignment: .topLeading) {
                if message.isEmpty {
                    Text(lang.tr(
                        "اشرح ما حدث، الوقت، والمطعم — كلما زادت التفاصيل، أسرعنا في الحل.",
                        "Describe what happened, when, and which restaurant — more detail helps us resolve faster."
                    ))
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 14)
                }
                TextEditor(text: $message)
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.black)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(minHeight: 160)
                    .focused($focusedField, equals: .message)
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
    }

    private var attachmentRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("مرفقات", "Attachments"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button {
                    attachmentName = attachmentName == nil ? "receipt.jpg" : nil
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: attachmentName == nil ? "paperclip" : "checkmark")
                            .font(.system(size: 13, weight: .heavy))
                        Text(attachmentName == nil
                            ? lang.tr("إرفاق صورة", "Attach photo")
                            : (attachmentName ?? "")
                        )
                        .font(.thmanyah(size: 13, weight: .heavy))
                    }
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(surfaceTint, in: Capsule())
                }
                .buttonStyle(.plain)
                Spacer()
            }
        }
    }

    private var sendButton: some View {
        Button(action: send) {
            HStack(spacing: 10) {
                if isSending {
                    ProgressView().tint(darkGreen).scaleEffect(0.9)
                } else {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 14, weight: .heavy))
                }
                Text(lang.tr("إرسال الرسالة", "Send message"))
                    .font(.thmanyah(size: 16, weight: .heavy))
            }
            .foregroundStyle(darkGreen)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(
                canSend ? accentGreen : Color(white: 0.85),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSend || isSending)
        .padding(.top, 4)
    }

    private func labeledField<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            content()
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
    }

    // MARK: Success state

    private var successState: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(accentGreen.opacity(0.25))
                    .frame(width: 96, height: 96)
                Image(systemName: "checkmark")
                    .font(.system(size: 42, weight: .heavy))
                    .foregroundStyle(darkGreen)
            }
            Text(lang.tr("تم إرسال رسالتك ✉️", "Your message is on the way ✉️"))
                .font(.thmanyah(size: 22, weight: .heavy))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
            Text(lang.tr(
                "ستصلك ردود فريق الدعم على بريدك الإلكتروني خلال 24 ساعة.",
                "You'll get a reply from our support team in your inbox within 24 hours."
            ))
            .font(.thmanyah(size: 14))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 28)

            Button { dismiss() } label: {
                Text(lang.tr("العودة إلى الدعم", "Back to support"))
                    .font(.thmanyah(size: 16, weight: .heavy))
                    .foregroundStyle(darkGreen)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(accentGreen, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 16)
            .padding(.top, 12)
        }
        .padding(.vertical, 48)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Actions

    private func send() {
        focusedField = nil
        isSending = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            isSending = false
            withAnimation(.spring(response: 0.45, dampingFraction: 0.85)) {
                didSend = true
            }
        }
    }
}

private enum EmailTopic: CaseIterable, Hashable {
    case order, refund, driver, payment, account, other

    func title(_ lang: LanguageStore) -> String {
        switch self {
        case .order:   return lang.tr("مشكلة بالطلب", "Order issue")
        case .refund:  return lang.tr("استرداد", "Refund")
        case .driver:  return lang.tr("السائق", "Driver")
        case .payment: return lang.tr("الدفع", "Payment")
        case .account: return lang.tr("الحساب", "Account")
        case .other:   return lang.tr("أخرى", "Other")
        }
    }
}

/// Compact wrap-able chip row.
private struct FlowChipRow<Item: Hashable>: View {
    @Environment(LanguageStore.self) private var lang
    let items: [Item]
    @Binding var selected: Item
    let title: (Item) -> String

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        FlexibleStack(spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isSelected = item == selected
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { selected = item }
                } label: {
                    Text(title(item))
                        .font(.thmanyah(size: 13, weight: .heavy))
                        .foregroundStyle(isSelected ? darkGreen : .black)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(
                            isSelected ? accentGreen : Color.white,
                            in: Capsule()
                        )
                        .overlay {
                            Capsule().stroke(
                                isSelected ? darkGreen : Color.black.opacity(0.08),
                                lineWidth: 1
                            )
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Lightweight flow layout (iOS 26 Layout protocol).
private struct FlexibleStack: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var currentX: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if currentX + size.width > maxWidth {
                totalHeight += rowHeight + spacing
                currentX = 0
                rowHeight = 0
            }
            currentX += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        totalHeight += rowHeight
        return CGSize(width: maxWidth.isFinite ? maxWidth : currentX, height: totalHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = bounds.minX
        var y: CGFloat = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

#Preview {
    AccountView()
        .environment(LanguageStore())
        .environment(AuthStore())
        .environment(AddressStore())
}
