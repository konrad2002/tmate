import SwiftUI

/// Username and password, like the web app's login page. The server can be changed under "Server".
struct LoginView: View {
    @Environment(Session.self) private var session

    @State private var username = ""
    @State private var password = ""
    @State private var serverURL = ""
    @State private var isLoggingIn = false
    @State private var error: String?
    @FocusState private var focus: FocusField?

    private enum FocusField { case username, password }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "person.text.rectangle.fill")
                            .font(.system(size: 56))
                            .foregroundStyle(.tint)
                        Text("tMate")
                            .font(.largeTitle.bold())
                        Text("Team Member Administration Tool")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .listRowBackground(Color.clear)
                }

                if let message = error ?? session.logoutReason {
                    Section {
                        Label(message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    TextField("Benutzername", text: $username)
                        .textContentType(.username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($focus, equals: .username)
                        .submitLabel(.next)
                        .onSubmit { focus = .password }
                    SecureField("Passwort", text: $password)
                        .textContentType(.password)
                        .focused($focus, equals: .password)
                        .submitLabel(.go)
                        .onSubmit { Task { await login() } }
                }

                Section {
                    Button {
                        Task { await login() }
                    } label: {
                        HStack {
                            Spacer()
                            if isLoggingIn {
                                ProgressView()
                            } else {
                                Text("Anmelden").bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(username.isEmpty || password.isEmpty || isLoggingIn)
                }

                Section {
                    DisclosureGroup("Server") {
                        Picker("Umgebung", selection: $serverURL) {
                            ForEach(ServerEnvironment.all) { env in
                                Text(env.name).tag(env.url)
                            }
                            if !ServerEnvironment.all.contains(where: { $0.url == serverURL }) {
                                Text("Eigene").tag(serverURL)
                            }
                        }
                        TextField("Server-Adresse", text: $serverURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.footnote.monospaced())
                    }
                }
            }
            .onAppear {
                if serverURL.isEmpty { serverURL = session.serverURL }
            }
        }
    }

    private func login() async {
        guard !username.isEmpty, !password.isEmpty, !isLoggingIn else { return }
        guard let url = ServerEnvironment.normalizedURL(serverURL) else {
            error = LoginError.invalidServer.errorDescription
            return
        }
        isLoggingIn = true
        error = nil
        defer { isLoggingIn = false }
        do {
            try await session.login(server: url, username: username.trimmingCharacters(in: .whitespaces),
                                    password: password)
        } catch {
            self.error = error.localizedDescription
            password = ""
            focus = .password
        }
    }
}
