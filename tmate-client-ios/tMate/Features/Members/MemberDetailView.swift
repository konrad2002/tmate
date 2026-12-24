import SwiftUI

/// A member's data sheet: every column in table order, the family and the membership card.
struct MemberDetailView: View {
    let memberId: String
    /// Card id that led here (scan), shown in the header right away.
    var scannedCardId: String?

    @Environment(Session.self) private var session
    @Environment(MemberDirectory.self) private var directory
    @AppStorage("showEmptyFields") private var showEmptyFields = true
    @State private var cardId: String?
    @State private var isEditing = false
    @State private var error: String?

    private var member: Member? { directory.members.first { $0.id == memberId } }

    var body: some View {
        Group {
            if let member, directory.loaded {
                sheet(member)
            } else if let error = error ?? directory.lastError {
                ContentUnavailableView("Laden fehlgeschlagen", systemImage: "exclamationmark.triangle",
                                       description: Text(error))
            } else {
                ProgressView()
            }
        }
        .navigationTitle(member.map(directory.fullName) ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Toggle("Leere Felder anzeigen", isOn: $showEmptyFields)
                } label: {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                }
            }
            if session.user?.permissions.canWriteMembers == true, member != nil {
                ToolbarItem(placement: .primaryAction) {
                    Button("Bearbeiten") { isEditing = true }
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            if let member {
                MemberEditView(member: member)
            }
        }
        .task(id: memberId) { await load() }
        .refreshable { await reload() }
    }

    private func sheet(_ member: Member) -> some View {
        List {
            header(member)

            Section("Daten") {
                ForEach(visibleFields(member)) { field in
                    FieldRow(field: field, value: member[field.name])
                }
            }

            if let familyField = directory.fields.first(where: { $0.type == .family }) {
                let family = directory.familyMembers(of: member, field: familyField)
                if !family.isEmpty {
                    Section("Familie \(directory.familyName(of: member, field: familyField) ?? "")") {
                        ForEach(family) { relative in
                            NavigationLink(value: MemberRoute(id: relative.id)) {
                                MemberRow(member: relative)
                            }
                        }
                    }
                }
            }
        }
    }

    private func header(_ member: Member) -> some View {
        Section {
            VStack(spacing: 10) {
                MemberInitials(member: member, size: 72)
                Text(directory.fullName(of: member))
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                if let cardId = cardId ?? scannedCardId {
                    Label(cardId, systemImage: "wallet.pass")
                        .font(.subheadline.monospaced())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Mitgliedsausweis \(cardId)")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .listRowBackground(Color.clear)
        }
    }

    /// All columns except the name (it is in the header) and the family (own section).
    private func visibleFields(_ member: Member) -> [Field] {
        let special = directory.specialFields
        return directory.fields.filter { field in
            guard field.name != special?.firstName, field.name != special?.lastName, field.type != .family else {
                return false
            }
            return showEmptyFields || !FieldValue.display(member[field.name], field: field).isEmpty
        }
    }

    private func load() async {
        if !directory.loaded { await directory.load(using: session.api) }
        cardId = try? await session.api.cardStatus(memberId: memberId).cardId
    }

    private func reload() async {
        do {
            directory.upsert(try await session.api.member(id: memberId))
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
        cardId = try? await session.api.cardStatus(memberId: memberId).cardId
    }
}

/// One column of the data sheet. E-mail addresses and phone numbers can be tapped.
struct FieldRow: View {
    let field: Field
    let value: JSONValue?

    var body: some View {
        let text = FieldValue.display(value, field: field)
        VStack(alignment: .leading, spacing: 2) {
            Text(field.label)
                .font(.caption)
                .foregroundStyle(.secondary)
            if text.isEmpty {
                Text("–").foregroundStyle(.tertiary)
            } else if let url = link(for: text) {
                Link(text, destination: url)
            } else {
                Text(text)
                    .textSelection(.enabled)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func link(for text: String) -> URL? {
        switch field.type {
        case .email:
            return URL(string: "mailto:\(text)")
        case .phoneNumber:
            let digits = text.filter { $0.isNumber || $0 == "+" }
            return digits.isEmpty ? nil : URL(string: "tel:\(digits)")
        default:
            return nil
        }
    }
}
