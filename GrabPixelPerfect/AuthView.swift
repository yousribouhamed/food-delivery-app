import SwiftUI

// MARK: - User & store

struct AuthUser: Hashable {
    let name: String
    let phone: String

    var initial: String { String(name.prefix(1)).uppercased() }
}

@Observable
final class AuthStore {
    var isAuthenticated: Bool = false
    var currentUser: AuthUser?

    /// Seeded "known" accounts so the Sign-in flow has something to recognise.
    /// In a real backend this lookup happens server-side after OTP verification.
    private let registeredAccounts: [String: String] = [
        "+213 555 123 456": "Mohamed Ali",
        "+213 661 987 654": "Sara Benhamou"
    ]

    func accountExists(forFullPhone phone: String) -> Bool {
        registeredAccounts[phone] != nil
    }

    func login(fullPhone: String) {
        let displayName = registeredAccounts[fullPhone] ?? tr("صديق", "Friend")
        currentUser = AuthUser(name: displayName, phone: fullPhone)
        isAuthenticated = true
    }

    func register(fullPhone: String, name: String) {
        currentUser = AuthUser(name: name, phone: fullPhone)
        isAuthenticated = true
    }

    func signOut() {
        isAuthenticated = false
        currentUser = nil
    }
}

// MARK: - Dialing codes

struct DialingCode: Hashable, Identifiable {
    var id: String { countryCode }
    let countryCode: String
    let dial: String
    let flag: String
    let name: String
    let nameAr: String

    func displayName(_ lang: LanguageStore) -> String {
        lang.current == .ar ? nameAr : name
    }

    static let `default` = DialingCode(countryCode: "DZ", dial: "+213", flag: "🇩🇿", name: "Algeria", nameAr: "الجزائر")

    static let all: [DialingCode] = [
        .default,
        DialingCode(countryCode: "TN", dial: "+216", flag: "🇹🇳", name: "Tunisia",       nameAr: "تونس"),
        DialingCode(countryCode: "MA", dial: "+212", flag: "🇲🇦", name: "Morocco",       nameAr: "المغرب"),
        DialingCode(countryCode: "EG", dial: "+20",  flag: "🇪🇬", name: "Egypt",         nameAr: "مصر"),
        DialingCode(countryCode: "FR", dial: "+33",  flag: "🇫🇷", name: "France",        nameAr: "فرنسا"),
        DialingCode(countryCode: "SA", dial: "+966", flag: "🇸🇦", name: "Saudi Arabia",  nameAr: "السعودية"),
        DialingCode(countryCode: "AE", dial: "+971", flag: "🇦🇪", name: "UAE",           nameAr: "الإمارات"),
        DialingCode(countryCode: "GB", dial: "+44",  flag: "🇬🇧", name: "UK",            nameAr: "المملكة المتحدة"),
        DialingCode(countryCode: "US", dial: "+1",   flag: "🇺🇸", name: "USA",           nameAr: "الولايات المتحدة")
    ]
}

// MARK: - Shared style tokens (mirror the app's accent system)

private enum AuthStyle {
    static let accentGreen  = Color(red: 0.345, green: 0.898, blue: 0.0)
    static let darkGreen    = Color(red: 0.086, green: 0.345, blue: 0.0)
    static let surfaceTint  = Color(red: 0.945, green: 0.992, blue: 0.92)
    static let pageBG       = Color(white: 0.965)
    static let fieldBorder  = Color.black.opacity(0.06)
    static let errorRed     = Color(red: 0.86, green: 0.24, blue: 0.22)
}

// MARK: - Auth flow root

enum AuthIntent: Hashable {
    case login, register
}

private enum AuthRoute: Hashable {
    case phone(intent: AuthIntent)
    case otp(intent: AuthIntent, dial: String, formatted: String)
    case name(dial: String, formatted: String)
}

struct AuthFlowView: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AuthStore.self) private var auth

    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            AuthWelcomeScreen(
                onRegister: { path.append(AuthRoute.phone(intent: .register)) },
                onLogin:    { path.append(AuthRoute.phone(intent: .login)) }
            )
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .phone(let intent):
                    PhoneEntryScreen(intent: intent) { dial, _, formatted in
                        path.append(AuthRoute.otp(intent: intent, dial: dial, formatted: formatted))
                    }
                case .otp(let intent, let dial, let formatted):
                    OTPVerificationScreen(
                        intent: intent,
                        dial: dial,
                        formattedPhone: formatted,
                        onEditNumber: { path.removeLast() }
                    ) {
                        let fullPhone = "\(dial) \(formatted)"
                        switch intent {
                        case .login:
                            auth.login(fullPhone: fullPhone)
                        case .register:
                            path.append(AuthRoute.name(dial: dial, formatted: formatted))
                        }
                    }
                case .name(let dial, let formatted):
                    NameEntryScreen(formattedPhone: "\(dial) \(formatted)") { name in
                        auth.register(fullPhone: "\(dial) \(formatted)", name: name)
                    }
                }
            }
        }
        .tint(AuthStyle.darkGreen)
        .environment(\.layoutDirection, lang.current.layoutDirection)
        .environment(\.locale, lang.current.locale)
    }
}

// MARK: - Welcome

private struct AuthWelcomeScreen: View {
    @Environment(LanguageStore.self) private var lang
    let onRegister: () -> Void
    let onLogin: () -> Void

    var body: some View {
        ZStack {
            backgroundGradient.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 24)
                heroBlock
                Spacer(minLength: 16)
                copyBlock
                Spacer(minLength: 28)
                ctaBlock
                legalFootnote
                    .padding(.top, 14)
                    .padding(.bottom, 8)
            }
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .topTrailing) { languageSwitch.padding(.trailing, 16).padding(.top, 8) }
    }

    private var backgroundGradient: some View {
        LinearGradient(
            colors: [Color.white, AuthStyle.surfaceTint],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var heroBlock: some View {
        ZStack {
            Circle()
                .fill(AuthStyle.surfaceTint)
                .frame(width: 260, height: 260)
                .blur(radius: 0.5)
                .overlay {
                    Circle()
                        .stroke(AuthStyle.accentGreen.opacity(0.25), lineWidth: 1.5)
                        .frame(width: 260, height: 260)
                }

            Image("HeroMascot")
                .resizable()
                .scaledToFit()
                .frame(width: 210, height: 210)
                .shadow(color: .black.opacity(0.1), radius: 12, y: 6)
        }
    }

    private var copyBlock: some View {
        VStack(spacing: 10) {
            Text(lang.tr("أهلاً بك في Grab", "Welcome to Grab"))
                .font(.thmanyah(size: 30, weight: .heavy))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)

            Text(lang.tr(
                "اطلب طعامك المفضل من مطاعمك المحلية واستمتع بتوصيل سريع إلى باب منزلك.",
                "Order from your favorite local restaurants and get it delivered fast."
            ))
            .font(.thmanyah(size: 15))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .padding(.horizontal, 6)
        }
    }

    private var ctaBlock: some View {
        VStack(spacing: 12) {
            Button(action: onRegister) {
                Text(lang.tr("إنشاء حساب", "Create account"))
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(AuthStyle.darkGreen)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(AuthStyle.accentGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)

            Button(action: onLogin) {
                HStack(spacing: 6) {
                    Text(lang.tr("لديك حساب بالفعل؟", "Already have an account?"))
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(.secondary)
                    Text(lang.tr("تسجيل الدخول", "Sign in"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(AuthStyle.darkGreen)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private var legalFootnote: some View {
        Text(lang.tr(
            "بمتابعتك، فإنك توافق على شروط الاستخدام وسياسة الخصوصية.",
            "By continuing, you agree to our Terms of Use and Privacy Policy."
        ))
        .font(.thmanyah(size: 11))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 12)
    }

    private var languageSwitch: some View {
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
            HStack(spacing: 6) {
                Text(lang.current.flag).font(.system(size: 14))
                Text(lang.current == .ar ? "AR" : "EN")
                    .font(.thmanyah(size: 12, weight: .heavy))
                    .foregroundStyle(AuthStyle.darkGreen)
                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(AuthStyle.darkGreen)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(.white, in: Capsule())
            .shadow(color: .black.opacity(0.05), radius: 4, y: 1)
        }
        .menuStyle(.button)
    }
}

// MARK: - Phone entry

private struct PhoneEntryScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AuthStore.self) private var auth

    let intent: AuthIntent
    let onContinue: (_ dial: String, _ raw: String, _ formatted: String) -> Void

    @State private var dialCode: DialingCode = .default
    @State private var rawNumber: String = ""
    @State private var showCountryPicker = false
    @State private var showLoginNotFound = false
    @FocusState private var fieldFocused: Bool

    private var formatted: String { Self.formatNational(rawNumber) }
    private var fullPhone: String { "\(dialCode.dial) \(formatted)" }
    private var isValid: Bool { rawNumber.count >= 8 && rawNumber.count <= 12 }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                headerBlock
                fieldBlock
                if showLoginNotFound { notFoundCard.transition(.opacity) }
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(AuthStyle.pageBG)
        .navigationTitle(intent == .register
                         ? lang.tr("إنشاء حساب", "Create account")
                         : lang.tr("تسجيل الدخول", "Sign in"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { continueButton }
        .sheet(isPresented: $showCountryPicker) {
            CountryCodePicker(selected: $dialCode)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .onAppear { fieldFocused = true }
        .animation(.easeInOut(duration: 0.2), value: showLoginNotFound)
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("ما هو رقم هاتفك؟", "What's your phone number?"))
                .font(.thmanyah(size: 26, weight: .heavy))
                .foregroundStyle(.black)
                .lineLimit(2)
                .multilineTextAlignment(.leading)

            Text(intent == .register
                 ? lang.tr("سنرسل رمز تحقق لإثبات أنه رقمك.",
                           "We'll text you a code to verify it's yours.")
                 : lang.tr("سنرسل رمز تحقق لتأكيد دخولك.",
                           "We'll text you a code to confirm it's you."))
                .font(.thmanyah(size: 14))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var fieldBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("رقم الهاتف", "Phone number"))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Button { showCountryPicker = true } label: {
                    HStack(spacing: 6) {
                        Text(dialCode.flag).font(.system(size: 20))
                        Text(dialCode.dial)
                            .font(.thmanyah(size: 16, weight: .heavy))
                            .foregroundStyle(.black)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 50)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(AuthStyle.fieldBorder, lineWidth: 1)
                    }
                }
                .buttonStyle(.plain)

                TextField("555 123 456", text: $rawNumber)
                    .keyboardType(.numberPad)
                    .textContentType(.telephoneNumber)
                    .focused($fieldFocused)
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(fieldFocused ? AuthStyle.accentGreen : AuthStyle.fieldBorder,
                                    lineWidth: fieldFocused ? 1.4 : 1)
                    }
                    .environment(\.layoutDirection, .leftToRight)
                    .onChange(of: rawNumber) { _, new in
                        rawNumber = new.filter(\.isNumber)
                        if rawNumber.count > 12 { rawNumber = String(rawNumber.prefix(12)) }
                        if showLoginNotFound { showLoginNotFound = false }
                    }
            }

            Text(lang.tr(
                "سنستخدم هذا الرقم لإرسال تحديثات الطلبات وتسجيل الدخول.",
                "We'll use this number for order updates and signing in."
            ))
            .font(.thmanyah(size: 11))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
        }
    }

    private var notFoundCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(AuthStyle.errorRed)
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 4) {
                Text(lang.tr("لا يوجد حساب بهذا الرقم", "No account with this number"))
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(.black)
                Text(lang.tr(
                    "تحقق من الرقم أو أنشئ حساباً جديداً.",
                    "Check the number or create a new account."
                ))
                .font(.thmanyah(size: 12))
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(AuthStyle.errorRed.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var continueButton: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.black.opacity(0.05))
            Button {
                handleContinue()
            } label: {
                Text(lang.tr("متابعة", "Continue"))
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(isValid ? AuthStyle.darkGreen : Color(white: 0.55))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(isValid ? AuthStyle.accentGreen : Color(white: 0.92),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!isValid)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.white)
    }

    private func handleContinue() {
        if intent == .login, !auth.accountExists(forFullPhone: fullPhone) {
            withAnimation { showLoginNotFound = true }
            return
        }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        onContinue(dialCode.dial, rawNumber, formatted)
    }

    /// Pretty-print the national number in groups of 3 (e.g. "555 123 456").
    /// Purely cosmetic — the raw digits are what we send.
    static func formatNational(_ digits: String) -> String {
        let chars = Array(digits)
        var out: [String] = []
        var i = 0
        while i < chars.count {
            let end = min(i + 3, chars.count)
            out.append(String(chars[i..<end]))
            i = end
        }
        return out.joined(separator: " ")
    }
}

// MARK: - Country code picker

private struct CountryCodePicker: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss
    @Binding var selected: DialingCode

    @State private var query: String = ""

    private var results: [DialingCode] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return DialingCode.all }
        return DialingCode.all.filter {
            $0.name.lowercased().contains(q)
            || $0.nameAr.contains(q)
            || $0.dial.contains(q)
            || $0.countryCode.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchField
                    .padding(.horizontal, 16)
                    .padding(.top, 6)
                    .padding(.bottom, 10)

                List(results) { code in
                    Button {
                        selected = code
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Text(code.flag).font(.system(size: 22))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(code.displayName(lang))
                                    .font(.thmanyah(size: 15, weight: .heavy))
                                    .foregroundStyle(.black)
                                Text(code.countryCode)
                                    .font(.thmanyah(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(code.dial)
                                .font(.thmanyah(size: 15, weight: .heavy))
                                .foregroundStyle(.secondary)
                            if code == selected {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(AuthStyle.darkGreen)
                            }
                        }
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .listRowBackground(Color.clear)
                }
                .listStyle(.plain)
            }
            .background(AuthStyle.pageBG)
            .navigationTitle(lang.tr("اختر الدولة", "Choose country"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(lang.tr("ابحث عن دولة", "Search country"), text: $query)
                .font(.thmanyah(size: 15))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(AuthStyle.fieldBorder, lineWidth: 1)
        }
    }
}

// MARK: - OTP verification

private struct OTPVerificationScreen: View {
    @Environment(LanguageStore.self) private var lang

    let intent: AuthIntent
    let dial: String
    let formattedPhone: String
    let onEditNumber: () -> Void
    let onVerified: () -> Void

    @State private var code: String = ""
    @State private var secondsRemaining: Int = 30
    @State private var isVerifying: Bool = false
    @State private var showError: Bool = false
    @FocusState private var focused: Bool

    private let codeLength = 4
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var isComplete: Bool { code.count == codeLength }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                headerBlock

                OTPInput(code: $code, length: codeLength, focused: $focused, hasError: showError)

                if showError {
                    Label(lang.tr("الرمز غير صحيح، حاول مرة أخرى.",
                                  "That code didn't match. Try again."),
                          systemImage: "exclamationmark.circle.fill")
                        .font(.thmanyah(size: 12, weight: .heavy))
                        .foregroundStyle(AuthStyle.errorRed)
                        .transition(.opacity)
                }

                resendBlock

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 16)
        }
        .background(AuthStyle.pageBG)
        .navigationTitle(lang.tr("التحقق", "Verification"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { verifyButton }
        .onAppear { focused = true }
        .onReceive(timer) { _ in
            if secondsRemaining > 0 { secondsRemaining -= 1 }
        }
        .onChange(of: code) { _, _ in
            if showError { withAnimation { showError = false } }
            if isComplete { Task { await autoVerify() } }
        }
        .animation(.easeInOut(duration: 0.2), value: showError)
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.tr("تحقق من رقم هاتفك", "Verify your number"))
                .font(.thmanyah(size: 26, weight: .heavy))
                .foregroundStyle(.black)

            VStack(alignment: .leading, spacing: 6) {
                Text(lang.tr(
                    "أدخل الرمز المكوّن من 4 أرقام الذي أرسلناه إلى",
                    "Enter the 4-digit code we sent to"
                ))
                .font(.thmanyah(size: 14))
                .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Text("\(dial) \(formattedPhone)")
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .environment(\.layoutDirection, .leftToRight)

                    Button(action: onEditNumber) {
                        HStack(spacing: 4) {
                            Image(systemName: "pencil")
                                .font(.system(size: 10, weight: .bold))
                            Text(lang.tr("تعديل", "Edit"))
                                .font(.thmanyah(size: 12, weight: .heavy))
                        }
                        .foregroundStyle(AuthStyle.darkGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(AuthStyle.surfaceTint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resendBlock: some View {
        HStack(spacing: 6) {
            Text(lang.tr("لم يصلك الرمز؟", "Didn't get the code?"))
                .font(.thmanyah(size: 13))
                .foregroundStyle(.secondary)

            if secondsRemaining > 0 {
                Text(lang.tr(
                    "إعادة الإرسال خلال \(secondsRemaining) ثانية",
                    "Resend in \(secondsRemaining)s"
                ))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(Color(white: 0.55))
            } else {
                Button {
                    secondsRemaining = 30
                    code = ""
                    focused = true
                    UIImpactFeedbackGenerator(style: .soft).impactOccurred()
                } label: {
                    Text(lang.tr("إعادة الإرسال", "Resend code"))
                        .font(.thmanyah(size: 13, weight: .heavy))
                        .foregroundStyle(AuthStyle.darkGreen)
                }
                .buttonStyle(.plain)
            }
            Spacer(minLength: 0)
        }
    }

    private var verifyButton: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.black.opacity(0.05))
            Button {
                Task { await autoVerify() }
            } label: {
                HStack(spacing: 8) {
                    if isVerifying {
                        ProgressView()
                            .progressViewStyle(.circular)
                            .tint(AuthStyle.darkGreen)
                            .scaleEffect(0.9)
                    }
                    Text(intent == .register
                         ? lang.tr("تحقق ومتابعة", "Verify & continue")
                         : lang.tr("تحقق وتسجيل الدخول", "Verify & sign in"))
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(isComplete ? AuthStyle.darkGreen : Color(white: 0.55))
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(isComplete ? AuthStyle.accentGreen : Color(white: 0.92),
                            in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!isComplete || isVerifying)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.white)
    }

    private func autoVerify() async {
        guard isComplete, !isVerifying else { return }
        isVerifying = true
        try? await Task.sleep(for: .milliseconds(450))
        // Demo: accept any 4-digit code except "0000".
        if code == "0000" {
            withAnimation { showError = true }
            UINotificationFeedbackGenerator().notificationOccurred(.error)
            code = ""
            focused = true
        } else {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onVerified()
        }
        isVerifying = false
    }
}

// MARK: - OTP digit input

private struct OTPInput: View {
    @Binding var code: String
    let length: Int
    let focused: FocusState<Bool>.Binding
    let hasError: Bool

    var body: some View {
        ZStack {
            // Invisible TextField captures the keyboard + paste + oneTimeCode autofill.
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused(focused)
                .foregroundStyle(.clear)
                .tint(.clear)
                .frame(width: 1, height: 1)
                .opacity(0.01)

            HStack(spacing: 12) {
                ForEach(0..<length, id: \.self) { i in
                    digitBox(at: i)
                }
            }
            .environment(\.layoutDirection, .leftToRight)
            .contentShape(.rect)
            .onTapGesture { focused.wrappedValue = true }
        }
        .onChange(of: code) { _, new in
            let filtered = new.filter(\.isNumber)
            let capped = String(filtered.prefix(length))
            if capped != new { code = capped }
        }
    }

    private func digitBox(at index: Int) -> some View {
        let chars = Array(code)
        let digit = index < chars.count ? String(chars[index]) : ""
        let isActive = focused.wrappedValue && index == code.count
        let strokeColor: Color = {
            if hasError { return AuthStyle.errorRed }
            if !digit.isEmpty { return AuthStyle.accentGreen }
            if isActive { return AuthStyle.accentGreen }
            return AuthStyle.fieldBorder
        }()

        return Text(digit)
            .font(.thmanyah(size: 28, weight: .heavy))
            .foregroundStyle(.black)
            .frame(width: 64, height: 68)
            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(strokeColor, lineWidth: !digit.isEmpty || isActive || hasError ? 1.6 : 1)
            }
            .overlay(alignment: .bottom) {
                if digit.isEmpty && isActive {
                    Rectangle()
                        .fill(AuthStyle.darkGreen)
                        .frame(width: 16, height: 2)
                        .padding(.bottom, 18)
                        .opacity(0.65)
                }
            }
            .shadow(color: .black.opacity(0.03), radius: 4, y: 2)
            .animation(.easeInOut(duration: 0.15), value: digit)
            .animation(.easeInOut(duration: 0.15), value: isActive)
    }
}

// MARK: - Name entry (register only)

private struct NameEntryScreen: View {
    @Environment(LanguageStore.self) private var lang

    let formattedPhone: String
    let onComplete: (_ name: String) -> Void

    @State private var name: String = ""
    @FocusState private var focused: Bool

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }
    private var isValid: Bool { trimmedName.count >= 2 }

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                headerBlock
                nameField
                tipCard
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 16)
        }
        .background(AuthStyle.pageBG)
        .navigationTitle(lang.tr("الملف الشخصي", "Your profile"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { continueButton }
        .onAppear { focused = true }
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            avatarPreview

            Text(lang.tr("ما اسمك؟", "What's your name?"))
                .font(.thmanyah(size: 26, weight: .heavy))
                .foregroundStyle(.black)
                .padding(.top, 6)

            Text(lang.tr(
                "نستخدم اسمك على إيصالات الطلبات وفي محادثاتنا معك.",
                "We use your name on your receipts and when we chat with you."
            ))
            .font(.thmanyah(size: 14))
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var avatarPreview: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(colors: [AuthStyle.accentGreen, AuthStyle.darkGreen],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .frame(width: 68, height: 68)
            Text(trimmedName.isEmpty ? "?" : String(trimmedName.prefix(1)).uppercased())
                .font(.thmanyah(size: 28, weight: .heavy))
                .foregroundStyle(.white)
        }
        .shadow(color: AuthStyle.darkGreen.opacity(0.25), radius: 8, y: 4)
        .animation(.easeInOut(duration: 0.2), value: trimmedName)
    }

    private var nameField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("الاسم الكامل", "Full name"))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)

            HStack(spacing: 10) {
                Image(systemName: "person.fill")
                    .foregroundStyle(.secondary)
                TextField(lang.tr("مثل: محمد علي", "e.g. Mohamed Ali"), text: $name)
                    .textContentType(.name)
                    .textInputAutocapitalization(.words)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(.black)
            }
            .padding(.horizontal, 14)
            .frame(height: 50)
            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(focused ? AuthStyle.accentGreen : AuthStyle.fieldBorder,
                            lineWidth: focused ? 1.4 : 1)
            }
        }
    }

    private var tipCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "phone.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AuthStyle.darkGreen)
                .frame(width: 32, height: 32)
                .background(AuthStyle.surfaceTint, in: Circle())

            VStack(alignment: .leading, spacing: 2) {
                Text(lang.tr("الرقم الذي تم التحقق منه", "Verified number"))
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                Text(formattedPhone)
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                    .environment(\.layoutDirection, .leftToRight)
            }

            Spacer(minLength: 0)

            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 18))
                .foregroundStyle(AuthStyle.darkGreen)
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    private var continueButton: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.black.opacity(0.05))
            Button {
                guard isValid else { return }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                onComplete(trimmedName)
            } label: {
                Text(lang.tr("إنهاء التسجيل", "Finish sign up"))
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(isValid ? AuthStyle.darkGreen : Color(white: 0.55))
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(isValid ? AuthStyle.accentGreen : Color(white: 0.92),
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!isValid)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(.white)
    }
}

// MARK: - Preview helpers

#Preview("Welcome") {
    AuthFlowView()
        .environment(AuthStore())
        .environment(LanguageStore())
}
