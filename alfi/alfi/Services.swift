import UIKit
import Observation
import UserNotifications
import AppTrackingTransparency
import AppsFlyerLib

enum Settings {
    static let home = URL(string: "https://alfiecharts.com/")!
    static let api: URL? = nil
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
    var showPractice = false
    private var ready = false
    private var requesting = false
    private var started = false
    private var token: Data?
    private var enabled = false

    func configure(_ options: [UIApplication.LaunchOptionsKey: Any]?) {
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
        Task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            if [.authorized, .provisional, .ephemeral].contains(status), token == nil {
                UIApplication.shared.registerForRemoteNotifications()
            }
        }
        guard enabled, ready, !requesting else { return }
        requesting = true
        Task {
            defer { requesting = false }
            if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
                _ = await ATTrackingManager.requestTrackingAuthorization()
            }
            guard ATTrackingManager.trackingAuthorizationStatus != .notDetermined else { return }
            ready = false
            do { try await AppsFlyerLib.shared().start() } catch { ready = true; return }
            started = true
            if let token { register(token) }
        }
    }

    func register(_ data: Data) {
        token = data
        if started { AppsFlyerLib.shared().registerUninstall(data) }
        guard Settings.api != nil else { return }
        let defaults = UserDefaults.standard
        let id = defaults.string(forKey: "installation") ?? UUID().uuidString
        defaults.set(id, forKey: "installation")
        let info = Bundle.main.infoDictionary
        var body = ["device_id": id, "platform": "ios", "bundle_id": Bundle.main.bundleIdentifier ?? "",
                    "app_version": info?["CFBundleShortVersionString"] as? String ?? "",
                    "build": info?["CFBundleVersion"] as? String ?? "",
                    "os_version": UIDevice.current.systemVersion, "locale": Locale.preferredLanguages.first ?? "en",
                    "apns_token": data.map { String(format: "%02x", $0) }.joined()]
        #if DEBUG
        body["apns_env"] = "sandbox"
        #else
        body["apns_env"] = "production"
        #endif
        if started && ATTrackingManager.trackingAuthorizationStatus == .authorized {
            body["appsflyer_id"] = AppsFlyerLib.shared().getAppsFlyerUID()
            body["idfv"] = UIDevice.current.identifierForVendor?.uuidString
        }
        post("device/register", body: body)
    }

    private func post(_ path: String, body: [String:String]? = nil) {
        guard let base = Settings.api, base.scheme == "https" else { return }
        var request = URLRequest(url: base.appendingPathComponent(path))
        request.httpMethod = "POST"
        if let body {
            request.httpBody = try? JSONEncoder().encode(body)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(Settings.appKey, forHTTPHeaderField: "X-App-Key")
        }
        Task {
            do {
                let (_, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    print("Alfie API rejected request")
                    return
                }
            } catch { print("Alfie API unavailable") }
        }
    }

    func open(_ url: URL) {
        guard Settings.trusted(url) else { return }
        destination = url
        if enabled { AppsFlyerLib.shared().handleUniversalLink(url) }
    }

    func tapped(_ info: [AnyHashable:Any]) {
        if enabled { AppsFlyerLib.shared().handlePushNotification(info) }
        let nested = ["data","notification","payload"].compactMap { info[$0] as? [String:Any] }.first
        func field(_ key: String) -> String? { (info[key] ?? nested?[key]) as? String }
        let url = field("url").flatMap { URL(string: $0) }
        if let url, Settings.trusted(url) { destination = url }
        let query = url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems
        if let pid = field("pid") ?? query?.first(where: { $0.name == "pid" })?.value,
           pid.range(of: "^[a-zA-Z0-9_-]{1,128}$", options: .regularExpression) != nil {
            post("push/\(pid)/clicked")
        }
    }
}
