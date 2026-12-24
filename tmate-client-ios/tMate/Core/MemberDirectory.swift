import Foundation
import Observation

/// All members plus the table structure (fields, special fields). Search runs on the device, like the web
/// app's search dialog, because the server has no search endpoint.
@Observable
final class MemberDirectory {
    private(set) var members: [Member] = []
    private(set) var fields: [Field] = []
    private(set) var specialFields: SpecialFields?
    private(set) var isLoading = false
    private(set) var lastError: String?
    private(set) var loaded = false

    func load(using api: APIClient) async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let fields = api.fields()
            async let specialFields = api.specialFields()
            async let members = api.members()
            self.fields = try await fields.sorted { $0.position < $1.position }
            self.specialFields = try await specialFields
            self.members = sort(try await members)
            lastError = nil
            loaded = true
        } catch {
            lastError = error.localizedDescription
        }
    }

    func reset() {
        members = []
        fields = []
        specialFields = nil
        loaded = false
        lastError = nil
    }

    /// Puts a member fetched or saved elsewhere (scan, edit) into the list.
    func upsert(_ member: Member) {
        if let index = members.firstIndex(where: { $0.id == member.id }) {
            members[index] = member
        } else {
            members.append(member)
        }
        members = sort(members)
    }

    // MARK: Names

    func firstName(of member: Member) -> String {
        specialFields.map { member.string($0.firstName) } ?? ""
    }

    func lastName(of member: Member) -> String {
        specialFields.map { member.string($0.lastName) } ?? ""
    }

    func fullName(of member: Member) -> String {
        let name = [firstName(of: member), lastName(of: member)].filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? "Unbenannt" : name
    }

    func email(of member: Member) -> String {
        specialFields.map { member.string($0.eMail) } ?? ""
    }

    // MARK: Search

    /// Every word of the query must appear in the first name, last name or e-mail address.
    /// Case and accents are ignored ("muller" finds "Müller").
    func search(_ query: String) -> [Member] {
        let words = query.split(whereSeparator: \.isWhitespace).map { Self.fold(String($0)) }
        guard !words.isEmpty else { return members }
        return members.filter { member in
            let haystack = Self.fold("\(firstName(of: member)) \(lastName(of: member)) \(email(of: member))")
            return words.allSatisfy { haystack.contains($0) }
        }
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
            .replacingOccurrences(of: "ß", with: "ss")
    }

    private func sort(_ members: [Member]) -> [Member] {
        members.sorted {
            let a = (lastName(of: $0), firstName(of: $0))
            let b = (lastName(of: $1), firstName(of: $1))
            if a.0 != b.0 { return a.0.localizedStandardCompare(b.0) == .orderedAscending }
            return a.1.localizedStandardCompare(b.1) == .orderedAscending
        }
    }

    // MARK: Families

    /// The other members sharing the member's family id (0 or missing means no family).
    func familyMembers(of member: Member, field: Field) -> [Member] {
        guard let familyId = member[field.name]?.intValue, familyId != 0 else { return [] }
        return members.filter { $0.id != member.id && $0[field.name]?.intValue == familyId }
    }

    /// Like the web app: a family is named after the most common last name of its members.
    func familyName(of member: Member, field: Field) -> String? {
        guard let familyId = member[field.name]?.intValue, familyId != 0 else { return nil }
        let names = members.filter { $0[field.name]?.intValue == familyId }.map { lastName(of: $0) }
        let counts = Dictionary(names.map { ($0, 1) }, uniquingKeysWith: +)
        return counts.max { $0.value < $1.value }?.key
    }
}
