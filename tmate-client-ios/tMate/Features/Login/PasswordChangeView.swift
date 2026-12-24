import SwiftUI

/// Sets a new password. Shown without a way out when the account still has its initial (temporary)
/// password, like the web app does after login.
struct PasswordChangeView: View {
    var required = false

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var password = ""
    @State private var repeated = ""
    @State private var isSaving = false
    @State private var error: String?

    private var isValid: Bool { password.count >= 8 && password == repeated }

    var body: some View {
        NavigationStack {
            Form {
                if required {
                    Section {
                        Text("Dein Konto hat noch ein vorläufiges Passwort. Bitte lege ein eigenes fest.")
                    }
                }
                Section {
                    SecureField("Neues Passwort", text: $password)
                        .textContentType(.newPassword)
                    SecureField("Passwort wiederholen", text: $repeated)
                        .textContentType(.newPassword)
                } footer: {
                    if !repeated.isEmpty && password != repeated {
                        Text("Die Passwörter stimmen nicht überein.").foregroundStyle(.red)
                    } else {
                        Text("Mindestens 8 Zeichen.")
                    }
                }
                if let error {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Passwort ändern")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if required {
                        Button("Abmelden", role: .destructive) { session.logout() }
                    } else {
                        Button("Abbrechen") { dismiss() }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("Speichern") { Task { await save() } }
                            .disabled(!isValid)
                    }
                }
            }
            .interactiveDismissDisabled(required)
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await session.api.changePassword(password)
            await session.refreshUser()
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
