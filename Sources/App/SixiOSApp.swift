import SwiftUI
import UIKit

final class SixAppDelegate: NSObject, UIApplicationDelegate {
    static var lockPortrait: Bool = false

    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        SixAppDelegate.lockPortrait ? .portrait : .allButUpsideDown
    }
}

@main
struct SixiOSApp: App {
    @UIApplicationDelegateAdaptor(SixAppDelegate.self) var appDelegate
    @StateObject private var store = AppStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(store.player)
                .preferredColorScheme(.dark)
        }
    }
}
