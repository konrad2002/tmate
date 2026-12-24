import Foundation

/// Converts member values between their stored JSON shape and what the screens show and edit.
/// See the "How each type is stored" table in `tmate-server/AGENTS.md`.
enum FieldValue {
    /// Text for the read-only member sheet. Empty if there is no value.
    static func display(_ value: JSONValue?, field: Field) -> String {
        guard let value, !value.isNull else { return "" }
        switch field.type {
        case .date:
            guard let components = dateComponents(value), let date = Calendar.current.date(from: components) else {
                return value.plainText
            }
            return date.formatted(.dateTime.day(.twoDigits).month(.twoDigits).year())
        case .boolean:
            return value.boolValue.map { $0 ? "Ja" : "Nein" } ?? value.plainText
        case .select:
            return value.stringValue.map(field.optionLabel) ?? value.plainText
        case .multiSelect:
            return (value.arrayValue ?? [])
                .compactMap(\.stringValue)
                .map(field.optionLabel)
                .joined(separator: ", ")
        case .courses:
            let count = value.arrayValue?.count ?? 0
            return count == 1 ? "1 Kurs" : "\(count) Kurse"
        default:
            return value.plainText
        }
    }

    /// The day of a date value. The server sends `2024-05-01T00:00:00Z` (UTC midnight), and only the day
    /// part matters, so it is read without any time zone conversion.
    static func dateComponents(_ value: JSONValue) -> DateComponents? {
        guard let text = value.stringValue, text.count >= 10 else { return nil }
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return DateComponents(year: parts[0], month: parts[1], day: parts[2])
    }

    static func date(_ value: JSONValue?) -> Date? {
        guard let value, let components = dateComponents(value) else { return nil }
        return Calendar.current.date(from: components)
    }

    /// `YYYY-MM-DD`, which the server parses back into a date.
    static func dateValue(_ date: Date) -> JSONValue {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return .string(String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0))
    }
}
