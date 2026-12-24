import Foundation

/// Result of `GET /card/scan/:cardId`.
struct ScannedCard: Decodable, Sendable {
    let cardId: String
    let member: Member

    enum CodingKeys: String, CodingKey {
        case cardId = "card_id"
        case member
    }
}

/// Result of `GET /card/member/:id`.
struct CardStatus: Decodable, Sendable {
    let cardId: String?

    enum CodingKeys: String, CodingKey {
        case cardId = "card_id"
    }
}

enum CardId {
    /// Crockford base32: no I, L, O, U.
    private static let alphabet = Set("0123456789ABCDEFGHJKMNPQRSTVWXYZ")

    /// Turns a scanned or typed card id into the stored `XXXX-XXXX-XXXX` form, with the same rules as the
    /// server (`card.NormalizeCardId`): case, spaces and dashes are ignored, O → 0, I and L → 1.
    /// Returns nil if the text cannot be a card id (e.g. a QR code of something else).
    static func normalize(_ input: String) -> String? {
        var chars: [Character] = []
        for c in input.uppercased() {
            switch c {
            case " ", "-", "\t", "\n", "\r": continue
            case "O": chars.append("0")
            case "I", "L": chars.append("1")
            default:
                guard alphabet.contains(c) else { return nil }
                chars.append(c)
            }
        }
        guard chars.count == 12 else { return nil }
        return [chars[0..<4], chars[4..<8], chars[8..<12]].map { String($0) }.joined(separator: "-")
    }
}
