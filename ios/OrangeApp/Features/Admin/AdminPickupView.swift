import SwiftUI
import VisionKit

/// Confirma a retirada: lê o QR que o cliente mostra (ou digita o código).
/// Precisa de NSCameraUsageDescription no Info.plist (project.yml).
struct AdminPickupView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var result: (ok: Bool, text: String)?

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                if DataScannerViewController.isSupported && DataScannerViewController.isAvailable {
                    QRScanner { scanned in
                        guard result == nil else { return }
                        code = scanned
                        Task { await confirm() }
                    }
                    .frame(height: 320).clipShape(RoundedRectangle(cornerRadius: 18))
                } else {
                    Text("Câmera indisponível. Digite o código que aparece no app do cliente.")
                        .font(.subheadline).multilineTextAlignment(.center)
                }
                TextField("Código da retirada", text: $code)
                    .textInputAutocapitalization(.characters).autocorrectionDisabled()
                    .padding(12).background(.white, in: RoundedRectangle(cornerRadius: 12))
                if let result {
                    Label(result.text, systemImage: result.ok ? "checkmark.circle.fill" : "xmark.octagon.fill")
                        .foregroundStyle(result.ok ? Brand.green : .red).font(.headline)
                }
                AdminButton(title: "Confirmar retirada", green: true) { await confirm() }
                    .disabled(code.isEmpty)
                Spacer()
            }
            .padding(16).background(AdminStyle.bg)
            .navigationTitle("Retirada").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fechar") { dismiss() } } }
        }
    }

    private func confirm() async {
        do {
            let order: AdminPickupResult = try await AdminAPI.send(.adminConfirmPickup(code: code))
            result = (true, "\(order.order.customerName) · \(order.order.summary) entregue")
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } catch {
            result = (false, error.adminMessage)
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
        try? await Task.sleep(for: .seconds(2))
        if result?.ok == false { result = nil }
    }
}

struct AdminPickupResult: Decodable { let order: AdminOrder }

private struct QRScanner: UIViewControllerRepresentable {
    let onCode: (String) -> Void
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let vc = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                           qualityLevel: .fast, isHighlightingEnabled: true)
        vc.delegate = context.coordinator
        try? vc.startScanning()
        return vc
    }
    func updateUIViewController(_ vc: DataScannerViewController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void
        init(onCode: @escaping (String) -> Void) { self.onCode = onCode }
        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) {
            for case .barcode(let b) in items { if let v = b.payloadStringValue { onCode(v); return } }
        }
    }
}
