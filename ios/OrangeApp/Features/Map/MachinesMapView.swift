import SwiftUI
import MapKit
import CoreLocation

/// Mapa dos pontos de retirada. A localização só é pedida se a pessoa tocar em "Usar localização".
struct MachinesMapView: View {
    @Environment(AppData.self) private var data
    @State private var filter: Filter = .all
    @State private var position: MapCameraPosition = .region(MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: -15.7942, longitude: -47.8822),
        span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)))
    @State private var selected: Machine?

    enum Filter: String, CaseIterable, Identifiable {
        case all = "Todas", open = "Aberta agora", bottles = "Aceita garrafa"
        var id: String { rawValue }
    }

    private var machines: [Machine] {
        data.machines.filter {
            switch filter {
            case .all: true
            case .open: $0.status == .online && $0.hasJuice != false
            case .bottles: $0.acceptsReturns == true
            }
        }
    }

    var body: some View {
        Map(position: $position, selection: $selected) {
            UserAnnotation()
            ForEach(machines) { m in
                Annotation(m.name, coordinate: CLLocationCoordinate2D(latitude: m.lat, longitude: m.lng), anchor: .bottom) {
                    MachinePin(status: m.status)
                }
                .tag(m)
            }
        }
        .mapStyle(.standard(elevation: .flat, pointsOfInterest: .excludingAll))
        // Botão nativo de localização (canto de cima, como no antigo). Só pede a permissão se a pessoa tocar.
        .preferredColorScheme(.dark)
        .safeAreaInset(edge: .top) { chips }
        .safeAreaInset(edge: .bottom) { list }
        .sheet(item: $selected) { m in MachineDetail(machine: m).presentationDetents([.height(260)]) }
    }

    private var chips: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(Filter.allCases) { f in
                    Button(f.rawValue) { withAnimation { filter = f } }
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.horizontal, 14).padding(.vertical, 9)
                        .foregroundStyle(filter == f ? Color.black : .white)
                        .background(filter == f ? AnyShapeStyle(Brand.cream) : AnyShapeStyle(.ultraThinMaterial), in: Capsule())
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollIndicators(.hidden)
        .padding(.top, 6)
    }

    private var list: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule().fill(Color.white.opacity(0.3)).frame(width: 36, height: 5).frame(maxWidth: .infinity).padding(.top, 8)
            VStack(alignment: .leading, spacing: 2) {
                Text("\(data.machines.filter { $0.status == .online }.count) máquinas abertas agora").font(.headline)
                    .foregroundStyle(Brand.cream)
                // Como no antigo: "Usar localização" à direita da linha do subtítulo.
                HStack(alignment: .firstTextBaseline) {
                    Text("Ver máquinas perto de você").font(.subheadline).foregroundStyle(Brand.secondaryText)
                    Spacer()
                    Button("Usar localização") {
                        LocationPermission.shared.request()
                        withAnimation { position = .userLocation(fallback: position) }
                    }
                    .font(.subheadline.weight(.semibold))
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)

            ScrollView {
                VStack(spacing: 0) {
                    ForEach(machines) { m in
                        Button { selected = m; focus(m) } label: { MachineRow(machine: m) }.buttonStyle(.plain)
                        RowDivider()
                    }
                }
            }
            .frame(maxHeight: 210)
        }
        .background(.ultraThickMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 22, topTrailingRadius: 22))
    }

    private func focus(_ m: Machine) {
        withAnimation {
            position = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: m.lat, longitude: m.lng),
                                                  span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)))
        }
    }
}

extension Machine: Hashable {
    static func == (a: Machine, b: Machine) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

/// Marcador em gota: círculo de 40 com bico de 10 embaixo e borda escura. Manutenção em amarelo.
struct MachinePin: View {
    let status: Machine.Status
    private var fill: Color {
        switch status {
        case .online: Brand.orange
        case .maintenance: Color(hex: 0xF5C542)
        default: Color(white: 0.3)
        }
    }
    var body: some View {
        VStack(spacing: -2) {
            Image(systemName: status == .maintenance ? "wrench.fill" : status == .offline ? "moon.fill" : "drop.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(status == .offline ? Color.white : Color.black)
                .frame(width: 40, height: 40)
                .background(Circle().fill(fill))
                .overlay(Circle().stroke(Color.black.opacity(0.6), lineWidth: 2))
            PinTip()
                .fill(fill)
                .frame(width: 14, height: 10)
        }
        .shadow(color: .black.opacity(0.4), radius: 3, y: 2)
    }
}

/// Bico triangular do marcador (aponta para baixo).
struct PinTip: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct MachineRow: View {
    let machine: Machine
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: machine.status == .maintenance ? "wrench.fill" : "drop.fill")
                .foregroundStyle(machine.status == .online ? Brand.orange
                                 : machine.status == .maintenance ? Color(hex: 0xF5C542) : Brand.secondaryText)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.black))
            VStack(alignment: .leading, spacing: 2) {
                Text(machine.name).font(.system(size: 16, weight: .medium)).foregroundStyle(Brand.cream)
                Text([machine.statusLabel, machine.hours].compactMap { $0 }.joined(separator: " · "))
                    .font(.footnote).foregroundStyle(machine.status == .online ? Brand.positive : Brand.secondaryText)
            }
            Spacer()
        }
        .padding(.horizontal, 20).padding(.vertical, 11)
        .contentShape(Rectangle())
    }
}

struct MachineDetail: View {
    let machine: Machine
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(machine.name).font(.display(26))
            if let address = machine.address { Text(address).foregroundStyle(Brand.secondaryText) }
            HStack(spacing: 8) {
                Label(machine.statusLabel, systemImage: "clock")
                if let h = machine.hours { Text("· \(h)") }
                if machine.acceptsReturns == true { Label("Aceita garrafa", systemImage: "arrow.3.trianglepath") }
            }
            .font(.footnote).foregroundStyle(Brand.secondaryText)
            Button("Como chegar") {
                let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: machine.lat, longitude: machine.lng)))
                item.name = machine.name
                item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
            }
            .buttonStyle(.primary)
        }
        .padding(24)
        .orangeScreen()
    }
}

/// Pede a permissão de localização só quando chamado (LGPD: consentimento no uso).
final class LocationPermission {
    static let shared = LocationPermission()
    private let manager = CLLocationManager()
    func request() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
    }
}
