import SwiftUI
import UIKit
import FirebaseCore

@main
struct vybeApp: App {

    @UIApplicationDelegateAdaptor(AppDelegate.self)
    var delegate
    @StateObject private var accountStore = AccountStore()

    var body: some Scene {
        WindowGroup {
            AccountRootView().environmentObject(accountStore)
        }
    }
}

class AppDelegate: NSObject, UIApplicationDelegate {

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions:
        [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        FirebaseApp.configure()
        return true
    }
}
