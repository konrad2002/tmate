import Foundation

/// The logged in tMate user (`dto.UserInfoDto`).
struct User: Codable, Sendable {
    let id: String
    let username: String
    let email: String?
    let firstName: String?
    let lastName: String?
    let role: String?
    let tempPassword: Bool
    let permissions: Permissions

    enum CodingKeys: String, CodingKey {
        case id, username, email, role, permissions
        case firstName = "first_name"
        case lastName = "last_name"
        case tempPassword = "temp_password"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        username = try container.decode(String.self, forKey: .username)
        email = try container.decodeIfPresent(String.self, forKey: .email)
        firstName = try container.decodeIfPresent(String.self, forKey: .firstName)
        lastName = try container.decodeIfPresent(String.self, forKey: .lastName)
        role = try container.decodeIfPresent(String.self, forKey: .role)
        tempPassword = try container.decodeIfPresent(Bool.self, forKey: .tempPassword) ?? false
        permissions = try container.decodeIfPresent(Permissions.self, forKey: .permissions) ?? Permissions()
    }

    var displayName: String {
        let name = [firstName, lastName].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " ")
        return name.isEmpty ? username : name
    }
}

/// Only the flags the app uses. Levels for `memberAdmin`: 0 none, 1 read, 2 write, 3 delete.
struct Permissions: Codable, Sendable {
    var memberAdmin: Int = 0

    enum CodingKeys: String, CodingKey {
        case memberAdmin = "member_admin"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        memberAdmin = try container.decodeIfPresent(Int.self, forKey: .memberAdmin) ?? 0
    }

    var canReadMembers: Bool { memberAdmin >= 1 }
    var canWriteMembers: Bool { memberAdmin >= 2 }
}
