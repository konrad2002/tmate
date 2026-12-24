import SwiftUI

struct RootView: View {
    @Environment(Session.self) private var session
    @Environment(MemberDirectory.self) private var directory

    var body: some View {
        Group {
            switch session.state {
            case .loggedOut:
                LoginView()
            case .loading:
                restoring
            case .loggedIn(let user):
                MainView(user: user)
            }
        }
        .task { await session.restore() }
        .onChange(of: session.user == nil) { _, loggedOut in
            if loggedOut { directory.reset() }
        }
    }

    @ViewBuilder
    private var restoring: some View {
        if let error = session.restoreError {
            ContentUnavailableView {
                Label("Keine Verbindung", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Erneut versuchen") { Task { await session.restore() } }
                    .buttonStyle(.borderedProminent)
                Button("Abmelden", role: .destructive) { session.logout() }
            }
        } else {
            ProgressView("Anmelden …")
        }
    }
}

struct MainView: View {
    let user: User
    @Environment(Session.self) private var session

    var body: some View {
        Group {
            if user.permissions.canReadMembers {
                TabView {
                    MemberListView()
                        .tabItem { Label("Mitglieder", systemImage: "person.2") }
                    ScanView()
                        .tabItem { Label("Scannen", systemImage: "qrcode.viewfinder") }
                }
            } else {
                NavigationStack {
                    ContentUnavailableView(
                        "Keine Berechtigung",
                        systemImage: "lock",
                        description: Text("Dein Konto darf keine Mitgliederdaten lesen. Wende dich an einen Administrator.")
                    )
                    .toolbar { AccountButton() }
                }
            }
        }
        .fullScreenCover(isPresented: .constant(user.tempPassword)) {
            PasswordChangeView(required: true)
        }
    }
}
