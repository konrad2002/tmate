import AVFoundation
import SwiftUI
import VisionKit

/// Scans a membership card and opens the member's profile.
struct ScanView: View {
    @Environment(Session.self) private var session
    @Environment(MemberDirectory.self) private var directory
    @Environment(\.scenePhase) private var scenePhase

    @State private var path: [ScanResult] = []
    @State private var cameraAccess = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var isLookingUp = false
    @State private var message: ScanMessage?
    @State private var lastRejected: (code: String, at: Date)?
    @State private var isEnteringManually = false
    @State private var manualCardId = ""
    /// Errors of typed card ids are shown as an alert: without a camera there is no banner to show them in.
    @State private var manualError: String?
    @State private var feedback: FeedbackEvent?

    struct ScanResult: Hashable {
        let memberId: String
        let cardId: String
    }

    private struct ScanMessage: Equatable {
        let text: String
        let systemImage: String
    }

    private enum FeedbackEvent: Equatable {
        case success, failure(Date)
    }

    var body: some View {
        NavigationStack(path: $path) {
            scanner
                .navigationTitle("Ausweis scannen")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .primaryAction) {
                        Button {
                            manualCardId = ""
                            isEnteringManually = true
                        } label: {
                            Image(systemName: "keyboard")
                        }
                        .accessibilityLabel("Kartennummer eingeben")
                    }
                }
                .navigationDestination(for: ScanResult.self) { result in
                    MemberDetailView(memberId: result.memberId, scannedCardId: result.cardId)
                }
                .navigationDestination(for: MemberRoute.self) { route in
                    MemberDetailView(memberId: route.id)
                }
                .alert("Kartennummer eingeben", isPresented: $isEnteringManually) {
                    TextField("XXXX-XXXX-XXXX", text: $manualCardId)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                    Button("Abbrechen", role: .cancel) {}
                    Button("Suchen") { Task { await lookUp(manualCardId, manual: true) } }
                } message: {
                    Text("Die Nummer steht unter dem QR-Code des Ausweises.")
                }
                .alert("Ausweis nicht gefunden", isPresented: Binding {
                    manualError != nil
                } set: {
                    if !$0 { manualError = nil }
                }) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(manualError ?? "")
                }
        }
        .sensoryFeedback(trigger: feedback) { _, event in
            switch event {
            case .success: .success
            case .failure: .error
            case nil: nil
            }
        }
        .task {
            if cameraAccess == .notDetermined {
                _ = await AVCaptureDevice.requestAccess(for: .video)
                cameraAccess = AVCaptureDevice.authorizationStatus(for: .video)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { cameraAccess = AVCaptureDevice.authorizationStatus(for: .video) }
        }
    }

    @ViewBuilder
    private var scanner: some View {
        if !CardScannerView.isSupported {
            unavailable(
                title: "Scannen nicht möglich",
                text: "Dieses Gerät unterstützt das Scannen nicht. Du kannst die Kartennummer eingeben."
            )
        } else if cameraAccess == .denied || cameraAccess == .restricted {
            unavailable(
                title: "Kein Kamerazugriff",
                text: "Erlaube tMate in den Einstellungen den Zugriff auf die Kamera, um Ausweise zu scannen.",
                showSettings: true
            )
        } else if cameraAccess == .authorized {
            CardScannerView(isActive: path.isEmpty && !isLookingUp && !isEnteringManually
                            && manualError == nil && scenePhase == .active) { code in
                Task { await lookUp(code, manual: false) }
            }
            .ignoresSafeArea(edges: [.horizontal, .bottom])
            .overlay(alignment: .bottom) { statusBanner }
        } else {
            ProgressView()
        }
    }

    private var statusBanner: some View {
        Group {
            if isLookingUp {
                Label { Text("Ausweis wird geprüft …") } icon: { ProgressView() }
            } else if let message {
                Label(message.text, systemImage: message.systemImage)
            } else {
                Label("Halte den QR-Code des Mitgliedsausweises in den Rahmen.", systemImage: "qrcode")
            }
        }
        .font(.callout)
        .multilineTextAlignment(.leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: .rect(cornerRadius: 14))
        .padding()
        .animation(.default, value: message)
        .animation(.default, value: isLookingUp)
    }

    private func unavailable(title: String, text: String, showSettings: Bool = false) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "camera.metering.unknown")
        } description: {
            Text(text)
        } actions: {
            if showSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Einstellungen öffnen", destination: url)
                    .buttonStyle(.borderedProminent)
            }
            Button("Kartennummer eingeben") {
                manualCardId = ""
                isEnteringManually = true
            }
            .buttonStyle(.bordered)
        }
    }

    private func lookUp(_ code: String, manual: Bool) async {
        guard !isLookingUp, path.isEmpty else { return }

        // the camera keeps seeing a rejected code: don't report it again every frame
        if !manual, let last = lastRejected, last.code == code, Date.now.timeIntervalSince(last.at) < 4 {
            return
        }

        guard let cardId = CardId.normalize(code) else {
            reject(code, manual ? "Eine Kartennummer hat 12 Zeichen, z. B. AB12-CD34-EF56."
                                : "Das ist kein tMate-Mitgliedsausweis.",
                   systemImage: "xmark.octagon", manual: manual)
            return
        }

        isLookingUp = true
        defer { isLookingUp = false }
        do {
            let result = try await session.api.scanCard(cardId)
            directory.upsert(result.member)
            message = nil
            lastRejected = nil
            feedback = .success
            path.append(ScanResult(memberId: result.member.id, cardId: result.cardId))
        } catch APIError.notFound {
            reject(code, "Unbekannter Ausweis \(cardId). Die Karte gehört zu keinem Mitglied.",
                   systemImage: "person.crop.circle.badge.questionmark", manual: manual)
        } catch {
            reject(code, error.localizedDescription, systemImage: "exclamationmark.triangle", manual: manual)
        }
    }

    private func reject(_ code: String, _ text: String, systemImage: String, manual: Bool) {
        feedback = .failure(.now)
        if manual {
            manualError = text
        } else {
            lastRejected = (code, .now)
            message = ScanMessage(text: text, systemImage: systemImage)
        }
    }
}
