import Foundation

/// A member as the server stores it (`model.Member`). `data` holds the columns, keyed by field name.
///
/// `PUT /member/` replaces the whole document, so the timestamps and every key of `data` are kept as they
/// came from the server and sent back with the edits.
struct Member: Codable, Identifiable, Hashable, Sendable {
    let id: String
    var data: [String: JSONValue]
    var creatorId: String?
    var createdAt: String?
    var modifiedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case data
        case creatorId = "creator_id"
        case createdAt = "created_at"
        case modifiedAt = "modified_at"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        data = try container.decodeIfPresent([String: JSONValue].self, forKey: .data) ?? [:]
        creatorId = try container.decodeIfPresent(String.self, forKey: .creatorId)
        createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt)
        modifiedAt = try container.decodeIfPresent(String.self, forKey: .modifiedAt)
    }

    subscript(field: String) -> JSONValue? {
        get {
            guard let value = data[field], !value.isNull else { return nil }
            return value
        }
        set { data[field] = newValue ?? .null }
    }

    func string(_ field: String) -> String {
        self[field]?.plainText ?? ""
    }
}
