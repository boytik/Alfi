import SwiftUI
import UserNotifications
import AppsFlyerLib

@main
struct AlfieApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @Environment(\.scenePhase) var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onChange(of: phase, initial: true) { _, value in
                    if value == .active { Services.shared.activate() }
                }
                .onOpenURL { Services.shared.open($0) }
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    if let url = activity.webpageURL { Services.shared.open(url) }
                }
        }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        let stop = UNNotificationAction(identifier: "stop.daily", title: "Turn off daily reminders")
        let category = UNNotificationCategory(identifier: Reminder.id, actions: [stop], intentIdentifiers: [])
        UNUserNotificationCenter.current().setNotificationCategories([category])
        Services.shared.configure(options)
        return true
    }

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken token: Data) {
        Services.shared.register(token)
    }

    func application(_ application: UIApplication,
                     didReceiveRemoteNotification userInfo: [AnyHashable: Any],
                     fetchCompletionHandler completion: @escaping (UIBackgroundFetchResult) -> Void) {
        Services.shared.receivePush(userInfo)
        guard let content = RemotePush.content(for: userInfo) else {
            completion(.noData)
            return
        }
        let id = (userInfo["notification_id"] ?? userInfo["notificationID"] ?? userInfo["id"]) as? String
        let request = UNNotificationRequest(identifier: "remote." + (id ?? UUID().uuidString), content: content, trigger: nil)
        Task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            guard [.authorized, .provisional, .ephemeral].contains(status) else {
                completion(.noData)
                return
            }
            do {
                try await UNUserNotificationCenter.current().add(request)
                completion(.newData)
            } catch { completion(.failed) }
        }
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound, .badge]
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        if response.notification.request.identifier == Reminder.id {
            if response.actionIdentifier == "stop.daily" {
                center.removePendingNotificationRequests(withIdentifiers: [Reminder.id])
            }
            return
        }
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        await MainActor.run {
            Services.shared.tapped(response.notification.request.content.userInfo,
                                   remote: response.notification.request.trigger is UNPushNotificationTrigger)
        }
    }
}
