// Empty app: Xcode builds a UI test runner only next to a target app. The agent drives other apps by bundle id.
import SwiftUI

@main
struct NavloomHostApp: App {
    var body: some Scene { WindowGroup { Text("navloom") } }
}
