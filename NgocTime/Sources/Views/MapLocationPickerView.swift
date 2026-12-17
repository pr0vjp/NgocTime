import SwiftUI
import MapKit
import CoreLocation

struct MapLocationPickerView: View {
    @EnvironmentObject private var locationManager: LocationManager
    @Environment(\.dismiss) private var dismiss

    let initialLatitude: Double
    let initialLongitude: Double
    let initialAddress: String
    var onConfirm: (Double, Double, String) -> Void

    @State private var centerCoordinate: CLLocationCoordinate2D
    @State private var resolvedAddress: String
    @State private var searchQuery: String = ""
    @State private var searchResults: [MKMapItem] = []
    @State private var isHybridMap: Bool = false
    @State private var programTargetCoordinate: CLLocationCoordinate2D?

    init(
        initialLatitude: Double,
        initialLongitude: Double,
        initialAddress: String,
        onConfirm: @escaping (Double, Double, String) -> Void
    ) {
        self.initialLatitude = initialLatitude
        self.initialLongitude = initialLongitude
        self.initialAddress = initialAddress
        self.onConfirm = onConfirm
        let coord = CLLocationCoordinate2D(latitude: initialLatitude, longitude: initialLongitude)
        _centerCoordinate = State(initialValue: coord)
        _resolvedAddress = State(initialValue: initialAddress)
        _programTargetCoordinate = State(initialValue: coord)
    }

    var body: some View {
        NavigationView {
            ZStack(alignment: .top) {
                MKMapPickerRepresentable(
                    programmaticCenter: $programTargetCoordinate,
                    isHybrid: isHybridMap,
                    onRegionChanged: { newCenter in
                        centerCoordinate = newCenter
                        locationManager.reverseGeocode(coordinate: newCenter) { addr in
                            resolvedAddress = addr
                        }
                    }
                )
                .ignoresSafeArea(edges: .bottom)

                // Ghim đỏ cố định tại tâm bản đồ
                VStack {
                    Spacer()
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 38))
                        .foregroundColor(.red)
                        .shadow(color: .black.opacity(0.45), radius: 4, y: 2)
                        .offset(y: -18)
                    Spacer()
                }
                .allowsHitTesting(false)

                // Thanh tìm kiếm địa điểm
                VStack(spacing: 8) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.secondary)
                        TextField("Tìm địa chỉ, tên đường, địa điểm...", text: $searchQuery)
                            .submitLabel(.search)
                            .onSubmit { performSearch() }
                        if !searchQuery.isEmpty {
                            Button {
                                searchQuery = ""
                                searchResults = []
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(10)
                    .background(.ultraThickMaterial)
                    .cornerRadius(12)
                    .shadow(radius: 4)

                    if !searchResults.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 0) {
                                ForEach(Array(searchResults.enumerated()), id: \.offset) { _, item in
                                    Button {
                                        let coord = item.placemark.coordinate
                                        programTargetCoordinate = coord
                                        centerCoordinate = coord
                                        resolvedAddress = LocationManager.formatPlacemark(item.placemark)
                                        if resolvedAddress.isEmpty {
                                            resolvedAddress = item.name ?? ""
                                        }
                                        searchResults = []
                                    } label: {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.name ?? "Địa điểm")
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundColor(.primary)
                                            let formatted = LocationManager.formatPlacemark(item.placemark)
                                            if !formatted.isEmpty {
                                                Text(formatted)
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                            }
                                        }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 9)
                                    }
                                    Divider()
                                }
                            }
                        }
                        .frame(maxHeight: 210)
                        .background(.ultraThickMaterial)
                        .cornerRadius(12)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)

                // Bảng địa chỉ ở cạnh dưới
                VStack {
                    Spacer()
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Button {
                                isHybridMap.toggle()
                            } label: {
                                Label(isHybridMap ? "Bản đồ" : "Vệ tinh", systemImage: "globe.asia.australia.fill")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(Color.white.opacity(0.14))
                                    .clipShape(Capsule())
                            }

                            if let gps = locationManager.currentLocation {
                                Button {
                                    programTargetCoordinate = gps.coordinate
                                    centerCoordinate = gps.coordinate
                                } label: {
                                    Label("Về GPS thật", systemImage: "location.fill")
                                        .font(.caption.weight(.semibold))
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Color.white.opacity(0.14))
                                        .clipShape(Capsule())
                                }
                            }
                            Spacer()
                            Text(String(format: "%.5f, %.5f", centerCoordinate.latitude, centerCoordinate.longitude))
                                .font(.caption2.monospacedDigit())
                                .foregroundColor(.secondary)
                        }

                        TextField("Địa chỉ sẽ hiển thị trên ảnh", text: $resolvedAddress, axis: .vertical)
                            .lineLimit(2...3)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            onConfirm(centerCoordinate.latitude, centerCoordinate.longitude, resolvedAddress)
                            dismiss()
                        } label: {
                            Text("Xác nhận vị trí này")
                                .font(.subheadline.weight(.bold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(Color(hex: "#FFB800"))
                                .foregroundColor(.black)
                                .cornerRadius(12)
                        }
                    }
                    .padding(14)
                    .background(.ultraThickMaterial)
                    .cornerRadius(18)
                    .padding(12)
                }
            }
            .navigationTitle("Chọn vị trí trên Bản đồ")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Đóng") { dismiss() }
                }
            }
        }
    }

    private func performSearch() {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = MKCoordinateRegion(
            center: centerCoordinate,
            latitudinalMeters: 30000,
            longitudinalMeters: 30000
        )
        MKLocalSearch(request: request).start { response, _ in
            searchResults = response?.mapItems ?? []
        }
    }
}

private struct MKMapPickerRepresentable: UIViewRepresentable {
    @Binding var programmaticCenter: CLLocationCoordinate2D?
    let isHybrid: Bool
    var onRegionChanged: (CLLocationCoordinate2D) -> Void

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsUserLocation = true
        if let initial = programmaticCenter {
            let region = MKCoordinateRegion(center: initial, latitudinalMeters: 800, longitudinalMeters: 800)
            map.setRegion(region, animated: false)
        }
        return map
    }

    func updateUIView(_ uiView: MKMapView, context: Context) {
        uiView.mapType = isHybrid ? .hybrid : .standard
        if let target = programmaticCenter {
            let cur = uiView.centerCoordinate
            if abs(cur.latitude - target.latitude) > 0.00005 || abs(cur.longitude - target.longitude) > 0.00005 {
                let region = MKCoordinateRegion(center: target, latitudinalMeters: 600, longitudinalMeters: 600)
                uiView.setRegion(region, animated: true)
            }
            DispatchQueue.main.async {
                programmaticCenter = nil
            }
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onRegionChanged: onRegionChanged)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onRegionChanged: (CLLocationCoordinate2D) -> Void
        private var debounceWork: DispatchWorkItem?

        init(onRegionChanged: @escaping (CLLocationCoordinate2D) -> Void) {
            self.onRegionChanged = onRegionChanged
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            debounceWork?.cancel()
            let coord = mapView.centerCoordinate
            let item = DispatchWorkItem { [onRegionChanged] in
                onRegionChanged(coord)
            }
            debounceWork = item
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: item)
        }
    }
}
