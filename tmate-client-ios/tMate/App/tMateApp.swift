import SwiftUI

@main
struct TMateApp: App {
    @State private var session = Session()
    @State private var directory = MemberDirectory()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .environment(directory)
        }
    }
}
