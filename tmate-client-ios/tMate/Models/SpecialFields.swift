import Foundation

/// Maps roles to the actual field names (`config/special_fields.json` on the server).
/// Never hardcode field names, look them up here.
struct SpecialFields: Codable, Sendable {
    var firstName: String
    var lastName: String
    var eMail: String
    var eMail2: String?
    var family: String?
    var attestDate: String?
    var attestRequired: String?
    var courses: String?

    enum CodingKeys: String, CodingKey {
        case firstName = "first_name"
        case lastName = "last_name"
        case eMail = "e_mail"
        case eMail2 = "e_mail_2"
        case family
        case attestDate = "attest_date"
        case attestRequired = "attest_required"
        case courses
    }
}
