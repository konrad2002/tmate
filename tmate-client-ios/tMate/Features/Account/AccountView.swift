import SwiftUI

/// Toolbar button that opens the account sheet.
struct AccountButton: ToolbarContent {
    @State private var isPresented = false

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                isPresented = true
            } label: {
                Image(systemName: "person.crop.circle")
            }
            .accessibilityLabel("Konto")
            .sheet(isPresented: $isPresented) { AccountView() }
        }
    }
}

struct AccountView: View {
    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var isChangingPassword = false

    var body: some View {
        NavigationStack {
            Form {
                if let user = session.user {
                    Section("Angemeldet als") {
                        LabeledContent("Name", value: user.displayName)
                        LabeledContent("Benutzername", value: user.username)
                        if let role = user.role, !role.isEmpty {
                            LabeledContent("Rolle", value: role)
                        }
                        LabeledContent("Mitgliederdaten", value: permissionText(user.permissions))
                    }
                }
                Section("Server") {
                    Text(session.serverURL)
                        .font(.footnote.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Section {
                    Button("Passwort ändern") { isChangingPassword = true }
                    Button("Abmelden", role: .destructive) {
                        dismiss()
                        session.logout()
                    }
                }
                Section {
                    LabeledContent("Version", value: appVersion)
                }
            }
            .navigationTitle("Konto")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Fertig") { dismiss() }
                }
            }
            .sheet(isPresented: $isChangingPassword) { PasswordChangeView() }
        }
    }

    private func permissionText(_ permissions: Permissions) -> String {
        switch permissions.memberAdmin {
        case 0: "Keine"
        case 1: "Lesen"
        case 2: "Lesen und Bearbeiten"
        default: "Vollzugriff"
        }
    }

    private var appVersion: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }
}
