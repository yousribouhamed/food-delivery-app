import SwiftUI
import MapKit
import CoreLocation

/// Address picker presented from the home top-bar.
/// Same information architecture as the previous picker (current location,
/// recent, saved) but now matches the app's card-based design system and
/// uses the real `AddressStore` + live MapKit map for "Add new".
struct LocationPickerView: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(AddressStore.self) private var addressStore
    @Environment(\.dismiss) private var dismiss

    var onSelect: (String) -> Void = { _ in }

    @State private var query = ""
    @State private var locationProbe = LocationProbe()
    @State private var goToAddNew = false
    @State private var lookupTask: Task<Void, Never>?
    @State private var detectedLocationLabel: String?
    @State private var isDetecting = false
    @State private var searchResults: [SearchHit] = []
    @State private var searchTask: Task<Void, Never>?
    @State private var isSearching = false

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    private let recents: [RecentSuggestion] = RecentSuggestion.seed

    private var filteredSavedAddresses: [SavedAddressEntry] {
        guard !query.isEmpty else { return addressStore.entries }
        let q = query.lowercased()
        return addressStore.entries.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    private var filteredRecents: [RecentSuggestion] {
        guard !query.isEmpty else { return recents }
        let q = query.lowercased()
        return recents.filter {
            $0.title.lowercased().contains(q) || $0.subtitle.lowercased().contains(q)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 14) {
                    searchField
                    quickActionsRow
                    // Search results take precedence when the user is searching.
                    if !query.isEmpty {
                        searchResultsSection
                    } else {
                        if !filteredSavedAddresses.isEmpty {
                            savedSection
                        }
                        if !filteredRecents.isEmpty {
                            recentsSection
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 32)
            }
            .background(Color(white: 0.965))
            .navigationTitle(lang.tr("اختيار العنوان", "Choose address"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("إلغاء", "Cancel")) { dismiss() }
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(darkGreen)
                }
            }
            .navigationDestination(isPresented: $goToAddNew) {
                NewLocationMapScreen { entry in
                    addressStore.add(entry)
                    onSelect(entry.title)
                    dismiss()
                }
            }
        }
        // fullScreenCover doesn't inherit layoutDirection — re-apply.
        .environment(\.layoutDirection, lang.current.layoutDirection)
        .environment(\.locale, lang.current.locale)
        .onChange(of: locationProbe.coordinate?.latitude) { _, _ in
            guard let coord = locationProbe.coordinate else { return }
            isDetecting = false
            reverseGeocodeForLabel(coord)
        }
        .onChange(of: query) { _, newValue in
            runSearch(for: newValue)
        }
    }

    // MARK: Horizontal quick-action row

    private var quickActionsRow: some View {
        HStack(spacing: 10) {
            compactActionCard(
                icon: "location.fill",
                tint: darkGreen,
                title: lang.tr("موقعي الحالي", "Current location"),
                spinning: isDetecting,
                action: {
                    isDetecting = true
                    locationProbe.requestOnce()
                }
            )

            compactActionCard(
                icon: "map.fill",
                tint: accentGreen,
                title: lang.tr("اختر من الخريطة", "Pick on map"),
                spinning: false,
                action: { goToAddNew = true }
            )
        }
    }

    private func compactActionCard(
        icon: String,
        tint: Color,
        title: String,
        spinning: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Group {
                    if spinning {
                        ProgressView()
                            .tint(.white)
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: icon)
                            .font(.system(size: 14, weight: .heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: 34, height: 34)
                .background(tint, in: Circle())

                Text(title)
                    .font(.thmanyah(size: 13, weight: .heavy))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 58)
            .frame(maxWidth: .infinity)
            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Search results section

    @ViewBuilder
    private var searchResultsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                sectionTitle(lang.tr("نتائج البحث", "Search results"))
                if isSearching {
                    ProgressView().tint(.secondary).scaleEffect(0.7)
                }
                Spacer()
            }

            // Pinned matches from saved + recents first (instant), then
            // live MKLocalSearch hits below.
            if !filteredSavedAddresses.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(filteredSavedAddresses.enumerated()), id: \.element.id) { i, entry in
                        savedRow(entry)
                        if i < filteredSavedAddresses.count - 1 {
                            Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                        }
                    }
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
            }

            if !filteredRecents.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(filteredRecents.enumerated()), id: \.element.id) { i, recent in
                        recentRow(recent)
                        if i < filteredRecents.count - 1 {
                            Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                        }
                    }
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
            }

            if !searchResults.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(searchResults.enumerated()), id: \.element.id) { i, hit in
                        searchHitRow(hit)
                        if i < searchResults.count - 1 {
                            Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                        }
                    }
                }
                .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
            }

            if !isSearching &&
               filteredSavedAddresses.isEmpty &&
               filteredRecents.isEmpty &&
               searchResults.isEmpty {
                emptyResults
            }
        }
    }

    private func searchHitRow(_ hit: SearchHit) -> some View {
        Button {
            onSelect(hit.title)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "mappin.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color(red: 0.16, green: 0.55, blue: 0.95), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(hit.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    Text(hit.subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
                Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.secondary)
            TextField(lang.tr("ابحث عن عنوان أو مكان", "Search address or place"), text: $query)
                .font(.thmanyah(size: 15))
                .foregroundStyle(.black)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 48)
        .background(.white, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
    }

    // MARK: Saved addresses

    private var savedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(lang.tr("العناوين المحفوظة", "Saved addresses"))
            VStack(spacing: 0) {
                ForEach(Array(filteredSavedAddresses.enumerated()), id: \.element.id) { i, entry in
                    savedRow(entry)
                    if i < filteredSavedAddresses.count - 1 {
                        Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                    }
                }
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
    }

    private func savedRow(_ entry: SavedAddressEntry) -> some View {
        Button {
            onSelect(entry.title)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: entry.label.iconName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(darkGreen)
                    .frame(width: 36, height: 36)
                    .background(surfaceTint, in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(entry.title)
                            .font(.thmanyah(size: 15, weight: .heavy))
                            .foregroundStyle(.black)
                            .lineLimit(1)
                        Text(entry.label.displayName(lang))
                            .font(.thmanyah(size: 10, weight: .heavy))
                            .foregroundStyle(darkGreen)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(surfaceTint, in: Capsule())
                    }
                    Text(entry.subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: Recents

    private var recentsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(lang.tr("الأخيرة", "Recent"))
            VStack(spacing: 0) {
                ForEach(Array(filteredRecents.enumerated()), id: \.element.id) { i, recent in
                    recentRow(recent)
                    if i < filteredRecents.count - 1 {
                        Divider().overlay(Color.black.opacity(0.05)).padding(.leading, 56)
                    }
                }
            }
            .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
        }
    }

    private func recentRow(_ recent: RecentSuggestion) -> some View {
        Button {
            onSelect(recent.title)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "clock.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 36)
                    .background(Color(white: 0.95), in: Circle())

                VStack(alignment: .leading, spacing: 2) {
                    Text(recent.title)
                        .font(.thmanyah(size: 15, weight: .heavy))
                        .foregroundStyle(.black)
                        .lineLimit(1)
                    Text(recent.subtitle)
                        .font(.thmanyah(size: 12))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: lang.current.isRTL ? "chevron.left" : "chevron.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.thmanyah(size: 13, weight: .heavy))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 4)
    }

    private var emptyResults: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 32))
                .foregroundStyle(.secondary)
            Text(lang.tr("لا توجد نتائج", "No results"))
                .font(.thmanyah(size: 15, weight: .heavy))
                .foregroundStyle(.black)
            Text(lang.tr("جرّب البحث باسم آخر أو أضف عنواناً جديداً.", "Try a different search or add a new address."))
                .font(.thmanyah(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 6, y: 2)
    }

    // MARK: Helpers

    private func runSearch(for text: String) {
        searchTask?.cancel()
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            searchResults = []
            isSearching = false
            return
        }
        isSearching = true

        searchTask = Task {
            // Small debounce so we don't fire on every keystroke.
            try? await Task.sleep(nanoseconds: 280_000_000)
            if Task.isCancelled { return }

            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = trimmed
            request.resultTypes = [.address, .pointOfInterest]
            // Bias around the device-known region so results feel local; if
            // no location yet, default to a reasonable city center.
            if let coord = locationProbe.coordinate {
                request.region = MKCoordinateRegion(
                    center: coord,
                    span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
                )
            } else {
                request.region = MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: 36.7538, longitude: 3.0588),
                    span: MKCoordinateSpan(latitudeDelta: 0.5, longitudeDelta: 0.5)
                )
            }

            do {
                let response = try await MKLocalSearch(request: request).start()
                if Task.isCancelled { return }
                let hits: [SearchHit] = response.mapItems.prefix(10).compactMap { item in
                    let name = item.name ?? ""
                    let placemark = item.placemark
                    let subtitle: String = {
                        let parts = [
                            placemark.thoroughfare,
                            placemark.subLocality,
                            placemark.locality,
                            placemark.country
                        ].compactMap { $0 }
                        return parts.joined(separator: ", ")
                    }()
                    guard !name.isEmpty else { return nil }
                    return SearchHit(
                        title: name,
                        subtitle: subtitle,
                        coordinate: placemark.coordinate
                    )
                }
                await MainActor.run {
                    self.searchResults = hits
                    self.isSearching = false
                }
            } catch {
                await MainActor.run {
                    self.searchResults = []
                    self.isSearching = false
                }
            }
        }
    }

    private func reverseGeocodeForLabel(_ coord: CLLocationCoordinate2D) {
        lookupTask?.cancel()
        lookupTask = Task {
            let geocoder = CLGeocoder()
            let location = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(location)
                guard !Task.isCancelled, let place = placemarks.first else { return }
                let label = place.name ?? [place.thoroughfare, place.locality]
                    .compactMap { $0 }
                    .joined(separator: ", ")
                await MainActor.run {
                    detectedLocationLabel = label
                    // Auto-pick after detection for a one-tap flow.
                    onSelect(label)
                    dismiss()
                }
            } catch { /* keep card on screen */ }
        }
    }
}

// MARK: - Search hit (MKLocalSearch result)

private struct SearchHit: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let subtitle: String
    let coordinate: CLLocationCoordinate2D

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: SearchHit, rhs: SearchHit) -> Bool { lhs.id == rhs.id }
}

// MARK: - Recent suggestion model

private struct RecentSuggestion: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String

    static let seed: [RecentSuggestion] = [
        RecentSuggestion(
            title: "Langkawi International Airport",
            subtitle: "Jalan Lapangan Terbang, Padang Matsirat"
        ),
        RecentSuggestion(
            title: "Cenang Mall",
            subtitle: "Jalan Pantai Chenang, Kampung Lubok Buaya"
        ),
        RecentSuggestion(
            title: "Hospital Langkawi",
            subtitle: "Jalan Padang Matsirat, Ulu Melaka"
        ),
        RecentSuggestion(
            title: "Telaga Tujuh Waterfall",
            subtitle: "Jalan Telaga Tujuh, Padang Matsirat"
        )
    ]
}

// MARK: - Add-new-from-map screen (full map)

/// Standalone map screen used by `LocationPickerView` — drops a pinned map
/// where the user can drag the camera, then save the selection.
/// Mirrors the logic from `AddAddressScreen` but is callback-based so the
/// picker can immediately apply the new address as the active delivery target.
private struct NewLocationMapScreen: View {
    @Environment(LanguageStore.self) private var lang
    @Environment(\.dismiss) private var dismiss

    var onSave: (SavedAddressEntry) -> Void

    @State private var probe = LocationProbe()
    @State private var camera: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 6.3175, longitude: 99.7350),
            span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
        )
    )
    @State private var pinned = CLLocationCoordinate2D(latitude: 6.3175, longitude: 99.7350)
    @State private var addressTitle = ""
    @State private var addressSubtitle = ""
    @State private var label: SavedAddressEntry.Label = .home
    @State private var isLocating = false
    @State private var lookupTask: Task<Void, Never>?

    private let accentGreen = Color(red: 0.345, green: 0.898, blue: 0.0)
    private let darkGreen = Color(red: 0.086, green: 0.345, blue: 0.0)
    private let surfaceTint = Color(red: 0.945, green: 0.992, blue: 0.92)

    var body: some View {
        VStack(spacing: 0) {
            mapBlock
            formBlock
        }
        .background(Color(white: 0.965))
        .navigationTitle(lang.tr("اختر على الخريطة", "Pick on map"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { reverse(pinned) }
        .onChange(of: probe.coordinate?.latitude) { _, _ in
            guard let coord = probe.coordinate else { return }
            isLocating = false
            recenter(on: coord)
        }
    }

    private var mapBlock: some View {
        ZStack {
            Map(position: $camera, interactionModes: [.pan, .zoom])
                .mapStyle(.standard(elevation: .realistic))
                .onMapCameraChange(frequency: .onEnd) { ctx in
                    pinned = ctx.camera.centerCoordinate
                    reverse(pinned)
                }

            VStack(spacing: 4) {
                Image(systemName: "mappin")
                    .font(.system(size: 32, weight: .black))
                    .foregroundStyle(darkGreen)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                Circle()
                    .fill(darkGreen.opacity(0.25))
                    .frame(width: 12, height: 6)
                    .offset(y: -2)
            }
            .offset(y: -16)
            .allowsHitTesting(false)

            VStack {
                Spacer()
                Button(action: {
                    isLocating = true
                    probe.requestOnce()
                }) {
                    HStack(spacing: 8) {
                        if isLocating {
                            ProgressView().tint(darkGreen).scaleEffect(0.85)
                        } else {
                            Image(systemName: "location.fill")
                                .font(.system(size: 14, weight: .heavy))
                        }
                        Text(lang.tr("استخدم موقعي الحالي", "Use current location"))
                            .font(.thmanyah(size: 14, weight: .heavy))
                    }
                    .foregroundStyle(darkGreen)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
                .glassEffect(.regular.tint(.white).interactive(), in: .capsule)
                .padding(.bottom, 12)
            }
        }
        .frame(height: 320)
    }

    private var formBlock: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                addressField
                labelPicker
                Button(action: save) {
                    Text(lang.tr("استخدم هذا العنوان", "Use this address"))
                        .font(.thmanyah(size: 16, weight: .heavy))
                        .foregroundStyle(darkGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(accentGreen, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(addressTitle.isEmpty)
                .opacity(addressTitle.isEmpty ? 0.5 : 1)
            }
            .padding(16)
        }
    }

    private var addressField: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("العنوان الكامل", "Full address"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                TextField(lang.tr("اسم المكان", "Place name"), text: $addressTitle)
                    .font(.thmanyah(size: 16, weight: .heavy))
                    .foregroundStyle(.black)
                Divider().overlay(Color.black.opacity(0.06))
                TextField(
                    lang.tr("الشارع، الحي، المدينة", "Street, neighborhood, city"),
                    text: $addressSubtitle,
                    axis: .vertical
                )
                .font(.thmanyah(size: 14))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }
            .padding(14)
            .background(.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
    }

    private var labelPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(lang.tr("تسمية العنوان", "Label"))
                .font(.thmanyah(size: 12, weight: .heavy))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                ForEach(SavedAddressEntry.Label.allCases, id: \.self) { option in
                    let isSelected = label == option
                    Button {
                        withAnimation(.easeInOut(duration: 0.15)) { label = option }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: option.iconName)
                                .font(.system(size: 13, weight: .semibold))
                            Text(option.displayName(lang))
                                .font(.thmanyah(size: 14, weight: .heavy))
                        }
                        .foregroundStyle(isSelected ? darkGreen : .black)
                        .padding(.horizontal, 14)
                        .frame(height: 42)
                        .frame(maxWidth: .infinity)
                        .background(
                            isSelected ? accentGreen : Color(white: 0.97),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(isSelected ? darkGreen : Color.clear, lineWidth: 1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func recenter(on coord: CLLocationCoordinate2D) {
        withAnimation(.easeInOut(duration: 0.35)) {
            camera = .region(MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.005, longitudeDelta: 0.005)
            ))
        }
        pinned = coord
        reverse(coord)
    }

    private func reverse(_ coord: CLLocationCoordinate2D) {
        lookupTask?.cancel()
        lookupTask = Task {
            let geocoder = CLGeocoder()
            let loc = CLLocation(latitude: coord.latitude, longitude: coord.longitude)
            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(loc)
                guard !Task.isCancelled, let p = placemarks.first else { return }
                await MainActor.run {
                    addressTitle = p.name ?? p.thoroughfare ?? lang.tr("موقع محدد", "Selected location")
                    addressSubtitle = [p.thoroughfare, p.subLocality, p.locality, p.country]
                        .compactMap { $0 }.joined(separator: ", ")
                }
            } catch { /* offline — leave fields */ }
        }
    }

    private func save() {
        let entry = SavedAddressEntry(
            label: label,
            title: addressTitle.isEmpty
                ? lang.tr("موقع محدد", "Selected location")
                : addressTitle,
            subtitle: addressSubtitle,
            latitude: pinned.latitude,
            longitude: pinned.longitude
        )
        onSave(entry)
        dismiss()
    }
}

#Preview {
    LocationPickerView()
        .environment(LanguageStore())
        .environment(AddressStore())
}
