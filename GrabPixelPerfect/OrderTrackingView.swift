import SwiftUI
import MapKit

// MARK: - Public models

struct PlacedOrder: Identifiable {
    let id = UUID()
    let items: [CartItem]
    let address: SavedAddress
    let subtotal: Int
    let deliveryFee: Int
    let discount: Int
    let tip: Int
    let savedAmount: Int
    let paymentMethod: PaymentMethod
    let restaurantName: String

    var total: Int { max(0, subtotal + deliveryFee - discount + tip) }
}

enum OrderStage: Int, CaseIterable, Hashable {
    case confirmed
    case preparing
    case onTheWay
    case delivered

    var title: String {
        switch self {
        case .confirmed: return tr("تم تأكيد طلبك", "Order confirmed")
        case .preparing: return tr("المطعم يحضّر طلبك", "Restaurant is preparing your order")
        case .onTheWay: return tr("السائق في الطريق إليك", "Driver on the way to you")
        case .delivered: return tr("تم التسليم — بالهناء والشفاء!", "Delivered — bon appétit!")
        }
    }

    var emoji: String {
        switch self {
        case .confirmed: return "🎉"
        case .preparing: return "👨‍🍳"
        case .onTheWay: return "🛵"
        case .delivered: return "🏠"
        }
    }

    var iconName: String {
        switch self {
        case .confirmed: return "checkmark"
        case .preparing: return "fork.knife"
        case .onTheWay: return "scooter"
        case .delivered: return "house.fill"
        }
    }

    var shortLabel: String {
        switch self {
        case .confirmed: return tr("تأكيد", "Confirm")
        case .preparing: return tr("تحضير", "Preparing")
        case .onTheWay: return tr("توصيل", "Delivery")
        case .delivered: return tr("وصول", "Arrival")
        }
    }
}

// MARK: - Shared tracking store

@Observable
final class OrderTrackingStore {
    var activeOrder: PlacedOrder?
    var stage: OrderStage = .confirmed
    var etaMinutes: Int = 22
    var expectedArrivalAt: Date = Date()

    /// Set the moment stage becomes `.delivered`. Drives the "rate the restaurant"
    /// modal that auto-presents 10 minutes later, and the review-prompt banner
    /// that stays on Home after delivery.
    var deliveredAt: Date?

    /// User-submitted ratings (0 = not rated yet).
    var driverRating: Int = 0
    var restaurantRating: Int = 0

    /// User has explicitly dismissed the post-delivery review prompt — used to
    /// hide the ongoing-order banner once the user closes it.
    var didDismissReviewPrompt: Bool = false

    @ObservationIgnored private var timer: Timer?

    var progress: CGFloat {
        let total = CGFloat(OrderStage.allCases.count - 1)
        return CGFloat(stage.rawValue) / total * 0.92 + 0.06
    }

    var minutesUntilArrival: Int {
        max(0, Int(expectedArrivalAt.timeIntervalSinceNow / 60))
    }

    /// True while the order is between delivery and the user's explicit
    /// dismissal — banner stays visible to encourage a review.
    var isInReviewPhase: Bool { stage == .delivered && deliveredAt != nil }

    /// True once the auto-prompt window has elapsed (10 min after delivery)
    /// and the user hasn't rated or dismissed yet.
    func shouldAutoPromptRestaurantRating(now: Date = Date()) -> Bool {
        guard let deliveredAt, restaurantRating == 0, !didDismissReviewPrompt else { return false }
        return now.timeIntervalSince(deliveredAt) >= 10 * 60
    }

    func start(_ order: PlacedOrder) {
        activeOrder = order
        stage = .confirmed
        etaMinutes = 22
        expectedArrivalAt = Date().addingTimeInterval(22 * 60)
        deliveredAt = nil
        driverRating = 0
        restaurantRating = 0
        didDismissReviewPrompt = false
        // Fire the first push (order confirmed) immediately.
        Task { @MainActor in notify(stage: .confirmed, order: order) }
        scheduleTimer()
    }

    /// Called from cancellation flow — wipes the whole order immediately.
    func finish() {
        timer?.invalidate()
        timer = nil
        if let id = activeOrder?.id {
            Task { @MainActor in PushNotifications.clearOrder(id) }
        }
        activeOrder = nil
        stage = .confirmed
        etaMinutes = 22
        expectedArrivalAt = Date()
        deliveredAt = nil
        driverRating = 0
        restaurantRating = 0
        didDismissReviewPrompt = false
    }

    /// Called from the "Rate later" / dismiss-banner button on Home.
    /// Clears the active order without going through the cancellation path.
    func dismissReviewedOrder() {
        timer?.invalidate()
        timer = nil
        if let id = activeOrder?.id {
            Task { @MainActor in PushNotifications.clearOrder(id) }
        }
        didDismissReviewPrompt = true
        activeOrder = nil
        stage = .confirmed
        etaMinutes = 22
        expectedArrivalAt = Date()
        deliveredAt = nil
        driverRating = 0
        restaurantRating = 0
    }

    private func scheduleTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 7, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard let next = OrderStage(rawValue: self.stage.rawValue + 1) else {
                self.timer?.invalidate()
                self.timer = nil
                return
            }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.78)) {
                self.stage = next
                self.etaMinutes = next == .delivered ? 0 : max(2, self.etaMinutes - Int.random(in: 5...8))
                if next == .delivered {
                    self.deliveredAt = Date()
                }
            }
            if let order = self.activeOrder {
                Task { @MainActor in self.notify(stage: next, order: order) }
            }
            // Stop progressing once delivered — order stays as "awaiting review".
            if next == .delivered {
                self.timer?.invalidate()
                self.timer = nil
            }
        }
    }

    /// Posts a local notification matching the new stage so the user sees a
    /// lock-screen alert even when the tracking screen is closed.
    @MainActor
    private func notify(stage: OrderStage, order: PlacedOrder) {
        let lang = LanguageStore._currentMirror
        let isRTL = lang == .ar
        let (title, body): (String, String) = {
            switch stage {
            case .confirmed:
                return (
                    isRTL ? "تم تأكيد طلبك ✅" : "Order confirmed ✅",
                    isRTL ? "\(order.restaurantName) استلم طلبك ويستعد للتحضير."
                          : "\(order.restaurantName) received your order and is getting ready."
                )
            case .preparing:
                return (
                    isRTL ? "الطاهي يحضّر طلبك 👨‍🍳" : "Your chef is cooking 👨‍🍳",
                    isRTL ? "بدأ تحضير الوجبة في المطبخ — الوصول حوالي \(self.etaMinutes) دقيقة."
                          : "The kitchen just started cooking — about \(self.etaMinutes) min away."
                )
            case .onTheWay:
                return (
                    isRTL ? "السائق في طريقه إليك 🛵" : "Your driver is on the way 🛵",
                    isRTL ? "خرج الطلب من المطعم — متابعة مباشرة من تطبيق Grab."
                          : "Your order has left the restaurant — track it live in Grab."
                )
            case .delivered:
                return (
                    isRTL ? "تم التسليم — بالهناء والشفاء! 🎉" : "Delivered — bon appétit! 🎉",
                    isRTL ? "نتمنى لك وجبة شهية. لا تنسَ تقييم المطعم."
                          : "Enjoy your meal! Don't forget to rate the restaurant."
                )
            }
        }()

        PushNotifications.post(
            identifier: "order-\(order.id.uuidString)-stage-\(stage.rawValue)",
            title: title,
            body: body
        )
    }
}

// MARK: - Tracking screen

struct OrderTrackingView: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(OrderTrackingStore.self) private var tracking
    @Environment(\.dismiss) private var dismiss

    @State private var factIndex: Int = 0
    @State private var showHelp = false
    @State private var showCancel = false
    @State private var showLiveChat = false
    @State private var showRestaurantRating = false
    @State private var cancelOutcome: CancelOutcome?
    /// Ticks once per second after delivery so the 10-min auto-prompt fires
    /// even if no other view interaction happens.
    @State private var deliveryTick = Date()

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private var facts: [String] {
        [
            lang.tr("💧 احرص على شرب كوب ماء قبل وجبتك — صحتك تستحق.", "💧 Drink a glass of water before your meal — your health is worth it."),
            lang.tr("🛵 معظم طلباتنا تصل خلال 25 دقيقة أو أقل.", "🛵 Most orders arrive within 25 minutes or less."),
            lang.tr("👨‍🍳 الطهاة لدينا يحضّرون كل طبق طازجاً عند الطلب.", "👨‍🍳 Our chefs prepare every dish fresh on order."),
            lang.tr("⭐ كافئ سائقك بإكرامية صغيرة بعد التسليم.", "⭐ Tip your driver after delivery."),
            lang.tr("📍 يمكنك متابعة موقع السائق على الخريطة لحظة بلحظة.", "📍 You can track your driver on the map in real time.")
        ]
    }

    private let factTimer = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    private var order: PlacedOrder { tracking.activeOrder! }
    private var stage: OrderStage { tracking.stage }
    private var etaMinutes: Int { tracking.etaMinutes }
    private var trackerProgress: CGFloat { tracking.progress }

    var body: some View {
        Group {
            if tracking.activeOrder != nil {
                content
            } else {
                Color.clear.onAppear { dismiss() }
            }
        }
        // fullScreenCover (and sheets) host a fresh view tree that doesn't
        // always inherit the presenter's layout direction — re-apply it here
        // so the tracking screen mirrors correctly in Arabic.
        .environment(\.layoutDirection, lang.current.layoutDirection)
        .environment(\.locale, lang.current.locale)
    }

    private var content: some View {
        ZStack(alignment: .top) {
            fullScreenMap

            DraggableSheet {
                VStack(spacing: 14) {
                    if stage == .delivered {
                        // Post-delivery flow — rating becomes the primary CTA,
                        // delivery details slide below.
                        driverRatingCard
                        deliveredSummaryCard
                        addressCard
                        orderSummaryCard
                        paymentCard
                        helpCard
                    } else {
                        etaCard
                        driverCard
                        funFactCard
                        addressCard
                        orderSummaryCard
                        paymentCard
                        helpCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 40)
            }

            topBar
                .padding(.horizontal, 16)
                .padding(.top, 6)
        }
        .ignoresSafeArea(edges: .bottom)
        .onReceive(factTimer) { _ in rotateFact() }
        // 10-minute auto-prompt for restaurant rating after delivery — the
        // first tick lands at delivery time, then every minute we re-evaluate.
        .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { now in
            deliveryTick = now
            if tracking.shouldAutoPromptRestaurantRating(now: now) && !showRestaurantRating {
                showRestaurantRating = true
            }
        }
        // Restaurant rating — full-screen modal, dismissable, optional rating.
        .fullScreenCover(isPresented: $showRestaurantRating) {
            RestaurantRatingScreen(
                restaurantName: tracking.activeOrder?.restaurantName ?? "",
                accentGreen: accentGreen,
                darkGreen: darkGreen,
                surfaceTint: surfaceTint,
                initialRating: tracking.restaurantRating,
                onSubmit: { rating, _ in
                    tracking.restaurantRating = rating
                    showRestaurantRating = false
                },
                onSkip: { showRestaurantRating = false }
            )
            .environment(\.layoutDirection, lang.current.layoutDirection)
            .environment(\.locale, lang.current.locale)
        }
        // Help bottom sheet — quick triage menu (industry standard pattern).
        .sheet(isPresented: $showHelp) {
            HelpSheet(
                stage: stage,
                accentGreen: accentGreen,
                darkGreen: darkGreen,
                surfaceTint: surfaceTint,
                onCancelTap: {
                    showHelp = false
                    // Tiny delay so the first sheet fully dismisses before the second presents.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        showCancel = true
                    }
                },
                onLiveChatTap: {
                    showHelp = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        showLiveChat = true
                    }
                }
            )
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
            .presentationBackground(.white)
            .environment(\.layoutDirection, lang.current.layoutDirection)
            .environment(\.locale, lang.current.locale)
        }
        // Cancel-order flow — branches on stage (cancellable vs not).
        .sheet(isPresented: $showCancel) {
            CancelOrderSheet(
                stage: stage,
                accentGreen: accentGreen,
                darkGreen: darkGreen,
                surfaceTint: surfaceTint,
                onConfirmCancel: {
                    showCancel = false
                    cancelOutcome = .cancelled
                    // Brief delay so the toast can render before tracking is torn down.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        tracking.finish()
                        dismiss()
                    }
                },
                onContactSupport: {
                    showCancel = false
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        showLiveChat = true
                    }
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
            .presentationBackground(.white)
            .environment(\.layoutDirection, lang.current.layoutDirection)
            .environment(\.locale, lang.current.locale)
        }
        // Live chat sheet — wraps the LiveChatScreen in its own nav stack so
        // it has a title bar + close button when presented from tracking.
        .sheet(isPresented: $showLiveChat) {
            NavigationStack {
                EmbeddedLiveChatHost { showLiveChat = false }
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
            .environment(\.layoutDirection, lang.current.layoutDirection)
            .environment(\.locale, lang.current.locale)
        }
        // Lightweight success toast when the order is cancelled.
        .overlay(alignment: .top) {
            if cancelOutcome == .cancelled {
                cancelledToast
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.85), value: cancelOutcome)
    }

    private var cancelledToast: some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(darkGreen)
            Text(lang.tr("تم إلغاء الطلب", "Order cancelled"))
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.white, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .padding(.top, 60)
    }

    private var fullScreenMap: some View {
        DeliveryMap(
            progress: trackerProgress,
            stage: stage,
            accentGreen: accentGreen,
            darkGreen: darkGreen
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
    }

    // MARK: Top bar

    private var topBar: some View {
        HStack {
            // Just dismiss — never wipes the order, even when delivered. The
            // banner on Home stays so the user can come back to rate.
            TrackerGlassButton(systemName: "chevron.down") { dismiss() }
            Spacer()
            TrackerGlassButton(systemName: "questionmark") { showHelp = true }
            TrackerGlassButton(systemName: "square.and.arrow.up") { }
        }
    }

    // MARK: ETA card

    private var etaCard: some View {
        TrackingCard {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .top, spacing: 12) {
                    Text(stage.emoji)
                        .font(.thmanyah(size: 30))
                        .id(stage)
                        .transition(.scale.combined(with: .opacity))

                    VStack(alignment: .leading, spacing: 6) {
                        Text(stage.title)
                            .font(.thmanyah(size: 19, weight: .heavy))
                            .foregroundStyle(.black)
                            .id(stage)
                            .transition(.move(edge: .top).combined(with: .opacity))

                        HStack(spacing: 6) {
                            Image(systemName: "clock.fill")
                                .font(.thmanyah(size: 12))
                                .foregroundStyle(darkGreen)
                            if stage == .delivered {
                                Text(lang.tr("تم التسليم في الوقت ✓", "Delivered on time ✓"))
                                    .font(.thmanyah(size: 14, weight: .bold))
                                    .foregroundStyle(darkGreen)
                            } else {
                                Text(lang.tr("الوصول خلال ~", "Arriving in ~"))
                                    .font(.thmanyah(size: 14))
                                    .foregroundStyle(.secondary)
                                Text("\(etaMinutes)")
                                    .font(.thmanyah(size: 14, weight: .heavy))
                                    .foregroundStyle(darkGreen)
                                    .contentTransition(.numericText())
                                Text(lang.tr("دقيقة", "min"))
                                    .font(.thmanyah(size: 14))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer(minLength: 0)

                    if stage != .delivered {
                        Text(lang.tr("في الوقت", "On time"))
                            .font(.thmanyah(size: 11, weight: .heavy))
                            .foregroundStyle(darkGreen)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(surfaceTint, in: Capsule())
                    }
                }
                .clipped()

                StageProgressBar(currentStage: stage, accentGreen: accentGreen, darkGreen: darkGreen, surfaceTint: surfaceTint)
            }
        }
    }

    // MARK: Driver rating card (delivered state — primary CTA)

    /// Replaces the ETA card the moment the order is delivered. Driver rating
    /// becomes the hero on the sheet so the user encounters it immediately,
    /// without scrolling, while the moment of delivery is still fresh — the
    /// pattern Uber Eats / DoorDash / Talabat use to maximize rating capture.
    private var driverRatingCard: some View {
        DriverRatingHeroCard(
            driverName: lang.tr("محمد علي", "Mohamed Ali"),
            rating: tracking.driverRating,
            accentGreen: accentGreen,
            darkGreen: darkGreen,
            surfaceTint: surfaceTint,
            onRatingChanged: { value in
                withAnimation(.spring(response: 0.35, dampingFraction: 0.78)) {
                    tracking.driverRating = value
                }
            }
        )
    }

    /// Compact delivered summary — replaces the chatty driver/fun-fact cards
    /// after delivery so the rating card dominates the visual hierarchy.
    private var deliveredSummaryCard: some View {
        TrackingCard {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(surfaceTint)
                        .frame(width: 44, height: 44)
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 20, weight: .heavy))
                        .foregroundStyle(darkGreen)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(lang.tr("تم التسليم — بالهناء والشفاء!", "Delivered — bon appétit!"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(lang.tr(
                        "نتمنى وجبة لذيذة. لا تنس تقييم السائق.",
                        "Enjoy your meal. Don't forget to rate your driver."
                    ))
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Driver card

    private var driverCard: some View {
        TrackingCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(surfaceTint)
                        .frame(width: 52, height: 52)
                    Image(systemName: "person.fill")
                        .font(.thmanyah(size: 22, weight: .semibold))
                        .foregroundStyle(darkGreen)
                }
                .overlay {
                    Circle().stroke(accentGreen, lineWidth: 2)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text(lang.tr("محمد علي", "Mohamed Ali"))
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)

                    HStack(spacing: 6) {
                        Image(systemName: "scooter")
                            .font(.thmanyah(size: 10, weight: .bold))
                            .foregroundStyle(darkGreen)
                        Text("Yamaha PG1")
                            .font(.thmanyah(size: 11, weight: .semibold))
                            .foregroundStyle(.black)
                        Text("·")
                            .foregroundStyle(.secondary)
                        Text("QS-6961X")
                            .font(.thmanyah(size: 11, weight: .heavy))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1)
                            .background(Color(white: 0.93), in: RoundedRectangle(cornerRadius: 4))
                    }
                }

                Spacer(minLength: 0)

                callButton
            }
        }
    }

    private var callButton: some View {
        Button {
        } label: {
            Image(systemName: "phone.fill")
                .font(.thmanyah(size: 13, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 34, height: 34)
                .background(accentGreen.opacity(0.18), in: Circle())
        }
        .buttonStyle(.plain)
    }

    // MARK: Fun facts (rotating while waiting)

    private var funFactCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "lightbulb.fill")
                .font(.thmanyah(size: 16, weight: .semibold))
                .foregroundStyle(darkGreen)
                .frame(width: 40, height: 40)
                .background(surfaceTint, in: Circle())

            Text(facts[factIndex])
                .font(.thmanyah(size: 13.5, weight: .semibold))
                .foregroundStyle(.black)
                .id(factIndex)
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                ))
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(accentGreen.opacity(0.35), lineWidth: 1)
        }
        .clipped()
    }

    // MARK: Address

    private var addressCard: some View {
        TrackingCard {
            HStack(spacing: 12) {
                Image(systemName: order.address.iconName)
                    .font(.thmanyah(size: 16, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 40, height: 40)
                    .background(surfaceTint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.tr("التوصيل إلى", "Delivering to"))
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                    Text(order.address.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    if !order.address.subtitle.isEmpty {
                        Text(order.address.subtitle)
                            .font(.thmanyah(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: Order summary

    private var orderSummaryCard: some View {
        TrackingCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Image(systemName: "bag.fill")
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(darkGreen)
                    Text(lang.tr("ملخص طلبك", "Your order summary"))
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(.black)
                    Spacer()
                    Text(order.restaurantName)
                        .font(.thmanyah(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                VStack(spacing: 10) {
                    ForEach(order.items) { item in
                        HStack(spacing: 10) {
                            Text("×\(item.quantity)")
                                .font(.thmanyah(size: 13, weight: .heavy))
                                .foregroundStyle(darkGreen)
                                .frame(width: 34, height: 28)
                                .background(surfaceTint, in: RoundedRectangle(cornerRadius: 8))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.thmanyah(size: 14, weight: .heavy))
                                    .foregroundStyle(.black)
                                    .lineLimit(1)
                                if !item.options.isEmpty {
                                    Text(item.options)
                                        .font(.thmanyah(size: 11))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                            Text("\(item.lineTotal) دج")
                                .font(.thmanyah(size: 13, weight: .bold))
                                .foregroundStyle(.black)
                        }
                    }
                }

                Divider()

                HStack {
                    Text(lang.tr("الإجمالي", "Total"))
                    Spacer()
                    Text("\(order.total) دج")
                }
                .font(.thmanyah(size: 16, weight: .heavy))
                .foregroundStyle(.black)

                if order.savedAmount > 0 {
                    HStack(spacing: 6) {
                        Image(systemName: "sparkles")
                            .font(.thmanyah(size: 12, weight: .bold))
                        Text("وفّرت \(order.savedAmount) دج على هذا الطلب 🎉")
                    }
                    .font(.thmanyah(size: 12, weight: .heavy))
                    .foregroundStyle(darkGreen)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(surfaceTint, in: RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    // MARK: Payment

    private var paymentCard: some View {
        TrackingCard {
            HStack(spacing: 12) {
                Image(systemName: paymentIcon)
                    .font(.thmanyah(size: 15, weight: .semibold))
                    .foregroundStyle(paymentColor)
                    .frame(width: 40, height: 40)
                    .background(paymentColor.opacity(0.14), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(paymentTitle)
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(paymentSubtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(order.total) دج")
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
            }
        }
    }

    private var paymentIcon: String {
        if case .card = order.paymentMethod { return "creditcard.fill" }
        return "banknote.fill"
    }
    private var paymentColor: Color {
        if case .card = order.paymentMethod { return Color(red: 0.16, green: 0.35, blue: 0.86) }
        return darkGreen
    }
    private var paymentTitle: String {
        if case .card = order.paymentMethod { return lang.tr("بطاقة ائتمان", "Credit card") }
        return lang.tr("الدفع عند الاستلام", "Cash on delivery")
    }
    private var paymentSubtitle: String {
        if case .card(let last4) = order.paymentMethod { return "•••• \(last4)" }
        return lang.tr("ادفع نقداً للسائق عند الوصول", "Pay the driver in cash on arrival")
    }

    // MARK: Help

    private var helpCard: some View {
        Button { } label: {
            HStack(spacing: 12) {
                Image(systemName: "questionmark.bubble.fill")
                    .font(.thmanyah(size: 16, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 40, height: 40)
                    .background(surfaceTint, in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.tr("هل تحتاج مساعدة؟", "Need help?"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(lang.tr("فريق الدعم متاح 24/7", "Support team is available 24/7"))
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.thmanyah(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func rotateFact() {
        withAnimation(.easeInOut(duration: 0.45)) {
            factIndex = (factIndex + 1) % facts.count
        }
    }
}

// MARK: - Ongoing-order floating banner (persistent across tabs)

struct OngoingOrderBanner: View {
    @Environment(LanguageStore.self) private var lang

    let tracking: OrderTrackingStore
    var onTap: () -> Void
    /// Dismiss handler — only relevant once the order is delivered & in the
    /// review phase. Tapping the X removes the banner from Home permanently
    /// for this order.
    var onDismiss: () -> Void = {}

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    private var isReviewMode: Bool { tracking.stage == .delivered }

    var body: some View {
        if isReviewMode {
            reviewBanner
        } else {
            liveBanner
        }
    }

    /// Live tracking variant — same as before.
    private var liveBanner: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 10) {
                topRow
                progressRow
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    /// Delivered/review variant — encourages rating with a clear CTA and
    /// exposes an explicit dismiss control so the user can opt out.
    private var reviewBanner: some View {
        HStack(spacing: 12) {
            Button(action: onTap) {
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: [Color(red: 1.0, green: 0.78, blue: 0.0),
                                         Color(red: 1.0, green: 0.62, blue: 0.0)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 42, height: 42)
                        Image(systemName: "star.fill")
                            .font(.system(size: 18, weight: .heavy))
                            .foregroundStyle(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(lang.tr("قيّم تجربتك", "Rate your experience"))
                            .font(.thmanyah(size: 14, weight: .heavy))
                            .foregroundStyle(.black)
                            .lineLimit(1)
                        Text(tracking.activeOrder?.restaurantName
                             ?? lang.tr("ساعدنا بتقييم سريع", "Help us with a quick rating"))
                            .font(.thmanyah(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)

                    Text(lang.tr("قيّم الآن", "Rate now"))
                        .font(.thmanyah(size: 12, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(accentGreen, in: Capsule())
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundStyle(.secondary)
                    .frame(width: 28, height: 28)
                    .background(Color(white: 0.93), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.1), radius: 12, x: 0, y: 4)
    }

    private var topRow: some View {
        HStack(alignment: .center, spacing: 12) {
            ZStack {
                Circle()
                    .fill(accentGreen.opacity(0.18))
                    .frame(width: 42, height: 42)
                Text(tracking.stage.emoji)
                    .font(.thmanyah(size: 22))
                    .id(tracking.stage)
                    .transition(.scale.combined(with: .opacity))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(tracking.stage.title)
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                    .lineLimit(1)

                Text(stageMessage)
                    .font(.thmanyah(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            etaPill
        }
    }

    private var progressRow: some View {
        HStack(spacing: 10) {
            stageDots

            Spacer(minLength: 0)

            if tracking.stage != .delivered {
                HStack(spacing: 4) {
                    Image(systemName: "house.fill")
                        .font(.thmanyah(size: 9, weight: .bold))
                    Text("الوصول حوالي \(arrivalText)")
                        .font(.thmanyah(size: 11, weight: .semibold))
                }
                .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.thmanyah(size: 11, weight: .heavy))
                .foregroundStyle(Color(white: 0.65))
        }
    }

    private var etaPill: some View {
        Group {
            if tracking.stage == .delivered {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.thmanyah(size: 10))
                    Text(lang.tr("تم التسليم", "Delivered"))
                }
                .font(.thmanyah(size: 11, weight: .heavy))
                .foregroundStyle(darkGreen)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(accentGreen.opacity(0.22), in: Capsule())
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "clock.fill")
                        .font(.thmanyah(size: 10))
                    Text("بقي \(tracking.etaMinutes) د")
                        .contentTransition(.numericText())
                }
                .font(.thmanyah(size: 11, weight: .heavy))
                .foregroundStyle(darkGreen)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(accentGreen.opacity(0.22), in: Capsule())
            }
        }
    }

    private var stageDots: some View {
        HStack(spacing: 5) {
            ForEach(OrderStage.allCases, id: \.self) { st in
                Capsule()
                    .fill(st.rawValue <= tracking.stage.rawValue ? accentGreen : Color(white: 0.88))
                    .frame(width: st == tracking.stage ? 22 : 10, height: 4)
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: tracking.stage)
            }
        }
    }

    private var arrivalText: String {
        Self.timeFormatter.string(from: tracking.expectedArrivalAt)
    }

    private var stageMessage: String {
        switch tracking.stage {
        case .confirmed: return lang.tr("المطعم استلم طلبك ويستعد", "Restaurant received your order")
        case .preparing: return lang.tr("الطاهي يحضّر بحب 👨‍🍳", "Chef is cooking with love 👨‍🍳")
        case .onTheWay: return lang.tr("السائق يقترب من بابك 🛵", "Driver is approaching 🛵")
        case .delivered: return lang.tr("بالعافية ❤️", "Enjoy your meal ❤️")
        }
    }
}

// MARK: - Driver rating hero (delivered state)

/// Hero rating card shown the moment delivery completes. Stars are oversized
/// to clearly invite a tap, with a clear progressive disclosure — once the
/// user picks a rating, contextual prompts (compliment chips) appear without
/// taking focus away from the stars.
private struct DriverRatingHeroCard: View {
    @Environment(LanguageStore.self) private var lang

    let driverName: String
    let rating: Int
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color
    var onRatingChanged: (Int) -> Void

    @State private var hoverRating: Int = 0

    private var displayedRating: Int { hoverRating > 0 ? hoverRating : rating }

    private var headline: String {
        switch displayedRating {
        case 0: return lang.tr("كيف كان السائق؟", "How was your driver?")
        case 1: return lang.tr("نأسف لتجربتك 😞", "We're sorry it went badly 😞")
        case 2: return lang.tr("سنعمل على التحسين", "We'll work on it")
        case 3: return lang.tr("شكراً لتقييمك", "Thanks for the feedback")
        case 4: return lang.tr("ممتاز! 👍", "Great! 👍")
        default: return lang.tr("رائع! ⭐️", "Amazing! ⭐️")
        }
    }

    private var subline: String {
        if rating == 0 {
            return lang.tr(
                "اضغط على النجوم لمشاركة تجربتك مع السائق",
                "Tap the stars to share how the delivery went"
            )
        } else if rating >= 4 {
            return lang.tr(
                "نقدّر تقييمك — يصل مباشرة إلى السائق",
                "Thanks! Your rating goes straight to the driver"
            )
        } else {
            return lang.tr(
                "نحقق في كل تعليق ونتحدث مع السائق إذا لزم الأمر",
                "We review every comment and follow up with the driver if needed"
            )
        }
    }

    var body: some View {
        VStack(spacing: 18) {
            // Heading — minimal but unmistakable.
            VStack(spacing: 6) {
                Text(lang.tr("قيّم سائقك", "Rate your driver"))
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(surfaceTint, in: Capsule())
                Text(driverName)
                    .font(.thmanyah(size: 20, weight: .heavy))
                    .foregroundStyle(.black)
            }

            // Big stars — primary focal point. 44pt tap target each.
            HStack(spacing: 8) {
                ForEach(1...5, id: \.self) { value in
                    starButton(value)
                }
            }

            // Reactive copy that updates with the rating.
            VStack(spacing: 4) {
                Text(headline)
                    .font(.thmanyah(size: 16, weight: .heavy))
                    .foregroundStyle(.black)
                    .id(displayedRating == 0 ? "headline-0" : "headline-\(displayedRating)")
                    .transition(.opacity)
                Text(subline)
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Compliment chips appear only after a positive rating (4+).
            if rating >= 4 {
                complimentChips
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            // Subtle green stroke pulls the eye to this card.
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(accentGreen.opacity(0.55), lineWidth: 2)
        }
        .shadow(color: accentGreen.opacity(0.18), radius: 18, x: 0, y: 6)
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: rating)
    }

    private func starButton(_ value: Int) -> some View {
        let isLit = displayedRating >= value
        return Button {
            onRatingChanged(value)
        } label: {
            Image(systemName: isLit ? "star.fill" : "star")
                .font(.system(size: 34, weight: .heavy))
                .foregroundStyle(
                    isLit
                        ? AnyShapeStyle(LinearGradient(
                            colors: [Color(red: 1.0, green: 0.78, blue: 0.0),
                                     Color(red: 1.0, green: 0.62, blue: 0.0)],
                            startPoint: .top,
                            endPoint: .bottom
                        ))
                        : AnyShapeStyle(Color(white: 0.82))
                )
                .frame(width: 44, height: 44)
                .scaleEffect(isLit ? 1.0 : 0.92)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var complimentChips: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("أرسل تقديراً (اختياري)", "Send a compliment (optional)"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            FlowChipRow2(items: ComplimentTag.allCases) { tag in
                tag.title(lang)
            }
        }
        .padding(.top, 4)
    }
}

private enum ComplimentTag: String, CaseIterable, Hashable {
    case onTime, polite, careful, safeRide

    func title(_ lang: LanguageStore) -> String {
        switch self {
        case .onTime:   return lang.tr("في الوقت ⏱", "On time ⏱")
        case .polite:   return lang.tr("مهذب 🙌", "Polite 🙌")
        case .careful:  return lang.tr("اهتم بالطعام 🍽", "Cared for the food 🍽")
        case .safeRide: return lang.tr("قيادة آمنة 🛵", "Safe ride 🛵")
        }
    }
}

/// Compliment chips with toggle-able selection (local-only).
private struct FlowChipRow2<Item: Hashable>: View {
    let items: [Item]
    let title: (Item) -> String
    @State private var selected: Set<Item> = []

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isSelected = selected.contains(item)
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        if isSelected { selected.remove(item) } else { selected.insert(item) }
                    }
                } label: {
                    Text(title(item))
                        .font(.thmanyah(size: 13, weight: .heavy))
                        .foregroundStyle(isSelected ? darkGreen : .black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            isSelected ? accentGreen : Color(white: 0.96),
                            in: Capsule()
                        )
                        .overlay {
                            Capsule().stroke(
                                isSelected ? darkGreen : Color.black.opacity(0.06),
                                lineWidth: 1
                            )
                        }
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Minimal flow layout (mirrors the one used in EmailSupportScreen but local).
private struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var rowHeight: CGFloat = 0
        var total: CGFloat = 0
        var x: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > maxWidth {
                total += rowHeight + spacing
                x = 0
                rowHeight = 0
            }
            x += sz.width + spacing
            rowHeight = max(rowHeight, sz.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: total + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0
        for s in subviews {
            let sz = s.sizeThatFits(.unspecified)
            if x + sz.width > bounds.maxX {
                y += rowHeight + spacing
                x = bounds.minX
                rowHeight = 0
            }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(sz))
            x += sz.width + spacing
            rowHeight = max(rowHeight, sz.height)
        }
    }
}

// MARK: - Restaurant rating full-screen modal

/// Auto-presented 10 minutes after delivery (or when the user taps the
/// review-banner on Home). Fully dismissable via the X button — user can
/// leave without rating, which never re-presents the modal automatically.
struct RestaurantRatingScreen: View {
    @Environment(LanguageStore.self) private var lang

    let restaurantName: String
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color
    let initialRating: Int
    var onSubmit: (Int, String) -> Void
    var onSkip: () -> Void

    @State private var rating: Int
    @State private var feedback: String = ""
    @State private var tags: Set<RestaurantTag> = []
    @FocusState private var feedbackFocused: Bool

    init(
        restaurantName: String,
        accentGreen: Color,
        darkGreen: Color,
        surfaceTint: Color,
        initialRating: Int,
        onSubmit: @escaping (Int, String) -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.restaurantName = restaurantName
        self.accentGreen = accentGreen
        self.darkGreen = darkGreen
        self.surfaceTint = surfaceTint
        self.initialRating = initialRating
        self.onSubmit = onSubmit
        self.onSkip = onSkip
        _rating = State(initialValue: initialRating)
    }

    private var headline: String {
        switch rating {
        case 0:  return lang.tr("كيف كانت وجبتك؟", "How was your meal?")
        case 1:  return lang.tr("نأسف لذلك 😞", "Sorry it didn't go well 😞")
        case 2:  return lang.tr("شكراً للملاحظة", "Thanks for the feedback")
        case 3:  return lang.tr("جيد — يمكن التحسين", "Decent — room to improve")
        case 4:  return lang.tr("ممتاز! 👍", "Great choice! 👍")
        default: return lang.tr("لذيذ جداً! ⭐️", "Delicious! ⭐️")
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(white: 0.965).ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 20) {
                    closeBar
                    heroBlock
                    starsBlock
                    if rating > 0 {
                        tagsBlock
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                        feedbackBlock
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    Spacer(minLength: 8)
                    submitBar
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 32)
                .animation(.spring(response: 0.4, dampingFraction: 0.8), value: rating)
            }
            .scrollDismissesKeyboard(.interactively)
        }
    }

    private var closeBar: some View {
        HStack {
            Button(action: onSkip) {
                Image(systemName: "xmark")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(width: 36, height: 36)
                    .background(Color(white: 0.92), in: Circle())
            }
            .buttonStyle(.plain)
            Spacer()
            Button(action: onSkip) {
                Text(lang.tr("لاحقاً", "Later"))
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 4)
    }

    private var heroBlock: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(LinearGradient(
                        colors: [accentGreen.opacity(0.25), surfaceTint],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    .frame(width: 96, height: 96)
                Image(systemName: "fork.knife")
                    .font(.system(size: 42, weight: .heavy))
                    .foregroundStyle(darkGreen)
            }
            Text(lang.tr("قيّم المطعم", "Rate the restaurant"))
                .font(.thmanyah(size: 14, weight: .heavy))
                .foregroundStyle(darkGreen)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(surfaceTint, in: Capsule())
            Text(restaurantName)
                .font(.thmanyah(size: 22, weight: .heavy))
                .foregroundStyle(.black)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 6)
    }

    private var starsBlock: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { value in
                    Button {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                            rating = value
                        }
                    } label: {
                        Image(systemName: rating >= value ? "star.fill" : "star")
                            .font(.system(size: 40, weight: .heavy))
                            .foregroundStyle(
                                rating >= value
                                    ? AnyShapeStyle(LinearGradient(
                                        colors: [Color(red: 1.0, green: 0.78, blue: 0.0),
                                                 Color(red: 1.0, green: 0.62, blue: 0.0)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ))
                                    : AnyShapeStyle(Color(white: 0.82))
                            )
                            .frame(width: 48, height: 48)
                    }
                    .buttonStyle(.plain)
                }
            }
            Text(headline)
                .font(.thmanyah(size: 17, weight: .heavy))
                .foregroundStyle(.black)
                .id(rating)
                .transition(.opacity)
        }
    }

    private var tagsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.tr("ما الذي أعجبك أو يحتاج تحسيناً؟", "What stood out? (optional)"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            FlowLayout(spacing: 8) {
                ForEach(RestaurantTag.allCases(forPositive: rating >= 3), id: \.self) { tag in
                    tagChip(tag)
                }
            }
        }
    }

    private func tagChip(_ tag: RestaurantTag) -> some View {
        let selected = tags.contains(tag)
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                if selected { tags.remove(tag) } else { tags.insert(tag) }
            }
        } label: {
            Text(tag.title(lang))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(selected ? darkGreen : .black)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(selected ? accentGreen : Color.white, in: Capsule())
                .overlay {
                    Capsule().stroke(
                        selected ? darkGreen : Color.black.opacity(0.08),
                        lineWidth: 1
                    )
                }
        }
        .buttonStyle(.plain)
    }

    private var feedbackBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("شارك تجربتك (اختياري)", "Share more (optional)"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            ZStack(alignment: .topLeading) {
                if feedback.isEmpty {
                    Text(lang.tr("ما الذي يمكن للمطعم تحسينه؟", "What could the restaurant improve?"))
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)
                }
                TextEditor(text: $feedback)
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(.black)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .frame(minHeight: 110)
                    .focused($feedbackFocused)
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
    }

    private var submitBar: some View {
        VStack(spacing: 8) {
            Button {
                onSubmit(rating, feedback)
            } label: {
                Text(rating > 0
                    ? lang.tr("إرسال التقييم", "Submit rating")
                    : lang.tr("تخطي", "Skip")
                )
                .font(.thmanyah(size: 16, weight: .heavy))
                .foregroundStyle(rating > 0 ? darkGreen : .secondary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(
                    rating > 0 ? accentGreen : Color(white: 0.92),
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                )
            }
            .buttonStyle(.plain)

            if rating > 0 {
                Button(action: onSkip) {
                    Text(lang.tr("ربما لاحقاً", "Maybe later"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private enum RestaurantTag: String, CaseIterable, Hashable {
    case taste, portion, packaging, temperature, value, presentation, slow, missing

    func title(_ lang: LanguageStore) -> String {
        switch self {
        case .taste:        return lang.tr("الطعم 😋", "Taste 😋")
        case .portion:      return lang.tr("الحصة 🥘", "Portion 🥘")
        case .packaging:    return lang.tr("التغليف 📦", "Packaging 📦")
        case .temperature:  return lang.tr("الحرارة 🌡", "Temperature 🌡")
        case .value:        return lang.tr("القيمة مقابل السعر 💵", "Value 💵")
        case .presentation: return lang.tr("التقديم 🎨", "Presentation 🎨")
        case .slow:         return lang.tr("بطء التحضير ⏳", "Slow prep ⏳")
        case .missing:      return lang.tr("صنف مفقود 🤔", "Missing item 🤔")
        }
    }

    /// Show different tag sets based on rating sentiment — DoorDash pattern.
    static func allCases(forPositive positive: Bool) -> [RestaurantTag] {
        positive
            ? [.taste, .portion, .packaging, .temperature, .value, .presentation]
            : [.taste, .temperature, .packaging, .slow, .missing, .value]
    }
}

// MARK: - Card shell

private struct TrackingCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Glass nav

private struct TrackerGlassButton: View {
    let systemName: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.thmanyah(size: 14, weight: .heavy))
                .foregroundStyle(.black)
                .frame(width: 38, height: 38)
        }
        .glassEffect(.regular.interactive(), in: .circle)
    }
}

// MARK: - Stage progress bar

private struct StageProgressBar: View {
    let currentStage: OrderStage
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color

    var body: some View {
        HStack(spacing: 0) {
            ForEach(OrderStage.allCases, id: \.self) { stage in
                StageDot(
                    stage: stage,
                    current: currentStage,
                    accentGreen: accentGreen,
                    darkGreen: darkGreen,
                    surfaceTint: surfaceTint
                )
                if stage != .delivered {
                    Rectangle()
                        .fill(stage.rawValue < currentStage.rawValue ? accentGreen : Color(white: 0.9))
                        .frame(height: 3)
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 18)
                }
            }
        }
    }
}

private struct StageDot: View {
    let stage: OrderStage
    let current: OrderStage
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color

    @State private var pulse: CGFloat = 1.0

    private var isPast: Bool { stage.rawValue < current.rawValue }
    private var isCurrent: Bool { stage == current }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                if isCurrent {
                    Circle()
                        .stroke(accentGreen, lineWidth: 2)
                        .frame(width: 40, height: 40)
                        .scaleEffect(pulse)
                        .opacity(2.0 - pulse)
                }

                Circle()
                    .fill(isPast || isCurrent ? accentGreen : Color(white: 0.92))
                    .frame(width: 30, height: 30)

                Image(systemName: isPast ? "checkmark" : stage.iconName)
                    .font(.thmanyah(size: 12, weight: .heavy))
                    .foregroundStyle(isPast || isCurrent ? darkGreen : Color(white: 0.55))
            }
            .onAppear {
                guard isCurrent else { return }
                withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                    pulse = 1.4
                }
            }
            .frame(height: 40)

            Text(stage.shortLabel)
                .font(.thmanyah(size: 10, weight: .heavy))
                .foregroundStyle(isPast || isCurrent ? darkGreen : Color(white: 0.55))
                .lineLimit(1)
        }
        .frame(width: 56)
    }
}

// MARK: - Stylized delivery map

private struct DeliveryMap: View {
    @Environment(LanguageStore.self) private var lang

    let progress: CGFloat
    let stage: OrderStage
    let accentGreen: Color
    let darkGreen: Color

    // Real-world coordinates around Pantai Cenang, Langkawi.
    private let restaurant = CLLocationCoordinate2D(latitude: 6.2920, longitude: 99.7270)
    private let home = CLLocationCoordinate2D(latitude: 6.3175, longitude: 99.7350)

    @State private var camera: MapCameraPosition = .automatic

    private var driver: CLLocationCoordinate2D {
        let t = max(0, min(1, Double(progress)))
        return CLLocationCoordinate2D(
            latitude: restaurant.latitude + (home.latitude - restaurant.latitude) * t,
            longitude: restaurant.longitude + (home.longitude - restaurant.longitude) * t
        )
    }

    var body: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom, .rotate]) {
            // Route line restaurant → driver → home
            MapPolyline(coordinates: [restaurant, driver, home])
                .stroke(accentGreen, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))

            Annotation(lang.tr("المطعم", "Restaurant"), coordinate: restaurant) {
                pinMarker(systemName: "fork.knife", fill: Color(red: 0.96, green: 0.45, blue: 0.0))
            }

            Annotation(lang.tr("المنزل", "Home"), coordinate: home) {
                pinMarker(systemName: "house.fill", fill: darkGreen)
            }

            if stage != .delivered {
                Annotation(lang.tr("السائق", "Driver"), coordinate: driver) {
                    DriverMapMarker(accentGreen: accentGreen, darkGreen: darkGreen)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        .mapControlVisibility(.hidden)
        .overlay(alignment: .topLeading) {
            stageBadge.padding(12)
        }
        .onAppear { fitCamera() }
        .onChange(of: progress) { _, _ in fitCamera() }
    }

    private func fitCamera() {
        let focus = stage == .delivered ? home : driver
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(
                latitude: (focus.latitude + home.latitude) / 2,
                longitude: (focus.longitude + home.longitude) / 2
            ),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
        withAnimation(.easeInOut(duration: 0.9)) {
            camera = .region(region)
        }
    }

    private func pinMarker(systemName: String, fill: Color) -> some View {
        ZStack {
            Circle()
                .fill(fill)
                .frame(width: 38, height: 38)
                .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            Image(systemName: systemName)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(.white)
        }
        .overlay(alignment: .bottom) {
            Triangle()
                .fill(fill)
                .frame(width: 12, height: 8)
                .offset(y: 6)
        }
    }

    private var stageBadge: some View {
        HStack(spacing: 6) {
            Circle().fill(accentGreen).frame(width: 8, height: 8)
                .overlay { Circle().stroke(darkGreen.opacity(0.4), lineWidth: 1) }
            Text(lang.tr("متابعة مباشرة", "Live tracking"))
                .font(.thmanyah(size: 11, weight: .heavy))
                .foregroundStyle(darkGreen)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.white.opacity(0.92), in: Capsule())
        .overlay {
            Capsule().stroke(accentGreen.opacity(0.35), lineWidth: 1)
        }
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.closeSubpath()
        return p
    }
}

private struct DriverMapMarker: View {
    let accentGreen: Color
    let darkGreen: Color

    @State private var halo: CGFloat = 1.0

    var body: some View {
        ZStack {
            Circle()
                .fill(accentGreen.opacity(0.28))
                .frame(width: 56, height: 56)
                .scaleEffect(halo)

            Circle()
                .fill(.white)
                .frame(width: 42, height: 42)
                .shadow(color: .black.opacity(0.2), radius: 6, y: 2)
            Image(systemName: "scooter")
                .font(.system(size: 18, weight: .heavy))
                .foregroundStyle(darkGreen)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                halo = 1.25
            }
        }
    }
}

// MARK: - Draggable bottom sheet (always visible, 3 detents)

private struct DraggableSheet<Content: View>: View {
    @ViewBuilder var content: () -> Content

    enum Detent: CaseIterable {
        case small, medium, large
    }

    @State private var detent: Detent = .medium
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            let topSafe = proxy.safeAreaInsets.top

            let smallY = max(0, height - 230)
            let mediumY = height * 0.42
            let largeY = max(70, topSafe + 12)

            let baseY: CGFloat = {
                switch detent {
                case .small: return smallY
                case .medium: return mediumY
                case .large: return largeY
                }
            }()

            let currentY = max(largeY, min(smallY, baseY + dragOffset))

            VStack(spacing: 0) {
                grabArea
                ScrollView(.vertical, showsIndicators: false) {
                    content()
                }
                .scrollDisabled(true)
            }
            .frame(maxWidth: .infinity, alignment: .top)
            .frame(height: height + 60, alignment: .top)
            .background(
                UnevenRoundedRectangle(
                    cornerRadii: .init(topLeading: 24, topTrailing: 24),
                    style: .continuous
                )
                .fill(.white)
                .shadow(color: .black.opacity(0.12), radius: 18, x: 0, y: -4)
            )
            .contentShape(.rect)
            .offset(y: currentY)
            .gesture(
                DragGesture()
                    .onChanged { value in
                        dragOffset = value.translation.height
                    }
                    .onEnded { value in
                        let predictedEnd = baseY + value.predictedEndTranslation.height
                        let newDetent = nearestDetent(
                            endY: predictedEnd,
                            small: smallY,
                            medium: mediumY,
                            large: largeY
                        )
                        withAnimation(.spring(response: 0.42, dampingFraction: 0.86)) {
                            detent = newDetent
                            dragOffset = 0
                        }
                    }
            )
        }
    }

    private var grabArea: some View {
        Color.clear
            .frame(height: 30)
            .overlay {
                Capsule()
                    .fill(Color(white: 0.85))
                    .frame(width: 42, height: 5)
            }
            .contentShape(.rect)
    }

    private func nearestDetent(endY: CGFloat, small: CGFloat, medium: CGFloat, large: CGFloat) -> Detent {
        let distances: [(Detent, CGFloat)] = [
            (.small, abs(endY - small)),
            (.medium, abs(endY - medium)),
            (.large, abs(endY - large))
        ]
        return distances.min(by: { $0.1 < $1.1 })!.0
    }
}

// MARK: - Live chat sheet host

/// Thin wrapper that adds a close button to LiveChatScreen so it presents
/// nicely as a sheet from the order tracking flow.
struct EmbeddedLiveChatHost: View {
    @Environment(LanguageStore.self) private var lang
    var onClose: () -> Void

    var body: some View {
        LiveChatScreen()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("إغلاق", "Close"), action: onClose)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(Color(red: 0.086, green: 0.345, blue: 0.0))
                }
            }
    }
}

// MARK: - Cancel/help support types

enum CancelOutcome: Hashable {
    case cancelled
}

extension OrderStage {
    /// Cancellation policy aligned with industry standards (Uber Eats, Talabat, DoorDash):
    /// once the kitchen starts cooking, the food is committed and self-cancel is disabled.
    var isCancellable: Bool { self == .confirmed }
}

// MARK: - Help sheet (triage menu)

private struct HelpSheet: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss

    let stage: OrderStage
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color
    var onCancelTap: () -> Void
    var onLiveChatTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 12) {
                    actionCard(
                        icon: "xmark.circle.fill",
                        iconTint: stage.isCancellable
                            ? Color(red: 0.86, green: 0.16, blue: 0.16)
                            : Color(white: 0.45),
                        title: lang.tr("إلغاء الطلب", "Cancel order"),
                        subtitle: stage.isCancellable
                            ? lang.tr("متاح الآن — لم يبدأ التحضير بعد", "Available now — kitchen hasn't started yet")
                            : lang.tr("لم يعد متاحاً — راجع التفاصيل", "No longer available — see details"),
                        action: onCancelTap
                    )

                    actionCard(
                        icon: "headphones",
                        iconTint: Color(red: 0.16, green: 0.55, blue: 0.95),
                        title: lang.tr("دردشة مباشرة مع الدعم", "Live chat with support"),
                        subtitle: lang.tr("متاح 24/7 — رد خلال دقيقتين", "Available 24/7 — replies in ~2 min"),
                        action: onLiveChatTap
                    )

                    actionCard(
                        icon: "exclamationmark.bubble.fill",
                        iconTint: Color(red: 0.96, green: 0.62, blue: 0.18),
                        title: lang.tr("الإبلاغ عن مشكلة بالطلب", "Report a problem with my order"),
                        subtitle: lang.tr("نقص في المحتوى أو خطأ في التوصيل", "Missing items or wrong delivery"),
                        action: { dismiss() }
                    )

                    actionCard(
                        icon: "questionmark.bubble.fill",
                        iconTint: darkGreen,
                        title: lang.tr("الأسئلة الشائعة", "FAQ"),
                        subtitle: lang.tr("إجابات سريعة على الأسئلة الشائعة", "Quick answers to common questions"),
                        action: { dismiss() }
                    )
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(lang.tr("هل تحتاج مساعدة؟", "Need help?"))
                .font(.thmanyah(size: 22, weight: .heavy))
                .foregroundStyle(.black)
            Text(lang.tr("اختر ما تحتاجه — نحن هنا", "Pick what you need — we're here"))
                .font(.thmanyah(size: 13))
                .foregroundStyle(.secondary)
        }
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func actionCard(
        icon: String,
        iconTint: Color,
        title: String,
        subtitle: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(iconTint, in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.thmanyah(size: 16, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.03), radius: 4, y: 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cancel order sheet (branches on stage)

private struct CancelOrderSheet: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss

    let stage: OrderStage
    let accentGreen: Color
    let darkGreen: Color
    let surfaceTint: Color
    var onConfirmCancel: () -> Void
    var onContactSupport: () -> Void

    @State private var selectedReason: CancelReason?

    var body: some View {
        Group {
            if stage.isCancellable {
                cancellableLayout
            } else {
                lockedLayout
            }
        }
    }

    // MARK: Cancellable (stage == .confirmed)

    private var cancellableLayout: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    heroIcon(
                        symbol: "xmark.circle.fill",
                        background: Color(red: 0.86, green: 0.16, blue: 0.16).opacity(0.15),
                        tint: Color(red: 0.86, green: 0.16, blue: 0.16)
                    )

                    VStack(spacing: 8) {
                        Text(lang.tr("هل تريد إلغاء الطلب؟", "Cancel your order?"))
                            .font(.thmanyah(size: 22, weight: .heavy))
                            .foregroundStyle(.black)
                            .multilineTextAlignment(.center)
                        Text(lang.tr(
                            "المطعم لم يبدأ التحضير بعد — يمكنك الإلغاء مجاناً وسيتم استرداد المبلغ خلال 1–3 أيام عمل.",
                            "The restaurant hasn't started cooking — you can cancel for free, and any payment will be refunded within 1–3 business days."
                        ))
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 16)

                    reasonPicker

                    Spacer(minLength: 8)
                }
                .padding(.top, 16)
                .padding(.bottom, 24)
            }

            cancellableActionBar
        }
    }

    private var reasonPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.tr("لماذا تريد الإلغاء؟ (اختياري)", "Why are you cancelling? (optional)"))
                .font(.thmanyah(size: 13, weight: .heavy))
                .foregroundStyle(.secondary)

            VStack(spacing: 8) {
                ForEach(CancelReason.allCases, id: \.self) { reason in
                    reasonRow(reason)
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func reasonRow(_ reason: CancelReason) -> some View {
        let isSelected = selectedReason == reason
        return Button {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedReason = isSelected ? nil : reason
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: reason.icon)
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(isSelected ? darkGreen : .secondary)
                    .frame(width: 32, height: 32)
                    .background(
                        (isSelected ? surfaceTint : Color(white: 0.96)),
                        in: Circle()
                    )

                Text(reason.title(lang))
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity, alignment: .leading)

                ZStack {
                    Circle()
                        .stroke(isSelected ? darkGreen : Color(white: 0.85), lineWidth: 1.6)
                        .frame(width: 22, height: 22)
                    if isSelected {
                        Circle()
                            .fill(darkGreen)
                            .frame(width: 12, height: 12)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                isSelected ? surfaceTint.opacity(0.5) : Color.white,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? darkGreen : Color.black.opacity(0.06), lineWidth: 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var cancellableActionBar: some View {
        VStack(spacing: 10) {
            Button(action: onConfirmCancel) {
                Text(lang.tr("نعم، ألغِ طلبي", "Yes, cancel my order"))
                    .font(.thmanyah(size: 16, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(
                        Color(red: 0.86, green: 0.16, blue: 0.16),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
            }
            .buttonStyle(.plain)

            Button { dismiss() } label: {
                Text(lang.tr("عودة — احتفظ بالطلب", "Go back — keep my order"))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(darkGreen)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(surfaceTint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .padding(.top, 8)
        .background(
            Rectangle()
                .fill(.white)
                .shadow(color: .black.opacity(0.04), radius: 8, y: -4)
        )
    }

    // MARK: Locked (preparing / on the way / delivered)

    private var lockedLayout: some View {
        let copy = LockedCopy.for(stage: stage, lang: lang)

        return VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 18) {
                    heroIcon(
                        symbol: copy.symbol,
                        background: surfaceTint,
                        tint: darkGreen
                    )

                    VStack(spacing: 10) {
                        Text(copy.title)
                            .font(.thmanyah(size: 22, weight: .heavy))
                            .foregroundStyle(.black)
                            .multilineTextAlignment(.center)
                        Text(copy.message)
                            .font(.thmanyah(size: 14))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 8)
                    }
                    .padding(.horizontal, 20)

                    reassuranceCard

                    Spacer(minLength: 8)
                }
                .padding(.top, 18)
                .padding(.bottom, 24)
            }

            lockedActionBar
        }
    }

    private var reassuranceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            reassuranceRow(
                icon: "checkmark.shield.fill",
                tint: darkGreen,
                title: lang.tr("ضمان الطلب", "Order guarantee"),
                body: lang.tr(
                    "إذا حدث أي خطأ — طبق ناقص، تأخير كبير، أو مشكلة في الجودة — فريق الدعم سيعوّضك بالكامل.",
                    "If anything goes wrong — missing item, big delay, or quality issue — our support team will make it right."
                )
            )

            Divider().overlay(Color.black.opacity(0.05))

            reassuranceRow(
                icon: "clock.badge.checkmark.fill",
                tint: Color(red: 0.16, green: 0.55, blue: 0.95),
                title: lang.tr("وصول سريع", "Fast arrival"),
                body: lang.tr(
                    "معظم الطلبات تصل خلال 25–35 دقيقة من لحظة التأكيد.",
                    "Most orders arrive 25–35 minutes after confirmation."
                )
            )
        }
        .padding(16)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        }
        .padding(.horizontal, 16)
    }

    private func reassuranceRow(icon: String, tint: Color, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(tint)
                .frame(width: 32, height: 32)
                .background(tint.opacity(0.12), in: Circle())

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                Text(body)
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var lockedActionBar: some View {
        VStack(spacing: 10) {
            Button {
                onContactSupport()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "headphones")
                        .font(.system(size: 15, weight: .heavy))
                    Text(lang.tr("تواصل مع الدعم", "Contact support"))
                        .font(.thmanyah(size: 16, weight: .heavy))
                }
                .foregroundStyle(darkGreen)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(accentGreen, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            Button { dismiss() } label: {
                Text(lang.tr("حسناً، فهمت", "Got it"))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
                    .background(Color(white: 0.96), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 16)
        .padding(.top, 8)
        .background(
            Rectangle()
                .fill(.white)
                .shadow(color: .black.opacity(0.04), radius: 8, y: -4)
        )
    }

    // MARK: Shared bits

    private func heroIcon(symbol: String, background: Color, tint: Color) -> some View {
        ZStack {
            Circle()
                .fill(background)
                .frame(width: 96, height: 96)
            Image(systemName: symbol)
                .font(.system(size: 40, weight: .heavy))
                .foregroundStyle(tint)
        }
    }
}

// MARK: - Cancel reasons + locked copy

private enum CancelReason: CaseIterable, Hashable {
    case wrongAddress, changedMind, longWait, wrongItems, other

    var icon: String {
        switch self {
        case .wrongAddress: return "mappin.slash"
        case .changedMind:  return "arrow.uturn.backward"
        case .longWait:     return "clock.fill"
        case .wrongItems:   return "exclamationmark.bubble.fill"
        case .other:        return "ellipsis.circle.fill"
        }
    }

    func title(_ lang: LanguageStore) -> String {
        switch self {
        case .wrongAddress: return lang.tr("عنوان التوصيل خاطئ", "Wrong delivery address")
        case .changedMind:  return lang.tr("غيّرت رأيي", "Changed my mind")
        case .longWait:     return lang.tr("وقت الانتظار طويل", "Wait time is too long")
        case .wrongItems:   return lang.tr("اخترت أصنافاً خاطئة", "Picked the wrong items")
        case .other:        return lang.tr("سبب آخر", "Other reason")
        }
    }
}

private struct LockedCopy {
    let symbol: String
    let title: String
    let message: String

    static func `for`(stage: OrderStage, lang: LanguageStore) -> LockedCopy {
        switch stage {
        case .confirmed:
            // Shouldn't reach here (cancellable), but provide a safe default.
            return LockedCopy(
                symbol: "checkmark.seal.fill",
                title: lang.tr("لا حاجة للإلغاء", "Nothing to cancel"),
                message: lang.tr("يبدو أن طلبك لم يبدأ بعد.", "Looks like your order hasn't progressed yet.")
            )
        case .preparing:
            return LockedCopy(
                symbol: "fork.knife.circle.fill",
                title: lang.tr("الطعام يُحضَّر الآن 👨‍🍳", "The food is cooking now 👨‍🍳"),
                message: lang.tr(
                    "المطعم بدأ تحضير وجبتك ولا يمكن إلغاء الطلب حفاظاً على جهد الطاهي وتجنباً للإهدار. إذا كان هناك أي خطأ، فريق الدعم جاهز لمساعدتك على مدار الساعة.",
                    "The kitchen has already started cooking your meal. To respect the chef's work and avoid food waste, the order can no longer be cancelled. If something's wrong, our support team is here 24/7 to make it right."
                )
            )
        case .onTheWay:
            return LockedCopy(
                symbol: "scooter",
                title: lang.tr("السائق في طريقه إليك 🛵", "Your driver is on the way 🛵"),
                message: lang.tr(
                    "طلبك خرج من المطعم بالفعل ومعك خلال دقائق — الإلغاء لم يعد ممكناً في هذه المرحلة. إن واجهت أي مشكلة عند التسليم، فريق الدعم سيتولى الأمر فوراً.",
                    "Your order has already left the restaurant and is arriving in minutes — cancellation isn't possible at this stage. If anything goes wrong on delivery, our support team will handle it instantly."
                )
            )
        case .delivered:
            return LockedCopy(
                symbol: "checkmark.seal.fill",
                title: lang.tr("الطلب وصل بالفعل ✓", "Your order has been delivered ✓"),
                message: lang.tr(
                    "هذا الطلب اكتمل بالفعل. لو كان هناك أي مشكلة معه، تواصل مع فريق الدعم وسنعالج الأمر فوراً.",
                    "This order is already complete. If there was anything wrong with it, contact support and we'll resolve it right away."
                )
            )
        }
    }
}

// MARK: - Preview

#Preview {
    let store = OrderTrackingStore()
    store.start(PlacedOrder(
        items: [
            CartItem(name: "Lucien Mushroom Melt Burger", imageName: "MenuItem2", unitPrice: 1060, quantity: 1, options: tr("ودجز البطاطس · ماء", "Potato Wedges · Water")),
            CartItem(name: "Crispy Cucumber Chicken Burger", imageName: "MenuItem1", unitPrice: 890, quantity: 2, options: "Classic Fries · Coca-Cola")
        ],
        address: .defaultHome,
        subtotal: 2840,
        deliveryFee: 250,
        discount: 100,
        tip: 50,
        savedAmount: 100,
        paymentMethod: .card(last4: "4196"),
        restaurantName: "Avenger Burger — Jalan Pantai Chenang"
    ))
    return OrderTrackingView().environment(store)
}
