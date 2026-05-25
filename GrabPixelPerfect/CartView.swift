import SwiftUI

// MARK: - Cart store (shared)

@Observable
final class CartStore {
    var items: [CartItem] = []

    var count: Int { items.reduce(0) { $0 + $1.quantity } }
    var subtotal: Int { items.reduce(0) { $0 + $1.lineTotal } }
    var latestItemName: String? { items.last?.name }

    func add(_ item: CartItem) {
        if let index = items.firstIndex(where: { $0.name == item.name && $0.options == item.options }) {
            items[index].quantity += item.quantity
        } else {
            items.append(item)
        }
    }

    func setQuantity(_ quantity: Int, for id: CartItem.ID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        if quantity <= 0 {
            items.remove(at: index)
        } else {
            items[index].quantity = quantity
        }
    }
}

struct CartItem: Identifiable {
    let id = UUID()
    var name: String
    var imageName: String
    var unitPrice: Int
    var quantity: Int
    var options: String

    var lineTotal: Int { unitPrice * quantity }
}

// MARK: - Floating cart button

struct CartButton: View {
    @Environment(LanguageStore.self) private var lang

    var count: Int
    var subtotal: Int = 0
    var action: () -> Void

    var body: some View {
        Group {
            if count > 0 {
                buttonBody
                    .glassEffect(
                        .regular.tint(Color(red: 0.345, green: 0.898, blue: 0.0)).interactive(),
                        in: .capsule
                    )
            } else {
                buttonBody
                    .glassEffect(
                        .regular.tint(Color(red: 0.345, green: 0.898, blue: 0.0)).interactive(),
                        in: .circle
                    )
            }
        }
        .overlay(alignment: .topTrailing) {
            if count > 0 {
                Text("\(count)")
                    .font(.thmanyah(size: 12, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(minWidth: 21, minHeight: 21)
                    .background(Color(red: 0.93, green: 0.24, blue: 0.22), in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .offset(x: 5, y: -5)
            }
        }
        .contentTransition(.numericText())
        .animation(.spring(response: 0.32, dampingFraction: 0.82), value: count)
    }

    private var buttonBody: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "bag.fill")
                    .font(.thmanyah(size: 21, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 59, height: 59)
                    .background(
                        Circle().fill(Color(red: 0.345, green: 0.898, blue: 0.0).opacity(count > 0 ? 0.94 : 1))
                    )

                if count > 0 {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(count) \(count == 1 ? lang.tr("عنصر", "item") : lang.tr("عناصر", "items"))")
                            .font(.thmanyah(size: 13, weight: .bold))
                            .foregroundStyle(.white)

                        Text("\(subtotal) دج")
                            .font(.thmanyah(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    .padding(.trailing, 6)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(.trailing, count > 0 ? 8 : 0)
        }
    }
}

// MARK: - Cart screen

struct CartView: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(CartStore.self) private var cart
    @Environment(OrderTrackingStore.self) private var tracking
    @Environment(\.dismiss) private var dismiss
    @State private var showCheckout = false

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let deliveryFee = 250

    var body: some View {
        NavigationStack {
            Group {
                // Once an order is in flight (placed), never render the empty
                // basket — otherwise a half-dismissed cart sheet can flash the
                // empty state when the tracking screen is dismissed.
                if tracking.activeOrder != nil {
                    Color(white: 0.97)
                } else if cart.items.isEmpty {
                    emptyState
                } else {
                    filledCart
                }
            }
            .background(Color(white: 0.97))
            .navigationTitle(lang.tr("السلة", "Cart"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
            .navigationDestination(isPresented: $showCheckout) {
                CheckoutView()
            }
        }
        // Sheets host a new view tree that doesn't always inherit the presenter's
        // layout direction — re-apply it here so RTL is preserved when the basket
        // is opened from any screen in Arabic.
        .environment(\.layoutDirection, lang.current.layoutDirection)
        .environment(\.locale, lang.current.locale)
        // When an order is placed (e.g. from the pushed CheckoutView), the
        // active order flips. Self-dismiss the cart sheet regardless of which
        // screen opened it (Home / RestaurantDetail / banner re-tap).
        .onChange(of: tracking.activeOrder?.id) { _, newValue in
            if newValue != nil { dismiss() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bag")
                .font(.thmanyah(size: 52, weight: .regular))
                .foregroundStyle(accentGreen)
            Text(lang.tr("سلتك فارغة", "Your cart is empty"))
                .font(.thmanyah(size: 20, weight: .bold))
                .foregroundStyle(.black)
            Text(lang.tr("أضف أطباقاً من أحد المطاعم للبدء.", "Add dishes from a restaurant to get started."))
                .font(.thmanyah(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var filledCart: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 12) {
                ForEach(cart.items) { item in
                    CartRow(item: item, darkGreen: darkGreen, accentGreen: accentGreen) { newQuantity in
                        cart.setQuantity(newQuantity, for: item.id)
                    }
                }
            }
            .padding(16)
        }
        .safeAreaInset(edge: .bottom) { summaryBar }
    }

    private var summaryBar: some View {
        VStack(spacing: 10) {
            summaryRow(lang.tr("المجموع الفرعي", "Subtotal"), value: cart.subtotal)
            summaryRow(lang.tr("رسوم التوصيل", "Delivery fee"), value: deliveryFee)

            Divider()

            HStack {
                Text(lang.tr("الإجمالي", "Total"))
                Spacer()
                Text(price(cart.subtotal + deliveryFee))
            }
            .font(.thmanyah(size: 17, weight: .heavy))
            .foregroundStyle(.black)

            Button {
                showCheckout = true
            } label: {
                Text(lang.tr("المتابعة إلى الدفع", "Continue to checkout"))
                    .font(.thmanyah(size: 17, weight: .heavy))
                    .foregroundStyle(darkGreen)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(accentGreen, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .padding(.top, 2)
        }
        .padding(16)
        .background(.white)
        .overlay(alignment: .top) {
            Divider().overlay(Color.black.opacity(0.05))
        }
    }

    private func summaryRow(_ label: String, value: Int) -> some View {
        HStack {
            Text(label)
                .font(.thmanyah(size: 15))
                .foregroundStyle(.secondary)
            Spacer()
            Text(price(value))
                .font(.thmanyah(size: 15, weight: .semibold))
                .foregroundStyle(.black)
        }
    }

    private func price(_ amount: Int) -> String { "\(amount) دج" }
}

private struct CartRow: View {
    let item: CartItem
    let darkGreen: Color
    let accentGreen: Color
    let onQuantityChange: (Int) -> Void

    var body: some View {
        HStack(spacing: 12) {
            Color.clear
                .frame(width: 66, height: 66)
                .overlay {
                    Image(item.imageName)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.name)
                    .font(.thmanyah(size: 15, weight: .bold))
                    .foregroundStyle(.black)
                    .lineLimit(1)

                if !item.options.isEmpty {
                    Text(item.options)
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Text("\(item.lineTotal) دج")
                    .font(.thmanyah(size: 14, weight: .heavy))
                    .foregroundStyle(.black)
            }

            Spacer(minLength: 0)

            HStack(spacing: 8) {
                stepButton("minus") { onQuantityChange(item.quantity - 1) }
                Text("\(item.quantity)")
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(.black)
                    .frame(minWidth: 18)
                stepButton("plus") { onQuantityChange(item.quantity + 1) }
            }
        }
        .padding(12)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func stepButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.thmanyah(size: 12, weight: .bold))
                .foregroundStyle(darkGreen)
                .frame(width: 30, height: 30)
                .background(accentGreen, in: Circle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    CartView()
        .environment(CartStore())
}
