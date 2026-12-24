import Foundation

/// Navigation value for a member's sheet. Only the id: the detail view reads the current state of the
/// member from the `MemberDirectory`, so edits show up everywhere.
struct MemberRoute: Hashable {
    let id: String
}
