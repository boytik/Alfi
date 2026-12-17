let target = "https://alfiecharts.com/practice?pid=demo-1"
for key in ["data", "notification", "payload"] {
    let push: [String: Any] = [key: ["url": target, "message": "Example"]]
    let route = DeviceRegistry.parsePushRoute(from: push)
    precondition(route?.pid == "demo-1" && route?.url?.absoluteString == target)
    let local = RemotePush.content(for: push)
    precondition(local?.body == "Example")
    precondition(DeviceRegistry.parsePushRoute(from: local!.userInfo) == route)
}
precondition(DeviceRegistry.parsePushRoute(from: ["url": "javascript:alert(1)"]) == nil)
precondition(DeviceRegistry.parsePushRoute(from: ["pid": "test", "url": target])?.pid == "test")
precondition(RemotePush.content(for: ["aps": ["alert": "Shown"], "body": "Duplicate"]) == nil)
precondition(RemotePush.content(for: ["af-uninstall-tracking": 1, "body": "Ignore"]) == nil)
precondition(RemotePush.content(for: ["aps": ["content-available": 1]]) == nil)
for (value, expected) in [("development", "sandbox"), ("production", "production")] {
    let profile = try PropertyListSerialization.data(fromPropertyList: ["Entitlements": ["aps-environment": value]],
                                                     format: .xml, options: 0)
    precondition(DeviceRegistry.apnsEnvironment(provisionData: profile) == expected)
}
print("Push payload, routing and APNs environment checks passed")
