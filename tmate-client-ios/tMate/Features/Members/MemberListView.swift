import SwiftUI

struct MemberListView: View {
    @Environment(Session.self) private var session
    @Environment(MemberDirectory.self) private var directory
    @State private var query = ""
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            content
                .navigationTitle("Mitglieder")
                .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always),
                            prompt: "Name oder E-Mail")
                .autocorrectionDisabled()
                .refreshable { await directory.load(using: session.api) }
                .toolbar { AccountButton() }
                .navigationDestination(for: MemberRoute.self) { route in
                    MemberDetailView(memberId: route.id)
                }
        }
        .task {
            if !directory.loaded { await directory.load(using: session.api) }
        }
    }

    @ViewBuilder
    private var content: some View {
        if !directory.loaded {
            if let error = directory.lastError {
                ContentUnavailableView {
                    Label("Laden fehlgeschlagen", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(error)
                } actions: {
                    Button("Erneut versuchen") { Task { await directory.load(using: session.api) } }
                        .buttonStyle(.borderedProminent)
                }
            } else {
                ProgressView("Mitglieder werden geladen …")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            let results = directory.search(query)
            List {
                Section {
                    ForEach(results) { member in
                        NavigationLink(value: MemberRoute(id: member.id)) {
                            MemberRow(member: member)
                        }
                    }
                } footer: {
                    Text(results.count == 1 ? "1 Mitglied" : "\(results.count) Mitglieder")
                }
            }
            .listStyle(.plain)
            .overlay {
                if results.isEmpty && !query.isEmpty {
                    ContentUnavailableView.search(text: query)
                }
            }
        }
    }
}

struct MemberRow: View {
    let member: Member
    @Environment(MemberDirectory.self) private var directory

    var body: some View {
        HStack(spacing: 12) {
            MemberInitials(member: member)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.body)
                let email = directory.email(of: member)
                if !email.isEmpty {
                    Text(email)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }

    /// "Nachname, Vorname", matching the list order.
    private var name: String {
        let first = directory.firstName(of: member)
        let last = directory.lastName(of: member)
        switch (first.isEmpty, last.isEmpty) {
        case (false, false): return "\(last), \(first)"
        case (true, true): return "Unbenannt"
        default: return first + last
        }
    }
}

struct MemberInitials: View {
    let member: Member
    var size: CGFloat = 36
    @Environment(MemberDirectory.self) private var directory

    var body: some View {
        let initials = [directory.firstName(of: member), directory.lastName(of: member)]
            .compactMap(\.first)
            .map(String.init)
            .joined()
        Circle()
            .fill(.tint.opacity(0.15))
            .frame(width: size, height: size)
            .overlay {
                Text(initials.isEmpty ? "?" : initials.uppercased())
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.tint)
            }
            .accessibilityHidden(true)
    }
}
