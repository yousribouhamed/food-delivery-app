import SwiftUI

struct MainTabView: View {
    @Environment(LanguageStore.self) private var lang

    @State private var cart = CartStore()
    @State private var tracking = OrderTrackingStore()
    @State private var addresses = AddressStore()

    var body: some View {
        TabView {
            Tab(lang.tr("الرئيسية", "Home"), systemImage: "house.fill") {
                ContentView()
            }

            Tab(lang.tr("البحث", "Search"), systemImage: "magnifyingglass") {
                ComingSoonTab(
                    title: lang.tr("البحث", "Search"),
                    systemImage: "magnifyingglass",
                    message: lang.tr(
                        "ابحث عن مطاعم وأطباق بالقرب منك.",
                        "Find restaurants and dishes near you."
                    )
                )
            }

            Tab(lang.tr("طلباتي", "Orders"), systemImage: "bag.fill") {
                OrderHistoryView()
            }

            Tab(lang.tr("حسابي", "Account"), systemImage: "person.crop.circle.fill") {
                AccountView()
            }
        }
        .tint(Color(red: 0.13, green: 0.58, blue: 0.32))
        .environment(cart)
        .environment(tracking)
        .environment(addresses)
        .environment(\.layoutDirection, lang.current.layoutDirection)
        .environment(\.locale, lang.current.locale)
    }
}

private struct ComingSoonTab: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.thmanyah(size: 46, weight: .regular))
                .foregroundStyle(Color(red: 0.345, green: 0.78, blue: 0.13))

            Text(title)
                .font(.thmanyah(size: 22, weight: .bold))
                .foregroundStyle(.black)

            Text(message)
                .font(.thmanyah(size: 15))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.white)
    }
}

#Preview {
    MainTabView()
        .environment(LanguageStore())
}
