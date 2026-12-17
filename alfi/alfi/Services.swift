import UIKit
import Observation
import UserNotifications
import AppTrackingTransparency
import AppsFlyerLib

enum Settings {
    static let home = URL(string: "https://alfiecharts.com/")!
    static let api = URL(string: "https://api.alfiecharts.com")!
    static let appKey: String? = nil
    static let devKey = Bundle.main.object(forInfoDictionaryKey: "AlfieDevKey") as? String
    static func trusted(_ url: URL) -> Bool {
        url.scheme == "https" && url.host?.lowercased() == home.host &&
        (url.port == nil || url.port == 443) && url.user == nil && url.password == nil
    }
}

@Observable final class Services {
    static let shared = Services()
    var destination: URL?
    private var ready = false
    private var requesting = false
    private var started = false
    private var token: Data?
    private var registration: Task<Void, Never>?
    private var askedForPush = false
    private var enabled = false

    func configure(_ options: [UIApplication.LaunchOptionsKey: Any]?) {
        registerDevice()
        UIApplication.shared.registerForRemoteNotifications()
        guard let key = Settings.devKey, !key.isEmpty else { return }
        enabled = true
        let sdk = AppsFlyerLib.shared()
        #if DEBUG
        sdk.useUninstallSandbox = true
        #endif
        sdk.initialize(devKey: key, appId: "6845972617")
        sdk.handleLaunchOptions(options)
        sdk.registerSessionReadyListener {
            Task { @MainActor in
                self.ready = true
                self.activate()
            }
        }
    }

    func activate() {
        guard UserDefaults.standard.bool(forKey: "introduced"), UIApplication.shared.applicationState == .active else { return }
        guard !requesting else { return }
        requesting = true
        Task {
            defer { requesting = false }
            if enabled && ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
                _ = await ATTrackingManager.requestTrackingAuthorization()
            }
            while UIApplication.shared.applicationState != .active {
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
            }
            let center = UNUserNotificationCenter.current()
            var status = await center.notificationSettings().authorizationStatus
            if !askedForPush && status == .notDetermined {
                askedForPush = true
                _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
                status = await center.notificationSettings().authorizationStatus
            }
            if [.authorized, .provisional, .ephemeral].contains(status), token == nil {
                UIApplication.shared.registerForRemoteNotifications()
            }
            guard enabled, ready else { return }
            guard ATTrackingManager.trackingAuthorizationStatus != .notDetermined else { return }
            ready = false
            do { try await AppsFlyerLib.shared().start() } catch { ready = true; return }
            started = true
            if let token { AppsFlyerLib.shared().registerUninstall(token) }
            registerDevice()
        }
    }

    func register(_ data: Data) {
        token = data
        if started { AppsFlyerLib.shared().registerUninstall(data) }
        registerDevice()
    }

    private func registerDevice() {
        let id = DeviceRegistry.webDeviceID
        let info = Bundle.main.infoDictionary
        var body = ["device_id": id, "platform": "ios", "bundle_id": Bundle.main.bundleIdentifier ?? "",
                    "app_version": info?["CFBundleShortVersionString"] as? String ?? "",
                    "build": info?["CFBundleVersion"] as? String ?? "",
                    "os_version": UIDevice.current.systemVersion, "locale": Locale.preferredLanguages.first ?? "en"]
        if let token {
            body["apns_token"] = token.map { String(format: "%02x", $0) }.joined()
            body["apns_env"] = DeviceRegistry.apnsEnvironment()
        }
        if started && ATTrackingManager.trackingAuthorizationStatus == .authorized {
            body["appsflyer_id"] = AppsFlyerLib.shared().getAppsFlyerUID()
            body["idfv"] = UIDevice.current.identifierForVendor?.uuidString
        }
        post("device/register", body: body)
    }

    private func post(_ path: String, body: [String:String]? = nil) {
        let base = Settings.api
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        if let body {
            request.httpBody = try? JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(Settings.appKey, forHTTPHeaderField: "X-App-Key")
        }
        let previous = body == nil ? nil : registration
        let task = Task {
            await previous?.value
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    print("Alfie API rejected request")
                    return
                }
            } catch { print("Alfie API unavailable") }
        }
        if body != nil { registration = task }
    }

    func open(_ url: URL) {
        guard Settings.trusted(url) else { return }
        destination = url
        if enabled { AppsFlyerLib.shared().handleUniversalLink(url) }
    }

    func receivePush(_ info: [AnyHashable:Any]) {
        if enabled { AppsFlyerLib.shared().handlePushNotification(info) }
    }

    func tapped(_ info: [AnyHashable:Any], remote: Bool) {
        if remote { receivePush(info) }
        guard let route = DeviceRegistry.parsePushRoute(from: info) else { return }
        if let url = route.url, Settings.trusted(url) { destination = url }
        if let pid = route.pid,
           pid.range(of: "^[a-zA-Z0-9_-]{1,128}$", options: .regularExpression) != nil {
            post("push/\(pid)/clicked")
        }
    }
}
