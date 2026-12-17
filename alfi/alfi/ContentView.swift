import WebKit
import SwiftUI

let forest = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(red: 0.045, green: 0.13, blue: 0.11, alpha: 1) : UIColor(red: 0.95, green: 0.97, blue: 0.93, alpha: 1)
})
let lime = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(red: 0.51, green: 0.91, blue: 0.58, alpha: 1) : UIColor(red: 0.08, green: 0.36, blue: 0.24, alpha: 1)
})

struct ContentView: View {
    @AppStorage("introduced") var introduced = false
    @AppStorage("theme") var theme = "Dark"
    @State private var study = Study()
    @State private var browser = Browser()

    var body: some View {
        Group {
            if introduced {
                WebScreen(browser: browser)
                    .background(forest.ignoresSafeArea())
                    .onChange(of: Services.shared.destination, initial: true) { _, url in
                        if let url {
                            browser.load(url)
                            Services.shared.destination = nil
                        } else if browser.web.url == nil && !browser.web.isLoading && !browser.failed {
                            browser.load(Settings.home)
                        }
                    }
            } else {
                Lesson(repeatMode: false) {
                    introduced = true
                    Services.shared.activate()
                }
            }
        }
        .environment(study)
        .tint(lime)
        .preferredColorScheme(theme == "System" ? nil : theme == "Light" ? .light : .dark)
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
            study.today = Record.day()
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
            study.today = Record.day()
        }
    }

}

extension View {
    func panel() -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading).padding(18)
            .background(.primary.opacity(0.055), in: .rect(cornerRadius: 22))
    }
}

struct ActionButton: View {
    let text: String
    let action: () -> Void
    init(_ text: String, action: @escaping () -> Void) { self.text = text; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(text).bold().frame(maxWidth: .infinity).padding().foregroundStyle(.white)
                .background(Color(red: 0.055, green: 0.55, blue: 0.29), in: .rect(cornerRadius: 18))
                .shadow(color: Color(red: 0.04, green: 0.38, blue: 0.2), radius: 0, y: 4)
        }
    }
}
