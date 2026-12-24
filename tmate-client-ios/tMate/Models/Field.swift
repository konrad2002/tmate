import Foundation

/// The column types of the member table (`model.FieldType` on the server).
enum FieldType: String, Codable, Sendable {
    case string
    case number
    case email
    case select
    case phoneNumber = "phone_number"
    case multiSelect = "multi_select"
    case boolean
    case date
    case family
    case courses
    case unknown

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = FieldType(rawValue: raw) ?? .unknown
    }
}

/// A column of the member table (`model.Field`).
struct Field: Codable, Identifiable, Hashable, Sendable {
    var id: String { name }
    let name: String
    let displayName: String?
    let type: FieldType
    let data: FieldData?
    let position: Int

    enum CodingKeys: String, CodingKey {
        case name
        case displayName = "display_name"
        case type
        case data
        case position
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        displayName = try container.decodeIfPresent(String.self, forKey: .displayName)
        type = try container.decodeIfPresent(FieldType.self, forKey: .type) ?? .unknown
        data = try container.decodeIfPresent(FieldData.self, forKey: .data)
        position = try container.decodeIfPresent(Int.self, forKey: .position) ?? 0
    }

    var label: String {
        if let displayName, !displayName.isEmpty { return displayName }
        return name
    }

    /// Select options as (stored key, label), sorted by label.
    var options: [(key: String, label: String)] {
        (data?.options ?? [:])
            .map { (key: $0.key, label: $0.value) }
            .sorted { $0.label.localizedStandardCompare($1.label) == .orderedAscending }
    }

    func optionLabel(_ key: String) -> String {
        data?.options?[key] ?? key
    }
}

struct FieldData: Codable, Hashable, Sendable {
    let options: [String: String]?
}
