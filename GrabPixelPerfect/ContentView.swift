import SwiftUI

struct ContentView: View {
    @Environment(CartStore.self) private var cart
    @Environment(OrderTrackingStore.self) private var tracking
    @State private var searchText = ""
    @State private var showCart = false
    @State private var showTracking = false
    @State private var showRestaurantRating = false
    @FocusState private var isSearchFocused: Bool

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private let restaurants = Restaurant.sample

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                let s = proxy.size.width / 393.0
                let topInset = proxy.safeAreaInsets.top

                ZStack(alignment: .bottomTrailing) {
                    Color.white.ignoresSafeArea()

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            HeaderSection(
                                scale: s,
                                topInset: topInset,
                                searchText: $searchText,
                                isSearchFocused: $isSearchFocused
                            )

                            VStack(alignment: .leading, spacing: 24 * s) {
                                PopularSection(scale: s)
                                OrderSection(scale: s, restaurants: restaurants)
                            }
                            .padding(.horizontal, 16 * s)
                            .padding(.top, 22 * s)
                            .padding(.bottom, tracking.activeOrder != nil ? 270 * s : 120 * s)
                        }
                    }
                    .ignoresSafeArea(edges: .top)
                    .refreshable {
                        await performRefresh()
                    }

                    CartButton(count: cart.count, subtotal: cart.subtotal) { showCart = true }
                        .padding(.trailing, 16 * s)
                        .padding(.bottom, tracking.activeOrder != nil ? 122 * s : 40 * s)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: $showCart) {
                CartView()
            }
            .fullScreenCover(isPresented: $showTracking) {
                OrderTrackingView()
                    .environment(tracking)
            }
            .overlay(alignment: .bottom) {
                if tracking.activeOrder != nil {
                    OngoingOrderBanner(
                        tracking: tracking,
                        onTap: {
                            // Delivered → directly open the rating modal so the
                            // user doesn't have to traverse the tracking screen.
                            if tracking.stage == .delivered {
                                showRestaurantRating = true
                            } else {
                                showTracking = true
                            }
                        },
                        onDismiss: {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                                tracking.dismissReviewedOrder()
                            }
                        }
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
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
                        // After submitting, sweep the order off Home in one motion.
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            withAnimation(.spring(response: 0.4, dampingFraction: 0.82)) {
                                tracking.dismissReviewedOrder()
                            }
                        }
                    },
                    onSkip: { showRestaurantRating = false }
                )
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.82), value: tracking.activeOrder?.id)
            .onChange(of: tracking.activeOrder?.id) { _, newValue in
                guard newValue != nil else { return }
                // CartView self-dismisses on `activeOrder` change (from any
                // entry point — Home or RestaurantDetail), and CheckoutView
                // is pushed inside that sheet so it tears down with it.
                // We wait a beat for that dismissal animation to finish, then
                // present tracking. No half-dismissed sheets hidden under the
                // cover, so closing tracking returns to Home cleanly.
                showCart = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    showTracking = true
                }
            }
        }
    }

    private func performRefresh() async {
        try? await Task.sleep(for: .seconds(1.5))
    }
}

// MARK: - Header

private struct HeaderSection: View {
    @Environment(LanguageStore.self) private var lang

    let scale: CGFloat
    let topInset: CGFloat
    @Binding var searchText: String
    let isSearchFocused: FocusState<Bool>.Binding

    @State private var showLocationPicker = false
    @State private var deliveryAddress = "Myvilla Langkawi Hotel"

    private let headerGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let textDark = Color(red: 0.157, green: 0.157, blue: 0.157)

    var body: some View {
        VStack(spacing: 16 * scale) {
            topBar
            searchField
        }
        .padding(.horizontal, 16 * scale)
        .padding(.top, max(topInset - 4, 12))
        .padding(.bottom, 20 * scale)
        .frame(maxWidth: .infinity)
        .background(headerGreen)
        .fullScreenCover(isPresented: $showLocationPicker) {
            LocationPickerView(onSelect: { deliveryAddress = $0 })
        }
    }

    private var topBar: some View {
        // Pin to the leading edge so the card sits on the right in RTL (Arabic)
        // and on the left in LTR (English) — matches reading direction.
        HStack {
            Button {
                showLocationPicker = true
            } label: {
                HStack(alignment: .center, spacing: 8 * scale) {
                    Image(systemName: "location.fill")
                        .font(.thmanyah(size: 15 * scale, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 30 * scale, height: 30 * scale)
                        .background(.white.opacity(0.48), in: Circle())

                    VStack(alignment: .leading, spacing: 2 * scale) {
                        Text(lang.tr("توصيل الى", "Deliver to"))
                            .font(.thmanyah(size: 12 * scale))
                            .foregroundStyle(textDark)

                        HStack(spacing: 4 * scale) {
                            Text(deliveryAddress)
                                .font(.thmanyah(size: 17 * scale, weight: .semibold))
                                .foregroundStyle(textDark)
                                .lineLimit(1)
                            // RTL: chevron points left; LTR: classic down chevron.
                            Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.down")
                                .font(.thmanyah(size: 10 * scale, weight: .bold))
                                .foregroundStyle(textDark)
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var searchField: some View {
        HStack(spacing: 8 * scale) {
            Image(systemName: "magnifyingglass")
                .font(.thmanyah(size: 18 * scale, weight: .regular))
                .foregroundStyle(textDark)

            TextField("", text: $searchText)
                .textFieldStyle(.plain)
                .font(.custom(AppFont.regular, size: 17 * scale))
                .foregroundStyle(textDark)
                .focused(isSearchFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .leading) {
                    if searchText.isEmpty {
                        RotatingPlaceholder(
                            words: [lang.tr("بيتزا", "Pizza"), lang.tr("شاورما", "Shawarma"), lang.tr("مشروب", "Drink"), lang.tr("باستا", "Pasta")],
                            scale: scale
                        )
                        .allowsHitTesting(false)
                    }
                }
        }
        .padding(.horizontal, 16 * scale)
        .frame(height: 42 * scale)
        .background(.white, in: Capsule())
        .shadow(color: .black.opacity(0.09), radius: 2.5, x: 0, y: 4)
    }
}

private struct RotatingPlaceholder: View {
    let words: [String]
    let scale: CGFloat

    @State private var index = 0

    private let timer = Timer.publish(every: 2.2, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack(alignment: .leading) {
            Text(words[index])
                .font(.custom(AppFont.regular, size: 17 * scale))
                .foregroundStyle(Color(red: 0.831, green: 0.831, blue: 0.831))
                .lineLimit(1)
                .id(index)
                .transition(.asymmetric(
                    insertion: .move(edge: .bottom).combined(with: .opacity),
                    removal: .move(edge: .top).combined(with: .opacity)
                ))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 24 * scale)
        .clipped()
        .onReceive(timer) { _ in
            withAnimation(.easeInOut(duration: 0.55)) {
                index = (index + 1) % words.count
            }
        }
    }
}

// MARK: - Popular Restaurants

private struct PopularSection: View {
    @Environment(LanguageStore.self) private var lang

    let scale: CGFloat

    private let brands = BrandTile.sample

    var body: some View {
        VStack(alignment: .leading, spacing: 20 * scale) {
            SectionHeading(title: lang.tr("المطاعم المشهورة", "Popular restaurants"), scale: scale)

            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<5, id: \.self) { col in
                        BrandLogoTile(brand: brands[row * 5 + col], scale: scale)
                        if col < 4 { Spacer(minLength: 0) }
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct BrandLogoTile: View {
    let brand: BrandTile
    let scale: CGFloat

    var body: some View {
        Image(brand.imageName)
            .resizable()
            .renderingMode(.original)
            .scaledToFit()
            .frame(width: 59 * scale, height: 59 * scale)
    }
}

private struct BrandTile: Identifiable {
    let id = UUID()
    let name: String
    let imageName: String

    static let sample: [BrandTile] = [
        BrandTile(name: "Baskin-Robbins", imageName: "BrandBaskinRobbins"),
        BrandTile(name: "Burger King", imageName: "BrandBurgerKing"),
        BrandTile(name: "Denny's", imageName: "BrandDennys"),
        BrandTile(name: "Domino's", imageName: "BrandDominos"),
        BrandTile(name: "Dunkin'", imageName: "BrandDunkin"),
        BrandTile(name: "Five Guys", imageName: "BrandFiveGuys"),
        BrandTile(name: "KFC", imageName: "BrandKFC"),
        BrandTile(name: "Krispy Kreme", imageName: "BrandKrispyKreme"),
        BrandTile(name: "Little Caesars", imageName: "BrandLittleCaesars"),
        BrandTile(name: "Pizza Hut", imageName: "BrandPizzaHut")
    ]
}

private struct FavoritesView: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Restaurant.sample) { restaurant in
                    HStack(spacing: 12) {
                        Image(restaurant.imageName ?? "RestaurantOne")
                            .resizable()
                            .scaledToFill()
                            .frame(width: 54, height: 54)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(restaurant.name)
                                .font(.thmanyah(size: 15, weight: .semibold))
                            Text(lang.tr("4.2 (112) · 20 دقيقة", "4.2 (112) · 20 min"))
                                .font(.thmanyah(size: 12))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Image(systemName: "heart.fill")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(lang.tr("المفضلة", "Favorites"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
        }
    }
}

struct OrderHistoryView: View {
    @Environment(LanguageStore.self) private var lang

    @Environment(\.dismiss) private var dismiss

    private var orders: [(name: String, date: String, total: String)] {
        [
            ("Mizu Muhammad Seafood", lang.tr("12 مايو 2026", "May 12, 2026"), lang.tr("1250 دج", "1250 DA")),
            ("KFC - Bab Ezzouar", lang.tr("8 مايو 2026", "May 8, 2026"), lang.tr("890 دج", "890 DA")),
            ("Pizza Hut - Hydra", lang.tr("2 مايو 2026", "May 2, 2026"), lang.tr("1600 دج", "1600 DA")),
            ("McDonald's - Alger Centre", lang.tr("27 أبريل 2026", "April 27, 2026"), lang.tr("740 دج", "740 DA"))
        ]
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(orders, id: \.name) { order in
                    HStack(spacing: 12) {
                        Image(systemName: "bag.fill")
                            .font(.thmanyah(size: 18))
                            .foregroundStyle(Color(red: 0.345, green: 0.898, blue: 0.0))
                            .frame(width: 44, height: 44)
                            .background(Color(red: 0.93, green: 0.98, blue: 0.9), in: Circle())

                        VStack(alignment: .leading, spacing: 4) {
                            Text(order.name)
                                .font(.thmanyah(size: 15, weight: .semibold))
                            Text(order.date)
                                .font(.thmanyah(size: 12))
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Text(order.total)
                            .font(.thmanyah(size: 14, weight: .bold))
                    }
                }
            }
            .navigationTitle(lang.tr("الطلبات السابقة", "Past orders"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(lang.tr("تم", "Done")) { dismiss() }
                }
            }
        }
    }
}

// MARK: - Order Section

private struct OrderSection: View {
    @Environment(LanguageStore.self) private var lang

    let scale: CGFloat
    let restaurants: [Restaurant]

    var body: some View {
        VStack(alignment: .leading, spacing: 20 * scale) {
            SectionHeading(title: lang.tr("للطلب", "for the order"), scale: scale)

            ForEach(restaurants) { restaurant in
                NavigationLink {
                    RestaurantDetailView(restaurantName: restaurant.name)
                } label: {
                    RestaurantRow(restaurant: restaurant, scale: scale)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct SectionHeading: View {
    let title: String
    let scale: CGFloat

    var body: some View {
        Text(title)
            .font(.thmanyah(size: 20 * scale, weight: .bold))
            .foregroundStyle(Color(red: 0.086, green: 0.345, blue: 0.0))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Restaurant Row

private struct RestaurantRow: View {
    @Environment(LanguageStore.self) private var lang

    let restaurant: Restaurant
    let scale: CGFloat

    private let subGray = Color(red: 0.647, green: 0.647, blue: 0.647)

    var body: some View {
        HStack(alignment: .top, spacing: 12 * scale) {
            RoundedRectangle(cornerRadius: 12 * scale, style: .continuous)
                .fill(Color(red: 0.93, green: 0.93, blue: 0.93))
                .frame(width: 120 * scale, height: 107 * scale)
                .overlay {
                    if let image = restaurant.imageName {
                        Image(image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "fork.knife")
                            .font(.thmanyah(size: 30 * scale))
                            .foregroundStyle(subGray)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12 * scale, style: .continuous))

            VStack(alignment: .leading, spacing: 16 * scale) {
                VStack(alignment: .leading, spacing: 4 * scale) {
                    Text(restaurant.name)
                        .font(.thmanyah(size: 16 * scale, weight: .bold))
                        .foregroundStyle(.black)
                        .lineLimit(1)

                    ratingRow
                }

                priceRow
                discountBadge
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Image(systemName: "ellipsis")
                .font(.thmanyah(size: 14 * scale, weight: .bold))
                .rotationEffect(.degrees(90))
                .foregroundStyle(subGray)
                .frame(width: 16 * scale, height: 16 * scale)
        }
    }

    private var ratingRow: some View {
        HStack(spacing: 4 * scale) {
            Image(systemName: "star.fill")
                .font(.thmanyah(size: 11 * scale))
                .foregroundStyle(Color(red: 0.984, green: 0.769, blue: 0.235))

            HStack(spacing: 2 * scale) {
                Text("4.2")
                    .foregroundStyle(.black)
                Text("(112)")
                    .foregroundStyle(subGray)
            }
            .font(.thmanyah(size: 12 * scale))

            separator

            Text(lang.tr("20 دقيقة", "20 min"))
                .font(.thmanyah(size: 12 * scale))
                .foregroundStyle(.black)
        }
    }

    private var priceRow: some View {
        HStack(spacing: 4 * scale) {
            HStack(spacing: 8 * scale) {
                Image(systemName: "scooter")
                    .font(.thmanyah(size: 11 * scale))
                    .foregroundStyle(Color(red: 0.086, green: 0.345, blue: 0.0))
                    .frame(width: 16 * scale, height: 16 * scale)

                Text(lang.tr("250 دج", "250 DA"))
                    .font(.thmanyah(size: 12 * scale, weight: .bold))
                    .foregroundStyle(.black)
            }

            separator

            Text(lang.tr("1.4 كم", "1.4 km"))
                .font(.thmanyah(size: 12 * scale))
                .foregroundStyle(subGray)
        }
    }

    private var separator: some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(subGray.opacity(0.6))
            .frame(width: 7 * scale, height: 1.5)
    }

    private var discountBadge: some View {
        Text(lang.tr("خصم 25% على عناصر مختارة", "25% off selected items"))
            .font(.thmanyah(size: 10 * scale, weight: .medium))
            .foregroundStyle(Color(red: 0.086, green: 0.345, blue: 0.0))
            .padding(.horizontal, 8 * scale)
            .padding(.vertical, 4 * scale)
            .background(
                Color(red: 0.54, green: 0.86, blue: 0.27),
                in: Capsule()
            )
    }
}

// MARK: - Model

private struct Restaurant: Identifiable {
    let id = UUID()
    let name: String
    let imageName: String?

    /// Five featured restaurants, each paired with a real food cover.
    static let sample: [Restaurant] = [
        Restaurant(name: "Pasta House — Hydra",            imageName: "RestaurantPasta"),
        Restaurant(name: "Avenger Burger — Pantai Chenang", imageName: "RestaurantBurger"),
        Restaurant(name: "Pizza Hut — Bab Ezzouar",        imageName: "RestaurantPizza"),
        Restaurant(name: "Halwiyat Al Mahdi — Sidi Yahia", imageName: "RestaurantSweets"),
        Restaurant(name: "KFC — Alger Centre",              imageName: "RestaurantChicken")
    ]
}

#Preview {
    ContentView()
        .environment(CartStore())
}
