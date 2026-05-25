import SwiftUI

// MARK: - Checkout screen

struct CheckoutView: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(CartStore.self) private var cart
    @Environment(OrderTrackingStore.self) private var tracking
    @Environment(\.dismiss) private var dismiss

    @State private var selectedAddress: SavedAddress = .defaultHome
    @State private var floorUnit: String = ""
    @State private var deliveryNote: String = ""
    @State private var promoCode: String = ""
    @State private var appliedPromo: PromoOffer?
    @State private var paymentMethod: PaymentMethod = .cashOnDelivery
    @State private var showAddressSheet = false
    @State private var showAddOnSheet = false
    @State private var showPromoSheet = false
    @State private var showAddCardSheet = false
    @State private var showConfirmation = false
    @FocusState private var promoFocused: Bool
    @FocusState private var noteFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)
    private let baseDeliveryFee = 250

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 14) {
                deliverySection
                orderSummarySection
                promoSection
                paymentSection
                breakdownSection
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 28)
        }
        .background(Color(white: 0.965))
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) { bottomBar }
        .navigationTitle(lang.tr("إتمام الطلب", "Place Order"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.white, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $showPromoSheet) {
            PromoBrowserSheet(
                applied: $appliedPromo,
                offers: PromoOffer.sample,
                accentGreen: accentGreen,
                darkGreen: darkGreen
            )
        }
        .sheet(isPresented: $showAddCardSheet) {
            AddCardSheet(accentGreen: accentGreen, darkGreen: darkGreen) { last4 in
                paymentMethod = .card(last4: last4)
                showAddCardSheet = false
            }
        }
        .sheet(isPresented: $showAddressSheet) {
            SavedAddressSheet(
                selected: $selectedAddress,
                accentGreen: accentGreen,
                darkGreen: darkGreen
            )
        }
        .sheet(isPresented: $showAddOnSheet) {
            AddOnSheet(accentGreen: accentGreen, darkGreen: darkGreen)
        }
        .overlay {
            if showConfirmation {
                ConfirmationOverlay(
                    total: total,
                    accentGreen: accentGreen,
                    darkGreen: darkGreen
                ) {
                    showConfirmation = false
                    dismiss()
                }
                .transition(.opacity.combined(with: .scale))
            }
        }
    }

    // MARK: Delivery

    private var deliverySection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    showAddressSheet = true
                } label: {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: selectedAddress.iconName)
                            .font(.thmanyah(size: 16, weight: .semibold))
                            .foregroundStyle(darkGreen)
                            .frame(width: 36, height: 36)
                            .background(surfaceTint, in: Circle())

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(lang.tr("التوصيل إلى", "Delivering to"))
                                    .font(.thmanyah(size: 13))
                                    .foregroundStyle(.secondary)
                                Text(lang.tr("تغيير", "Change"))
                                    .font(.thmanyah(size: 11, weight: .bold))
                                    .foregroundStyle(darkGreen)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(surfaceTint, in: Capsule())
                            }
                            Text(selectedAddress.title)
                                .font(.thmanyah(size: 16, weight: .bold))
                                .foregroundStyle(.black)
                                .lineLimit(1)
                            if !selectedAddress.subtitle.isEmpty {
                                Text(selectedAddress.subtitle)
                                    .font(.thmanyah(size: 12))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }

                        Spacer(minLength: 0)

                        VStack(alignment: .trailing, spacing: 4) {
                            Text("\(selectedAddress.etaMinutes)–\(selectedAddress.etaMinutes + 10) د")
                                .font(.thmanyah(size: 13, weight: .bold))
                                .foregroundStyle(darkGreen)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(surfaceTint, in: Capsule())

                            Image(systemName: "chevron.right")
                                .font(.thmanyah(size: 11, weight: .bold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)

                inputField(
                    icon: "number",
                    placeholder: lang.tr("الطابق / الوحدة", "Floor / Unit"),
                    text: $floorUnit
                )

                inputField(
                    icon: "text.bubble",
                    placeholder: lang.tr("ملاحظة للسائق (اختياري)", "Note for driver (optional)"),
                    text: $deliveryNote
                )
                .focused($noteFocused)
            }
        }
    }

    private func inputField(icon: String, placeholder: String, text: Binding<String>) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.thmanyah(size: 14, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 18)

            TextField(placeholder, text: text)
                .font(.thmanyah(size: 15))
                .foregroundStyle(.black)
        }
        .padding(.horizontal, 14)
        .frame(height: 46)
        .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: Order summary

    private var orderSummarySection: some View {
        SectionCard {
            VStack(spacing: 12) {
                HStack {
                    Text(lang.tr("ملخص الطلب", "Order summary"))
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(.black)

                    Spacer()

                    Button {
                        showAddOnSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                                .font(.thmanyah(size: 12, weight: .bold))
                            Text(lang.tr("إضافة المزيد", "Add more"))
                                .font(.thmanyah(size: 14, weight: .bold))
                        }
                        .foregroundStyle(darkGreen)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(surfaceTint, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                if cart.items.isEmpty {
                    Text(lang.tr("سلتك فارغة.", "Your cart is empty."))
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 18)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(cart.items.enumerated()), id: \.element.id) { index, item in
                            CheckoutItemRow(
                                item: item,
                                accentGreen: accentGreen,
                                darkGreen: darkGreen
                            ) { newQty in
                                cart.setQuantity(newQty, for: item.id)
                            }

                            if index < cart.items.count - 1 {
                                Divider().overlay(Color.black.opacity(0.05))
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: Promo

    private var promoSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(lang.tr("العروض والخصومات", "Offers & discounts"))
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(.black)
                    Spacer()
                    Button {
                        showPromoSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Text(lang.tr("تصفح", "Browse"))
                            Image(systemName: "chevron.right")
                                .font(.thmanyah(size: 10, weight: .heavy))
                        }
                        .font(.thmanyah(size: 13, weight: .bold))
                        .foregroundStyle(darkGreen)
                    }
                    .buttonStyle(.plain)
                }

                if let promo = appliedPromo {
                    appliedPromoChip(promo)
                } else {
                    HStack(spacing: 10) {
                        Image(systemName: "tag.fill")
                            .font(.thmanyah(size: 14))
                            .foregroundStyle(darkGreen)
                            .frame(width: 30, height: 30)
                            .background(surfaceTint, in: Circle())

                        TextField(lang.tr("أدخل كود الخصم", "Enter promo code"), text: $promoCode)
                            .font(.thmanyah(size: 15, weight: .semibold))
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .focused($promoFocused)

                        Button {
                            applyPromoCode()
                        } label: {
                            Text(lang.tr("تطبيق", "Apply"))
                                .font(.thmanyah(size: 14, weight: .heavy))
                                .foregroundStyle(canApplyCode ? darkGreen : Color(white: 0.6))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    canApplyCode ? accentGreen : Color(white: 0.92),
                                    in: Capsule()
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(!canApplyCode)
                    }
                    .padding(10)
                    .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(PromoOffer.sample) { offer in
                                Button {
                                    appliedPromo = offer
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: offer.systemImage)
                                            .font(.thmanyah(size: 11, weight: .bold))
                                        Text(offer.headline)
                                            .font(.thmanyah(size: 13, weight: .bold))
                                    }
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(surfaceTint, in: Capsule())
                                    .overlay {
                                        Capsule().stroke(accentGreen.opacity(0.6), lineWidth: 1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func appliedPromoChip(_ promo: PromoOffer) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.thmanyah(size: 16))
                .foregroundStyle(darkGreen)

            VStack(alignment: .leading, spacing: 2) {
                Text(promo.headline)
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                Text("الكود: \(promo.code)")
                    .font(.thmanyah(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Button {
                withAnimation { appliedPromo = nil }
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.thmanyah(size: 18))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(12)
        .background(surfaceTint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(accentGreen, lineWidth: 1.2)
        }
    }

    private var canApplyCode: Bool {
        promoCode.trimmingCharacters(in: .whitespaces).count >= 3
    }

    private func applyPromoCode() {
        let code = promoCode.uppercased().trimmingCharacters(in: .whitespaces)
        if let match = PromoOffer.sample.first(where: { $0.code == code }) {
            withAnimation { appliedPromo = match }
            promoCode = ""
            promoFocused = false
        }
    }


    // MARK: Payment

    private var paymentSection: some View {
        SectionCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(lang.tr("طريقة الدفع", "Payment method"))
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(.black)

                paymentRow(
                    method: .cashOnDelivery,
                    icon: "banknote.fill",
                    iconColor: darkGreen,
                    title: lang.tr("الدفع عند الاستلام", "Cash on delivery"),
                    subtitle: lang.tr("ادفع نقداً للسائق", "Pay driver in cash")
                )

                paymentRow(
                    method: .card(last4: "4196"),
                    icon: "creditcard.fill",
                    iconColor: Color(red: 0.16, green: 0.35, blue: 0.86),
                    title: lang.tr("بطاقة ائتمان", "Credit card"),
                    subtitle: "•••• 4196"
                )

                Button {
                    showAddCardSheet = true
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus")
                            .font(.thmanyah(size: 13, weight: .bold))
                            .foregroundStyle(darkGreen)
                            .frame(width: 36, height: 36)
                            .background(surfaceTint, in: Circle())

                        Text(lang.tr("إضافة بطاقة جديدة", "Add new card"))
                            .font(.thmanyah(size: 15, weight: .semibold))
                            .foregroundStyle(.black)

                        Spacer()

                        Image(systemName: "chevron.right")
                            .font(.thmanyah(size: 12, weight: .bold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func paymentRow(method: PaymentMethod, icon: String, iconColor: Color, title: String, subtitle: String) -> some View {
        let isSelected = paymentMethod == method
        return Button {
            withAnimation(.easeInOut(duration: 0.15)) { paymentMethod = method }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.thmanyah(size: 16, weight: .semibold))
                    .foregroundStyle(iconColor)
                    .frame(width: 36, height: 36)
                    .background(iconColor.opacity(0.12), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.thmanyah(size: 15, weight: .bold))
                        .foregroundStyle(.black)
                    Text(subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)

                ZStack {
                    Circle()
                        .stroke(isSelected ? darkGreen : Color(white: 0.82), lineWidth: 2)
                        .frame(width: 24, height: 24)
                    if isSelected {
                        Circle().fill(accentGreen).frame(width: 13, height: 13)
                    }
                }
            }
            .padding(.vertical, 6)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Breakdown

    private var breakdownSection: some View {
        SectionCard {
            VStack(spacing: 12) {
                breakdownRow(lang.tr("المجموع الفرعي", "Subtotal"), value: cart.subtotal)
                breakdownRow(lang.tr("رسوم التوصيل", "Delivery fee"), value: deliveryFeeValue, originalValue: deliveryFeeIsDiscounted ? baseDeliveryFee : nil)
                if discountAmount > 0 {
                    breakdownRow(lang.tr("الخصم", "Discount"), value: -discountAmount, valueColor: darkGreen)
                }
                Divider()
                HStack {
                    Text(lang.tr("الإجمالي", "Total"))
                    Spacer()
                    Text(price(total))
                        .contentTransition(.numericText())
                }
                .font(.thmanyah(size: 17, weight: .heavy))
                .foregroundStyle(.black)
                .animation(.snappy, value: total)
            }
        }
    }

    private func breakdownRow(_ label: String, value: Int, originalValue: Int? = nil, valueColor: Color = .black) -> some View {
        HStack {
            Text(label)
                .font(.thmanyah(size: 14))
                .foregroundStyle(.secondary)
            Spacer()
            HStack(spacing: 6) {
                if let original = originalValue {
                    Text(price(original))
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(.secondary)
                        .strikethrough()
                }
                Text(value < 0 ? "−\(price(-value))" : price(value))
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(valueColor)
            }
        }
    }

    // MARK: Bottom bar

    private var bottomBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.black.opacity(0.05))

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(lang.tr("الإجمالي", "Total"))
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                    Text(price(total))
                        .font(.thmanyah(size: 20, weight: .heavy))
                        .foregroundStyle(.black)
                        .contentTransition(.numericText())
                }

                Button {
                    placeOrder()
                } label: {
                    HStack(spacing: 6) {
                        Text(lang.tr("تأكيد الطلب", "Confirm order"))
                            .font(.thmanyah(size: 17, weight: .heavy))
                        Image(systemName: "checkmark.circle.fill")
                            .font(.thmanyah(size: 17, weight: .bold))
                    }
                    .foregroundStyle(darkGreen)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(accentGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(cart.items.isEmpty)
                .opacity(cart.items.isEmpty ? 0.5 : 1)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.white)
        }
    }

    // MARK: Math

    private var deliveryFeeIsDiscounted: Bool {
        if case .freeDelivery = appliedPromo?.kind { return true }
        return false
    }

    private var deliveryFeeValue: Int {
        deliveryFeeIsDiscounted ? 0 : baseDeliveryFee
    }

    private var discountAmount: Int {
        guard let promo = appliedPromo else { return 0 }
        switch promo.kind {
        case .freeDelivery:
            return 0
        case .amount(let value):
            return min(value, cart.subtotal)
        case .percent(let pct):
            return cart.subtotal * pct / 100
        }
    }

    private var total: Int {
        max(0, cart.subtotal + deliveryFeeValue - discountAmount)
    }

    private var savedTotal: Int {
        discountAmount + (deliveryFeeIsDiscounted ? baseDeliveryFee : 0)
    }

    private func price(_ amount: Int) -> String { "\(amount) دج" }

    private func placeOrder() {
        guard !cart.items.isEmpty else { return }
        let snapshot = cart.items
        let order = PlacedOrder(
            items: snapshot,
            address: selectedAddress,
            subtotal: cart.subtotal,
            deliveryFee: deliveryFeeValue,
            discount: discountAmount,
            tip: 0,
            savedAmount: savedTotal,
            paymentMethod: paymentMethod,
            restaurantName: "Avenger Burger — Jalan Pantai Chenang"
        )
        // Clear the cart synchronously BEFORE flipping the active order so
        // there's no window where the dismissing cart sheet re-renders with
        // empty content. ContentView's `onChange` then triggers the cart
        // sheet's dismissal, and the sheet's `onDismiss` callback safely
        // presents the tracking screen after the dismissal completes.
        cart.items.removeAll()
        tracking.start(order)
    }
}

// MARK: - Section card

private struct SectionCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, x: 0, y: 2)
    }
}

// MARK: - Checkout row

private struct CheckoutItemRow: View {
    let item: CartItem
    let accentGreen: Color
    let darkGreen: Color
    let onQuantityChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Color.clear
                .frame(width: 56, height: 56)
                .overlay {
                    Image(item.imageName).resizable().scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.thmanyah(size: 14, weight: .bold))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                if !item.options.isEmpty {
                    Text(item.options)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text("\(item.lineTotal) دج")
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(.black)
            }

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                stepButton(symbol: item.quantity > 1 ? "minus" : "trash") {
                    onQuantityChange(item.quantity - 1)
                }
                Text("\(item.quantity)")
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(minWidth: 16)
                stepButton(symbol: "plus") {
                    onQuantityChange(item.quantity + 1)
                }
            }
        }
        .padding(.vertical, 10)
    }

    private func stepButton(symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.thmanyah(size: 11, weight: .bold))
                .foregroundStyle(darkGreen)
                .frame(width: 26, height: 26)
                .background(accentGreen, in: Circle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Promo browser sheet

private struct PromoBrowserSheet: View {
    @Environment(LanguageStore.self) private var lang

    @Binding var applied: PromoOffer?
    let offers: [PromoOffer]
    let accentGreen: Color
    let darkGreen: Color

    @Environment(\.dismiss) private var dismiss
    @State private var customCode: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    customCodeCard

                    ForEach(offers) { offer in
                        offerCard(offer)
                    }
                }
                .padding(16)
            }
            .background(Color(white: 0.965))
            .navigationTitle(lang.tr("العروض", "Offers"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
        }
    }

    private var customCodeCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(lang.tr("هل لديك كود خصم؟", "Have a promo code?"))
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)

            HStack(spacing: 10) {
                TextField(lang.tr("أدخل الكود", "Enter Code"), text: $customCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.thmanyah(size: 15, weight: .semibold))
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(Color(white: 0.97), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                Button {
                    let code = customCode.uppercased().trimmingCharacters(in: .whitespaces)
                    if let match = offers.first(where: { $0.code == code }) {
                        applied = match
                        dismiss()
                    }
                } label: {
                    Text(lang.tr("تطبيق", "Apply"))
                        .font(.thmanyah(size: 14, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .padding(.horizontal, 18)
                        .frame(height: 44)
                        .background(accentGreen, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func offerCard(_ offer: PromoOffer) -> some View {
        let isApplied = applied?.id == offer.id
        return Button {
            applied = offer
            dismiss()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: offer.systemImage)
                    .font(.thmanyah(size: 20, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 50, height: 50)
                    .background(accentGreen.opacity(0.18), in: Circle())

                VStack(alignment: .leading, spacing: 4) {
                    Text(offer.headline)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                    Text(offer.detail)
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                    Text("الكود: \(offer.code)")
                        .font(.thmanyah(size: 12, weight: .semibold))
                        .foregroundStyle(darkGreen)
                }

                Spacer(minLength: 0)

                if isApplied {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.thmanyah(size: 22))
                        .foregroundStyle(darkGreen)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(isApplied ? accentGreen : Color.clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Add card sheet

private struct AddCardSheet: View {
    @Environment(LanguageStore.self) private var lang

    let accentGreen: Color
    let darkGreen: Color
    var onAdd: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var number: String = ""
    @State private var expiry: String = ""
    @State private var cvc: String = ""
    @State private var holder: String = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    cardField(lang.tr("رقم البطاقة", "Card number"), text: $number, placeholder: "0000 0000 0000 0000", keyboard: .numberPad)
                    HStack(spacing: 12) {
                        cardField(lang.tr("تاريخ الانتهاء", "Expiry date"), text: $expiry, placeholder: "MM/YY", keyboard: .numbersAndPunctuation)
                        cardField("CVC", text: $cvc, placeholder: "123", keyboard: .numberPad)
                    }
                    cardField(lang.tr("اسم حامل البطاقة", "Cardholder name"), text: $holder, placeholder: lang.tr("الاسم كما يظهر على البطاقة", "Name as shown on card"))
                }
                .padding(16)
            }
            .background(Color(white: 0.965))
            .safeAreaInset(edge: .bottom) {
                Button {
                    let trimmed = number.filter(\.isNumber)
                    let last4 = String(trimmed.suffix(4))
                    onAdd(last4.isEmpty ? "0000" : last4)
                } label: {
                    Text(lang.tr("حفظ البطاقة", "Save card"))
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(accentGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(16)
                .background(.white)
                .overlay(alignment: .top) { Divider().overlay(Color.black.opacity(0.05)) }
            }
            .navigationTitle(lang.tr("إضافة بطاقة", "Add card"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("إلغاء", "Cancel")) { dismiss() }
                }
            }
        }
    }

    private func cardField(_ title: String, text: Binding<String>, placeholder: String, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.thmanyah(size: 13, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField(placeholder, text: text)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .font(.thmanyah(size: 15, weight: .semibold))
                .padding(.horizontal, 14)
                .frame(height: 50)
                .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Confirmation overlay

private struct ConfirmationOverlay: View {
    @Environment(LanguageStore.self) private var lang

    let total: Int
    let accentGreen: Color
    let darkGreen: Color
    var onDismiss: () -> Void

    @State private var animateCheck = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()

            VStack(spacing: 18) {
                ZStack {
                    Circle()
                        .fill(accentGreen)
                        .frame(width: 92, height: 92)
                    Image(systemName: "checkmark")
                        .font(.thmanyah(size: 42, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .scaleEffect(animateCheck ? 1.0 : 0.4)
                        .opacity(animateCheck ? 1.0 : 0.0)
                }

                Text(lang.tr("تم تأكيد طلبك!", "Order confirmed!"))
                    .font(.thmanyah(size: 22, weight: .heavy))
                    .foregroundStyle(.black)

                Text(lang.tr("سيتم تجهيز طلبك وتسليمه إلى عنوانك قريباً.", "Your order will be prepared and delivered to your address soon."))
                    .font(.thmanyah(size: 15))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Text("المبلغ المدفوع: \(total) دج")
                    .font(.thmanyah(size: 14, weight: .bold))
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(accentGreen.opacity(0.18), in: Capsule())

                Button(action: onDismiss) {
                    Text(lang.tr("متابعة التسوق", "Continue shopping"))
                        .font(.thmanyah(size: 16, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .background(accentGreen, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(28)
            .frame(maxWidth: 340)
            .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.horizontal, 24)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.6).delay(0.05)) {
                animateCheck = true
            }
        }
    }
}

// MARK: - Saved-address sheet

private struct SavedAddressSheet: View {
    @Environment(LanguageStore.self) private var lang

    @Binding var selected: SavedAddress
    let accentGreen: Color
    let darkGreen: Color

    @Environment(\.dismiss) private var dismiss

    private let addresses = SavedAddress.sample

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    sectionTitle(lang.tr("الموقع الحالي", "Current location"))
                    if let current = addresses.first(where: { $0.kind == .current }) {
                        addressCard(current)
                    }

                    sectionTitle(lang.tr("العناوين المحفوظة", "Saved addresses"))
                    ForEach(addresses.filter { $0.kind == .home || $0.kind == .work }) { addr in
                        addressCard(addr)
                    }

                    sectionTitle(lang.tr("الأخيرة", "Recent"))
                    ForEach(addresses.filter { $0.kind == .other }) { addr in
                        addressCard(addr)
                    }

                    chooseOnMapButton
                }
                .padding(16)
            }
            .background(Color(white: 0.965))
            .navigationTitle(lang.tr("اختيار العنوان", "Choose address"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        HStack {
            Text(text)
                .font(.thmanyah(size: 14, weight: .heavy))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.top, 4)
    }

    private func addressCard(_ addr: SavedAddress) -> some View {
        let isSelected = selected.id == addr.id
        return Button {
            selected = addr
            dismiss()
        } label: {
            HStack(spacing: 14) {
                Image(systemName: addr.iconName)
                    .font(.thmanyah(size: 18, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 44, height: 44)
                    .background(accentGreen.opacity(0.18), in: Circle())

                VStack(alignment: .leading, spacing: 3) {
                    Text(addr.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    Text(addr.subtitle)
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text("توصيل خلال \(addr.etaMinutes)–\(addr.etaMinutes + 10) دقيقة")
                        .font(.thmanyah(size: 12, weight: .semibold))
                        .foregroundStyle(darkGreen)
                }

                Spacer(minLength: 0)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.thmanyah(size: 22))
                        .foregroundStyle(darkGreen)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(isSelected ? accentGreen : Color.clear, lineWidth: 1.5)
            }
        }
        .buttonStyle(.plain)
    }

    private var chooseOnMapButton: some View {
        Button { } label: {
            HStack(spacing: 12) {
                Image(systemName: "map.fill")
                    .font(.thmanyah(size: 16, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(accentGreen.opacity(0.18), in: Circle())
                Text(lang.tr("اختيار من الخريطة", "Pick on map"))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.thmanyah(size: 12, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
    }
}

// MARK: - Quick add-on sheet

private struct AddOnSheet: View {
    @Environment(LanguageStore.self) private var lang

    let accentGreen: Color
    let darkGreen: Color

    @Environment(CartStore.self) private var cart
    @Environment(\.dismiss) private var dismiss

    @State private var lastAddedID: String?

    private let sections = QuickAddSection.sample

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(lang.tr("أضف المزيد لطلبك", "Add more to your order"))
                            .font(.thmanyah(size: 22, weight: .heavy))
                            .foregroundStyle(.black)
                        Text(lang.tr("اختر من الإضافات الشعبية — ستبقى في صفحة الدفع.", "Pick from popular add-ons — you'll stay in checkout."))
                            .font(.thmanyah(size: 13))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 4)

                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Text(section.title)
                                    .font(.thmanyah(size: 17, weight: .heavy))
                                    .foregroundStyle(.black)
                                Spacer()
                            }
                            .padding(.horizontal, 16)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(section.items) { item in
                                        QuickAddCard(
                                            item: item,
                                            accentGreen: accentGreen,
                                            darkGreen: darkGreen,
                                            wasJustAdded: lastAddedID == item.id
                                        ) {
                                            add(item)
                                        }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }
                    }
                }
                .padding(.vertical, 12)
                .padding(.bottom, 8)
            }
            .background(Color(white: 0.965))
            .navigationTitle(lang.tr("إضافة المزيد", "Add more"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("إغلاق", "Close")) { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { resumeBar }
        }
    }

    private var resumeBar: some View {
        Button { dismiss() } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(cart.count) \(cart.count == 1 ? lang.tr("عنصر", "item") : lang.tr("عناصر", "items"))")
                        .font(.thmanyah(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                    Text("\(cart.subtotal) دج")
                        .font(.thmanyah(size: 17, weight: .heavy))
                        .foregroundStyle(.black)
                        .contentTransition(.numericText())
                }

                Spacer()

                HStack(spacing: 6) {
                    Text(lang.tr("العودة للدفع", "Back to checkout"))
                        .font(.thmanyah(size: 16, weight: .heavy))
                    Image(systemName: "checkmark.circle.fill")
                        .font(.thmanyah(size: 16, weight: .bold))
                }
                .foregroundStyle(darkGreen)
                .padding(.horizontal, 18)
                .frame(height: 52)
                .background(accentGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.white)
            .overlay(alignment: .top) {
                Divider().overlay(Color.black.opacity(0.05))
            }
        }
        .buttonStyle(.plain)
    }

    private func add(_ item: QuickAddItem) {
        withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
            cart.add(CartItem(
                name: item.name,
                imageName: item.imageName,
                unitPrice: item.price,
                quantity: 1,
                options: item.options
            ))
            lastAddedID = item.id
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            if lastAddedID == item.id {
                withAnimation { lastAddedID = nil }
            }
        }
    }
}

private struct QuickAddCard: View {
    let item: QuickAddItem
    let accentGreen: Color
    let darkGreen: Color
    let wasJustAdded: Bool
    var onAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .frame(width: 144, height: 120)
                .overlay {
                    Image(item.imageName).resizable().scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Button(action: onAdd) {
                        Image(systemName: wasJustAdded ? "checkmark" : "plus")
                            .font(.thmanyah(size: 14, weight: .heavy))
                            .foregroundStyle(darkGreen)
                            .frame(width: 32, height: 32)
                            .background(accentGreen, in: Circle())
                            .shadow(color: .black.opacity(0.15), radius: 3, x: 0, y: 1)
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .padding(6)
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.name)
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(.black)
                    .lineLimit(1)

                if !item.options.isEmpty {
                    Text(item.options)
                        .font(.thmanyah(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text("\(item.price) دج")
                    .font(.thmanyah(size: 13, weight: .bold))
                    .foregroundStyle(.black)
            }
            .frame(width: 144, alignment: .leading)
        }
        .frame(width: 144)
    }
}

// MARK: - Models

enum PaymentMethod: Hashable {
    case cashOnDelivery
    case card(last4: String)
}

struct PromoOffer: Identifiable, Hashable {
    enum Kind: Hashable {
        case amount(Int)
        case percent(Int)
        case freeDelivery
    }

    let id: String
    let code: String
    let headline: String
    let detail: String
    let kind: Kind
    let systemImage: String

    static var sample: [PromoOffer] { [
        PromoOffer(
            id: "grab100",
            code: "GRAB100",
            headline: tr("خصم 100 دج", "100 DA off"),
            detail: tr("خصم فوري على طلبك الأول من هذا المطعم.", "Instant discount on your first order from this restaurant."),
            kind: .amount(100),
            systemImage: "ticket.fill"
        ),
        PromoOffer(
            id: "freeship",
            code: "FREESHIP",
            headline: tr("توصيل مجاني", "Free delivery"),
            detail: tr("احصل على توصيل مجاني عند الطلب اليوم.", "Get free delivery when you order today."),
            kind: .freeDelivery,
            systemImage: "scooter"
        ),
        PromoOffer(
            id: "welcome15",
            code: "WELCOME15",
            headline: tr("خصم 15٪ على المجموع", "15% off total"),
            detail: tr("وفر 15٪ على إجمالي السلة. الحد الأقصى 300 دج.", "Save 15% on cart total. Max 300 DA."),
            kind: .percent(15),
            systemImage: "percent"
        ),
        PromoOffer(
            id: "weekend50",
            code: "WEEKEND50",
            headline: tr("خصم 50 دج", "50 DA off"),
            detail: tr("عرض نهاية الأسبوع — صالح حتى الأحد.", "Weekend offer — valid until Sunday."),
            kind: .amount(50),
            systemImage: "calendar"
        )
    ] }
}

struct SavedAddress: Identifiable, Hashable {
    enum Kind: Hashable { case home, work, current, other }

    let id: String
    let kind: Kind
    let title: String
    let subtitle: String
    let etaMinutes: Int

    var iconName: String {
        switch kind {
        case .home: return "house.fill"
        case .work: return "briefcase.fill"
        case .current: return "location.fill"
        case .other: return "mappin.and.ellipse"
        }
    }

    static let defaultHome = SavedAddress(
        id: "home",
        kind: .home,
        title: "Myvilla Langkawi Hotel",
        subtitle: "Jalan Bohor Tempoyak, Kedawang, Langkawi",
        etaMinutes: 30
    )

    static var sample: [SavedAddress] { [
        SavedAddress(
            id: "current",
            kind: .current,
            title: tr("الموقع الحالي", "Current location"),
            subtitle: tr("تحديد تلقائي عبر GPS", "Auto-detect via GPS"),
            etaMinutes: 28
        ),
        SavedAddress(
            id: "home",
            kind: .home,
            title: "Myvilla Langkawi Hotel",
            subtitle: "Jalan Bohor Tempoyak, Kedawang, Langkawi",
            etaMinutes: 30
        ),
        SavedAddress(
            id: "work",
            kind: .work,
            title: tr("المكتب", "Office"),
            subtitle: "Jalan Pantai Cenang, Kedawang, Langkawi",
            etaMinutes: 35
        ),
        SavedAddress(
            id: "cenang-mall",
            kind: .other,
            title: "Cenang Mall",
            subtitle: "Jalan Pantai Chenang, Kampung Lubok Buaya, Langkawi",
            etaMinutes: 32
        ),
        SavedAddress(
            id: "hospital",
            kind: .other,
            title: "Hospital Langkawi",
            subtitle: "Jalan Padang Matsirat, Ulu Melaka, Langkawi",
            etaMinutes: 38
        )
    ] }
}

struct QuickAddItem: Identifiable, Hashable {
    let id: String
    let name: String
    let imageName: String
    let price: Int
    let options: String
}

struct QuickAddSection: Identifiable {
    let id: String
    let title: String
    let items: [QuickAddItem]

    static var sample: [QuickAddSection] { [
        QuickAddSection(
            id: "popular",
            title: tr("الأكثر طلباً", "Most popular"),
            items: [
                QuickAddItem(id: "fries", name: tr("بطاطس مقلية", "French Fries"), imageName: "MenuItem3", price: 200, options: tr("حجم كبير", "Large size")),
                QuickAddItem(id: "wings", name: tr("أجنحة دجاج", "Chicken Wings"), imageName: "MenuItem4", price: 450, options: tr("٦ قطع", "6 pieces")),
                QuickAddItem(id: "extra-burger", name: tr("برغر إضافي", "Extra burger"), imageName: "MenuItem5", price: 890, options: "")
            ]
        ),
        QuickAddSection(
            id: "drinks",
            title: tr("مشروبات", "Drinks"),
            items: [
                QuickAddItem(id: "cola", name: tr("كوكا كولا", "Coca-Cola"), imageName: "MenuItem2", price: 120, options: tr("علبة", "Pack")),
                QuickAddItem(id: "water", name: tr("ماء", "Water"), imageName: "MenuItem6", price: 60, options: tr("زجاجة", "Bottle")),
                QuickAddItem(id: "juice", name: tr("عصير برتقال", "Orange Juice"), imageName: "MenuItem1", price: 180, options: tr("كوب كبير", "Large cup"))
            ]
        ),
        QuickAddSection(
            id: "desserts",
            title: tr("حلويات", "Desserts"),
            items: [
                QuickAddItem(id: "icecream", name: tr("آيس كريم فانيلا", "Vanilla Ice Cream"), imageName: "MenuItem5", price: 220, options: ""),
                QuickAddItem(id: "brownie", name: tr("براوني شوكولاتة", "Chocolate Brownie"), imageName: "MenuItem3", price: 280, options: "")
            ]
        )
    ] }
}

#Preview {
    NavigationStack {
        CheckoutView()
            .environment({
                let store = CartStore()
                store.add(CartItem(
                    name: "Lucien Mushroom Melt Burger",
                    imageName: "MenuItem2",
                    unitPrice: 1060,
                    quantity: 1,
                    options: tr("ودجز البطاطس · ماء", "Potato Wedges · Water")
                ))
                return store
            }())
    }
}
