import SwiftUI

/// Restaurant details screen.
/// Side margins are kept identical to the Home screen content margin (16 pt).
struct RestaurantDetailView: View {

    /// Horizontal margin — matches the Home screen content padding.
    private static let sideMargin: CGFloat = 16

    let restaurantName: String

    @Environment(\.dismiss) private var dismiss
    @Environment(CartStore.self) private var cart
    @State private var isFavorite = false
    @State private var fulfillmentMode: FulfillmentMode = .delivery
    @State private var selectedMenuItem: DetailMenuItem?
    @State private var showCart = false

    /// Currently active category — selecting a tab filters the visible items.
    @State private var selectedCategory: MenuCategory = .burgers
    /// Y position (in scroll content coords) of the inline header — drives
    /// when the sticky header overlay mounts.
    @State private var headerMinY: CGFloat = .greatestFiniteMagnitude
    /// Safe-area top inset captured from `GeometryReader` so the sticky
    /// header can sit exactly 8 pt below the back button.
    @State private var topSafeInset: CGFloat = 0

    private let menuItems = DetailMenuItem.sample

    /// Items shown right now — filtered by the selected tab.
    private var filteredItems: [DetailMenuItem] {
        menuItems.filter { $0.category == selectedCategory }
    }

    /// Anchor Y for the sticky header. Sits just under the floating back/heart
    /// buttons with only a 2 pt gap so the food grid below gets maximum
    /// vertical room to breathe.
    private var stickyAnchorY: CGFloat {
        topSafeInset + 4 /*top padding*/ + 40 /*button height*/ + 2 /*minimal gap*/
    }

    private var isStickyHeaderActive: Bool {
        headerMinY <= stickyAnchorY
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .top) {
                Color.white.ignoresSafeArea()

                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 0) {
                        heroImage

                        VStack(spacing: 24) {
                            InfoCard(restaurantName: restaurantName)
                                .padding(.top, -44)

                            // The inline header — same instance is mirrored
                            // by the sticky overlay above the scroll.
                            menuHeaderBlock
                                .background(
                                    GeometryReader { headerProxy in
                                        Color.clear
                                            .preference(
                                                key: MenuHeaderTopPreferenceKey.self,
                                                value: headerProxy.frame(in: .named("restaurantScroll")).minY
                                            )
                                    }
                                )
                                // Reserve space so the items below don't shift
                                // when the inline copy is visually hidden by
                                // the sticky overlay (we keep it in tree so
                                // the frame keeps reporting accurately).
                                .opacity(isStickyHeaderActive ? 0 : 1)

                            // Filtered items grid — content changes on tab
                            // tap, no scrolling.
                            filteredGrid
                        }
                        .padding(.horizontal, Self.sideMargin)
                        .padding(.bottom, 40)
                    }
                }
                .ignoresSafeArea(edges: .top)
                .coordinateSpace(name: "restaurantScroll")
                .onPreferenceChange(MenuHeaderTopPreferenceKey.self) { y in
                    headerMinY = y
                }

                topButtons
                    .padding(.horizontal, Self.sideMargin)
                    .padding(.top, 4)

                // Sticky header overlay — sits 8 pt below the back button.
                if isStickyHeaderActive {
                    stickyHeaderOverlay
                        .padding(.top, stickyAnchorY)
                        .transition(.opacity)
                }
            }
            .onAppear { topSafeInset = proxy.safeAreaInsets.top }
            .onChange(of: proxy.safeAreaInsets.top) { _, new in topSafeInset = new }
        }
        .animation(.easeOut(duration: 0.18), value: isStickyHeaderActive)
        .overlay(alignment: .bottomTrailing) {
            CartButton(count: cart.count, subtotal: cart.subtotal) { showCart = true }
                .padding(.trailing, Self.sideMargin)
                .padding(.bottom, 24)
                .zIndex(5)
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .fullScreenCover(item: $selectedMenuItem) { item in
            MenuCustomizationView(item: item, restaurantName: restaurantName)
        }
        .sheet(isPresented: $showCart) {
            CartView()
        }
    }

    // MARK: Menu header block (inline + sticky)

    /// "للطلب" title + underline tabs. Used twice: once inline inside the
    /// scroll, once as the floating sticky overlay.
    @ViewBuilder
    private var menuHeaderBlock: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("للطلب", "for the order"))
                .font(.thmanyah(size: 22, weight: .heavy))
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity, alignment: .leading)

            UnderlineTabsBar(
                categories: DetailMenuItem.orderedCategories,
                selected: selectedCategory,
                onSelect: { category in
                    withAnimation(.easeInOut(duration: 0.22)) {
                        selectedCategory = category
                    }
                }
            )
        }
    }

    private var stickyHeaderOverlay: some View {
        // Tighter vertical padding so the sticky band itself is shorter,
        // freeing more of the viewport for the food grid below it.
        menuHeaderBlock
            .padding(.horizontal, Self.sideMargin)
            .padding(.top, 6)
            .padding(.bottom, 6)
            .background(
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(Color.white.opacity(0.92))
            )
            .overlay(alignment: .bottom) {
                Divider().overlay(Color.black.opacity(0.06))
            }
            .frame(maxWidth: .infinity, alignment: .top)
    }

    /// Grid of menu items belonging to the currently selected category.
    /// Wrapped in a `Group` keyed by category id so SwiftUI cross-fades the
    /// content when the tap-driven filter changes — feels smoother than
    /// abrupt cell swaps.
    private var filteredGrid: some View {
        LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 14),
                GridItem(.flexible(), spacing: 14)
            ],
            spacing: 20
        ) {
            ForEach(filteredItems) { item in
                MenuItemCell(item: item) {
                    selectedMenuItem = item
                }
            }
        }
        .id(selectedCategory) // forces a clean re-render on tab change
        .transition(.opacity)
        .animation(.easeInOut(duration: 0.18), value: selectedCategory)
    }

    /// Full-width hero. The image is drawn as an overlay on a fixed-size
    /// container so its (oversized) intrinsic width can never affect layout.
    private var heroImage: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 250)
            .overlay {
                Image("RestaurantHero")
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
    }

    private var topButtons: some View {
        HStack(spacing: 10) {
            CircleGlassButton(systemName: "arrow.left") { dismiss() }

            Spacer(minLength: 0)

            CircleGlassButton(
                systemName: isFavorite ? "heart.fill" : "heart",
                tint: isFavorite ? .red : .white
            ) {
                isFavorite.toggle()
            }

            DeliveryPill(selection: $fulfillmentMode)
        }
    }
}

private enum FulfillmentMode: String {
    case delivery = "Delivery"
    case pickup = "Pickup"

    var symbolName: String {
        switch self {
        case .delivery: return "scooter"
        case .pickup: return "bag"
        }
    }
}

// MARK: - Top controls

private struct CircleGlassButton: View {
    let systemName: String
    var tint: Color = .white
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.thmanyah(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
        }
        .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: .circle)
    }
}

private struct DeliveryPill: View {
    @Environment(LanguageStore.self) private var lang

    @Binding var selection: FulfillmentMode

    var body: some View {
        Menu {
            Button {
                selection = .delivery
            } label: {
                Label("Delivery", systemImage: "scooter")
            }

            Button {
                selection = .pickup
            } label: {
                Label("Pickup", systemImage: "bag")
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: selection.symbolName)
                    .font(.thmanyah(size: 14, weight: .semibold))
                Text(selection.rawValue)
                    .font(.thmanyah(size: 15, weight: .bold))
                // Arabic flips the dropdown chevron to point left (reading direction).
                Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.down")
                    .font(.thmanyah(size: 10, weight: .bold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 40)
        }
        .modifier(DeliveryPillStyle())
    }
}

private struct DeliveryPillStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular.tint(.black.opacity(0.35)).interactive(), in: .capsule)
        } else {
            content
                .background(Color.black.opacity(0.35), in: Capsule(style: .continuous))
        }
    }
}

// MARK: - Info card

private struct InfoCard: View {
    @Environment(LanguageStore.self) private var lang

    let restaurantName: String

    private let accentGreen = Color(red: 0.13, green: 0.58, blue: 0.32)

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            // Thumbnail — image overlaid on a fixed-size container.
            Color.clear
                .frame(width: 94, height: 94)
                .overlay {
                    Image("MenuItem")
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .topLeading) {
                    Text("HOTDEALS")
                        .font(.thmanyah(size: 8.5, weight: .heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color(red: 0.96, green: 0.45, blue: 0.0), in: Capsule())
                        .padding(6)
                }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(restaurantName)
                        .font(.thmanyah(size: 21, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Image(systemName: "checkmark.seal.fill")
                        .font(.thmanyah(size: 15))
                        .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.95))
                }

                Text("Oasis Tower One, Dubai Sports City")
                    .font(.thmanyah(size: 14))
                    .foregroundStyle(Color(white: 0.55))
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Image(systemName: "star.fill")
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(Color(red: 0.984, green: 0.769, blue: 0.235))
                    Text("4.2")
                        .font(.thmanyah(size: 14, weight: .bold))
                        .foregroundStyle(.black)
                    Text("(112)")
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(Color(white: 0.5))
                }

                HStack(spacing: 6) {
                    Image(systemName: "scooter")
                        .font(.thmanyah(size: 13))
                        .foregroundStyle(accentGreen)
                    Text(lang.tr("250 دج", "250 DA"))
                        .font(.thmanyah(size: 14, weight: .semibold))
                        .foregroundStyle(.black)
                    Text(lang.tr("· 20 دقيقة", "· 20 min"))
                        .font(.thmanyah(size: 14))
                        .foregroundStyle(Color(white: 0.5))
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 14, x: 0, y: 6)
    }
}

// MARK: - Menu

// MARK: - Underline tabs bar (Uber Eats / Talabat pattern)

/// Horizontally scrolling underline tabs. The active tab is identified by an
/// animated underline bar that slides between positions via `matchedGeometryEffect`.
private struct UnderlineTabsBar: View {
    @Environment(LanguageStore.self) private var lang
    @Namespace private var underlineNS

    let categories: [MenuCategory]
    let selected: MenuCategory
    let onSelect: (MenuCategory) -> Void

    private let activeColor = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let inactiveColor = Color(white: 0.45)

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 22) {
                    ForEach(categories, id: \.self) { category in
                        tabButton(category)
                            .id(category)
                    }
                }
                .padding(.horizontal, 2)
            }
            .onChange(of: selected) { _, newValue in
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(newValue, anchor: .center)
                }
            }
        }
    }

    private func tabButton(_ category: MenuCategory) -> some View {
        let isSelected = category == selected
        return Button {
            onSelect(category)
        } label: {
            VStack(spacing: 8) {
                Text(category.title(lang))
                    .font(.thmanyah(size: 15, weight: .heavy))
                    .foregroundStyle(isSelected ? activeColor : inactiveColor)
                    .padding(.vertical, 4)

                ZStack {
                    // Inactive baseline so the underline area always has
                    // height (keeps the row vertically stable).
                    Capsule()
                        .fill(Color.clear)
                        .frame(height: 3)

                    if isSelected {
                        Capsule()
                            .fill(activeColor)
                            .frame(height: 3)
                            .matchedGeometryEffect(id: "underline", in: underlineNS)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: selected)
    }
}

// MARK: - Preference key for the inline header's Y position

private struct MenuHeaderTopPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

private struct MenuItemCell: View {
    let item: DetailMenuItem
    let onAddTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Image overlaid on a fixed-height, flexible-width container so
            // it can never push the cell wider than its grid column.
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 150)
                .overlay {
                    Image(item.imageName)
                        .resizable()
                        .scaledToFill()
                }
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Button(action: onAddTap) {
                        Image(systemName: "plus")
                            .font(.thmanyah(size: 17, weight: .bold))
                            .foregroundStyle(Color(red: 0.086, green: 0.345, blue: 0.0))
                            .frame(width: 38, height: 38)
                            .background(Color(red: 0.804, green: 1.0, blue: 0.004), in: Circle())
                            .shadow(color: .black.opacity(0.22), radius: 4, x: 0, y: 2)
                    }
                    .buttonStyle(.plain)
                    .padding(8)
                }

            Text(item.name)
                .font(.thmanyah(size: 15, weight: .semibold))
                .foregroundStyle(.black)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text(item.formattedPrice)
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
        }
    }
}

// MARK: - Model

private struct DetailMenuItem: Identifiable {
    let id: String
    let name: String
    let basePrice: Int
    let imageName: String
    let summary: String
    let category: MenuCategory
    let modifierGroups: [CustomizationGroup]

    var formattedPrice: String {
        PriceFormatter.string(basePrice)
    }

    static let sample: [DetailMenuItem] = [
        // Burgers
        DetailMenuItem(
            id: "crispy-cucumber",
            name: "Crispy Cucumber Chicken Burger",
            basePrice: 890,
            imageName: "MenuItem1",
            summary: "Crispy chicken fillet, cucumber ribbons and herb aioli in a soft sesame bun.",
            category: .burgers,
            modifierGroups: CustomizationGroup.defaultGroups
        ),
        DetailMenuItem(
            id: "lucien-mushroom",
            name: "Lucien Mushroom Melt Burger",
            basePrice: 980,
            imageName: "MenuItem2",
            summary: "Savory mushroom patty, melted cheese and roasted tomato with a creamy signature sauce.",
            category: .burgers,
            modifierGroups: CustomizationGroup.defaultGroups
        ),
        DetailMenuItem(
            id: "gabin-potato",
            name: "Gabin Potato Galette Burger",
            basePrice: 1_050,
            imageName: "MenuItem3",
            summary: "Golden potato galette layered with gooey cheese and crispy shallots.",
            category: .burgers,
            modifierGroups: CustomizationGroup.defaultGroups
        ),
        DetailMenuItem(
            id: "roasted-pepper",
            name: "Roasted Pepper Chicken Burger",
            basePrice: 910,
            imageName: "MenuItem4",
            summary: "Breaded chicken burger finished with roasted peppers, melted cheese and creamy mayo.",
            category: .burgers,
            modifierGroups: CustomizationGroup.defaultGroups
        ),
        // Sides
        DetailMenuItem(
            id: "classic-fries-large",
            name: "Truffle Parmesan Fries",
            basePrice: 420,
            imageName: "MenuItem3",
            summary: "Crispy hand-cut fries dusted with parmesan and truffle oil.",
            category: .sides,
            modifierGroups: []
        ),
        DetailMenuItem(
            id: "chicken-wings-6",
            name: "Buffalo Chicken Wings (6 pc)",
            basePrice: 680,
            imageName: "MenuItem4",
            summary: "Six smoky buffalo wings served with blue cheese dip.",
            category: .sides,
            modifierGroups: []
        ),
        DetailMenuItem(
            id: "onion-rings",
            name: "Beer-Battered Onion Rings",
            basePrice: 380,
            imageName: "MenuItem5",
            summary: "Golden onion rings in a crispy beer batter.",
            category: .sides,
            modifierGroups: []
        ),
        // Drinks
        DetailMenuItem(
            id: "coca-cola",
            name: "Coca-Cola",
            basePrice: 180,
            imageName: "MenuItem2",
            summary: "Chilled 330ml can.",
            category: .drinks,
            modifierGroups: []
        ),
        DetailMenuItem(
            id: "orange-juice",
            name: "Fresh Orange Juice",
            basePrice: 240,
            imageName: "MenuItem1",
            summary: "Squeezed daily from local oranges.",
            category: .drinks,
            modifierGroups: []
        ),
        DetailMenuItem(
            id: "mineral-water",
            name: "Mineral Water 500ml",
            basePrice: 90,
            imageName: "MenuItem6",
            summary: "Still spring water.",
            category: .drinks,
            modifierGroups: []
        ),
        // Desserts
        DetailMenuItem(
            id: "chocolate-brownie",
            name: "Warm Chocolate Brownie",
            basePrice: 380,
            imageName: "MenuItem3",
            summary: "Fudgy chocolate brownie served warm with vanilla ice cream.",
            category: .desserts,
            modifierGroups: []
        ),
        DetailMenuItem(
            id: "vanilla-icecream",
            name: "Vanilla Ice Cream",
            basePrice: 260,
            imageName: "MenuItem5",
            summary: "Two scoops of creamy madagascar vanilla.",
            category: .desserts,
            modifierGroups: []
        )
    ]

    /// Distinct categories in the order they first appear in `sample`.
    static var orderedCategories: [MenuCategory] {
        var seen = Set<MenuCategory>()
        return sample.compactMap { item in
            guard !seen.contains(item.category) else { return nil }
            seen.insert(item.category)
            return item.category
        }
    }
}

enum MenuCategory: String, CaseIterable, Hashable {
    case burgers, sides, drinks, desserts

    func title(_ lang: LanguageStore) -> String {
        switch self {
        case .burgers:  return lang.tr("البرغر", "Burgers")
        case .sides:    return lang.tr("المقبلات", "Sides")
        case .drinks:   return lang.tr("المشروبات", "Drinks")
        case .desserts: return lang.tr("الحلويات", "Desserts")
        }
    }

    var icon: String {
        switch self {
        case .burgers:  return "fork.knife"
        case .sides:    return "leaf.fill"
        case .drinks:   return "cup.and.saucer.fill"
        case .desserts: return "birthday.cake.fill"
        }
    }
}

private struct CustomizationGroup: Identifiable {
    let id: String
    let title: String
    let rule: SelectionRule
    let options: [CustomizationOption]

    var badgeTitle: String {
        switch rule {
        case .singleRequired:
            return tr("اختر 1", "Choose 1")
        case .singleOptional:
            return tr("اختياري", "Optional")
        }
    }

    static var defaultGroups: [CustomizationGroup] { [
        CustomizationGroup(
            id: "side",
            title: tr("اختر الطبق الجانبي", "Choose a side"),
            rule: .singleRequired,
            options: [
                CustomizationOption(id: "classic-fries", name: tr("بطاطس كلاسيك", "Classic Fries"), priceDelta: 0),
                CustomizationOption(id: "potato-wedges", name: tr("ودجز البطاطس", "Potato Wedges"), priceDelta: 80),
                CustomizationOption(id: "corn-salad", name: tr("سلطة ذرة حلوة", "Sweet Corn Salad"), priceDelta: 60)
            ]
        ),
        CustomizationGroup(
            id: "drink",
            title: tr("اختر المشروب", "Choose a drink"),
            rule: .singleRequired,
            options: [
                CustomizationOption(id: "cola", name: tr("كوكاكولا", "Coca-Cola"), priceDelta: 60),
                CustomizationOption(id: "cola-zero", name: tr("كوكاكولا زيرو", "Coca-Cola Zero"), priceDelta: 60),
                CustomizationOption(id: "sprite", name: tr("سبرايت", "Sprite"), priceDelta: 60),
                CustomizationOption(id: "water", name: tr("ماء", "Water"), priceDelta: 0)
            ]
        ),
        CustomizationGroup(
            id: "sauce",
            title: tr("أضف صوص", "Add sauce"),
            rule: .singleOptional,
            options: [
                CustomizationOption(id: "none", name: tr("بدون صوص إضافي", "Without extra sauce"), priceDelta: 0),
                CustomizationOption(id: "garlic-aioli", name: tr("أيولي بالثوم", "Garlic Aioli"), priceDelta: 30),
                CustomizationOption(id: "smoky-chili", name: tr("تشيزلي مدخن", "Smoky Cheesy"), priceDelta: 35),
                CustomizationOption(id: "truffle-mayo", name: tr("مايونيز ترافل", "Truffle Mayo"), priceDelta: 45)
            ]
        )
    ] }
}

private struct CustomizationOption: Identifiable {
    let id: String
    let name: String
    let priceDelta: Int

    var formattedDelta: String? {
        guard priceDelta > 0 else { return nil }
        return "+\(PriceFormatter.string(priceDelta))"
    }
}

private enum SelectionRule {
    case singleRequired
    case singleOptional
}

private enum PriceFormatter {
    private static let formatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter
    }()

    static func string(_ amount: Int) -> String {
        let value = formatter.string(from: NSNumber(value: amount)) ?? "\(amount)"
        return "\(value) DA"
    }
}

// MARK: - Customization Overlay

private struct MenuCustomizationView: View {
    @Environment(LanguageStore.self) private var lang

    let item: DetailMenuItem
    let restaurantName: String

    @Environment(\.dismiss) private var dismiss
    @Environment(CartStore.self) private var cart
    @FocusState private var noteFocused: Bool
    @State private var note = ""
    @State private var quantity = 1
    @State private var selectedOptionIDs: [String: String]

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)

    init(item: DetailMenuItem, restaurantName: String) {
        self.item = item
        self.restaurantName = restaurantName
        _selectedOptionIDs = State(initialValue: [:])
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.white.ignoresSafeArea()

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    heroSection
                    detailsSection
                }
                .padding(.bottom, 28)
            }
            .ignoresSafeArea(edges: .top)
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom) {
                bottomBar
            }

            topBar
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
        .toolbar(.hidden, for: .navigationBar)
        .interactiveDismissDisabled()
    }

    /// Full-width hero. The image is drawn as an overlay on a fixed-size
    /// container so its (oversized) intrinsic width can never affect layout.
    private var heroSection: some View {
        Color.clear
            .frame(maxWidth: .infinity)
            .frame(height: 320)
            .overlay {
                Image(item.imageName)
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [.clear, .black.opacity(0.18)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                .frame(height: 120)
            }
    }

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 22) {
            titleBlock

            ForEach(item.modifierGroups) { group in
                CustomizationGroupSection(
                    group: group,
                    selectedOptionID: Binding(
                        get: { selectedOptionIDs[group.id] },
                        set: { selectedOptionIDs[group.id] = $0 }
                    ),
                    accentGreen: accentGreen,
                    darkGreen: darkGreen
                )
            }

            noteSection
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var topBar: some View {
        HStack {
            CircleGlassButton(systemName: "xmark", tint: .white) {
                dismiss()
            }

            Spacer()

            ShareLink(item: "\(item.name) • \(restaurantName)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.thmanyah(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
            }
            .glassEffect(.regular.tint(.black.opacity(0.28)).interactive(), in: .circle)
        }
    }

    private var titleBlock: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(item.name)
                    .font(.thmanyahBold(24))
                    .foregroundStyle(.black)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                Text(item.summary)
                    .font(.thmanyah(14))
                    .foregroundStyle(Color(white: 0.5))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .layoutPriority(1)
            .frame(maxWidth: .infinity, alignment: .leading)

            Spacer(minLength: 0)

            VStack(alignment: .trailing, spacing: 4) {
                Text(item.formattedPrice)
                    .font(.thmanyahBold(22))
                    .foregroundStyle(.black)
                Text(lang.tr("السعر الأساسي", "Base price"))
                    .font(.thmanyahMedium(14))
                    .foregroundStyle(Color(white: 0.55))
            }
            .fixedSize(horizontal: true, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var noteSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(lang.tr("ملاحظة للمطعم", "Note for restaurant"))
                    .font(.thmanyahBold(18))
                    .foregroundStyle(.black)
                Spacer()
                Text(lang.tr("اختياري", "Optional"))
                    .font(.thmanyahMedium(12))
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(accentGreen.opacity(0.18), in: Capsule())
            }

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color(red: 0.975, green: 0.981, blue: 0.966))
                    .overlay {
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .stroke(accentGreen.opacity(0.35), lineWidth: 1)
                    }

                TextEditor(text: $note)
                    .font(.thmanyah(15))
                    .foregroundStyle(.black)
                    .focused($noteFocused)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(minHeight: 108)

                if note.isEmpty {
                    Text(lang.tr("أضف الحساسية أو تفضيلات الصوص أو أي ملاحظة يحتاجها المطعم.", "Add allergies, sauce preferences, or any note for the restaurant."))
                        .font(.thmanyah(14))
                        .foregroundStyle(Color(white: 0.68))
                        .padding(.horizontal, 18)
                        .padding(.vertical, 20)
                        .allowsHitTesting(false)
                }
            }
            .frame(minHeight: 108)
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            QuantityStepper(
                quantity: $quantity,
                accentGreen: accentGreen,
                darkGreen: darkGreen
            )
            .fixedSize(horizontal: true, vertical: false)

            Button {
                addToCart()
            } label: {
                Text(buttonTitle)
                    .font(.thmanyahBold(15))
                    .foregroundStyle(canAddToBasket ? .black : Color(white: 0.72))
                    .frame(maxWidth: .infinity)
                    .frame(height: 58)
                    .background(
                        canAddToBasket ? accentGreen : Color(red: 0.94, green: 0.94, blue: 0.94),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous)
                    )
            }
            .disabled(!canAddToBasket)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 10)
        .background(.white)
        .overlay(alignment: .top) {
            Divider()
                .overlay(Color.black.opacity(0.04))
        }
    }

    private var requiredGroups: [CustomizationGroup] {
        item.modifierGroups.filter { $0.rule == .singleRequired }
    }

    private var canAddToBasket: Bool {
        requiredGroups.allSatisfy { selectedOptionIDs[$0.id] != nil }
    }

    private var selectedExtras: Int {
        item.modifierGroups.reduce(0) { partialResult, group in
            guard
                let selectedID = selectedOptionIDs[group.id],
                let option = group.options.first(where: { $0.id == selectedID })
            else {
                return partialResult
            }

            return partialResult + option.priceDelta
        }
    }

    private var totalPrice: Int {
        (item.basePrice + selectedExtras) * quantity
    }

    private var buttonTitle: String {
        "أضف \(quantity) إلى السلة • \(PriceFormatter.string(totalPrice))"
    }

    private func addToCart() {
        guard canAddToBasket else { return }

        let selectedOptions = item.modifierGroups.compactMap { group -> String? in
            guard
                let selectedID = selectedOptionIDs[group.id],
                let option = group.options.first(where: { $0.id == selectedID }),
                option.id != "none"
            else {
                return nil
            }
            return option.name
        }

        let allOptions = ([note.trimmingCharacters(in: .whitespacesAndNewlines)].filter { !$0.isEmpty } + selectedOptions)
            .joined(separator: " • ")

        cart.add(
            CartItem(
                name: item.name,
                imageName: item.imageName,
                unitPrice: item.basePrice + selectedExtras,
                quantity: quantity,
                options: allOptions
            )
        )
        dismiss()
    }
}

private struct CustomizationGroupSection: View {
    let group: CustomizationGroup
    @Binding var selectedOptionID: String?
    let accentGreen: Color
    let darkGreen: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(group.title)
                    .font(.thmanyahBold(18))
                    .foregroundStyle(.black)
                Spacer()
                Text(group.badgeTitle)
                    .font(.thmanyahMedium(12))
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(accentGreen.opacity(0.18), in: Capsule())
            }
            .padding(.bottom, 10)

            VStack(spacing: 0) {
                ForEach(Array(group.options.enumerated()), id: \.element.id) { index, option in
                    Button {
                        selectedOptionID = option.id
                    } label: {
                        HStack(spacing: 14) {
                            RadioIndicator(
                                isSelected: selectedOptionID == option.id,
                                accentGreen: accentGreen,
                                darkGreen: darkGreen
                            )

                            Text(option.name)
                                .font(.thmanyahMedium(16))
                                .foregroundStyle(.black)
                                .multilineTextAlignment(.leading)

                            Spacer(minLength: 12)

                            if let price = option.formattedDelta {
                                Text(price)
                                    .font(.thmanyahMedium(15))
                                    .foregroundStyle(Color(white: 0.35))
                            }
                        }
                        .contentShape(.rect)
                        .padding(.vertical, 18)
                        .padding(.horizontal, 2)
                    }
                    .buttonStyle(.plain)

                    if index < group.options.count - 1 {
                        Divider()
                            .overlay(Color.black.opacity(0.05))
                    }
                }
            }
        }
    }
}

private struct RadioIndicator: View {
    let isSelected: Bool
    let accentGreen: Color
    let darkGreen: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(isSelected ? darkGreen : Color(white: 0.82), lineWidth: 2)
                .frame(width: 22, height: 22)

            if isSelected {
                Circle()
                    .fill(accentGreen)
                    .frame(width: 14, height: 14)
                    .overlay {
                        Image(systemName: "checkmark")
                            .font(.thmanyah(size: 8, weight: .bold))
                            .foregroundStyle(darkGreen)
                    }
            }
        }
    }
}

private struct QuantityStepper: View {
    @Binding var quantity: Int
    let accentGreen: Color
    let darkGreen: Color

    var body: some View {
        HStack(spacing: 10) {
            stepperButton(systemName: "minus") {
                quantity = max(1, quantity - 1)
            }

            Text("\(quantity)")
                .font(.thmanyahBold(18))
                .foregroundStyle(.black)
                .frame(minWidth: 26)

            stepperButton(systemName: "plus") {
                quantity += 1
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 58)
        .background(Color(red: 0.975, green: 0.981, blue: 0.966), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(accentGreen.opacity(0.45), lineWidth: 1)
        }
    }

    private func stepperButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.thmanyah(size: 15, weight: .bold))
                .foregroundStyle(darkGreen)
                .frame(width: 34, height: 34)
                .background(accentGreen, in: Circle())
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    NavigationStack {
        RestaurantDetailView(restaurantName: "Mizu Muhammad Seafood")
    }
}
