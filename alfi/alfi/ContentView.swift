import WebKit
import SwiftUI

let forest = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(red: 0.045, green: 0.13, blue: 0.11, alpha: 1) : UIColor(red: 0.95, green: 0.97, blue: 0.93, alpha: 1)
})
let lime = Color(uiColor: UIColor { traits in
    traits.userInterfaceStyle == .dark ? UIColor(red: 0.79, green: 0.97, blue: 0.53, alpha: 1) : UIColor(red: 0.08, green: 0.36, blue: 0.24, alpha: 1)
})

struct ContentView: View {
    @AppStorage("introduced") var introduced = false
    @AppStorage("theme") var theme = "Dark"
    @State private var study = Study()
    #if DEBUG
    @State private var tab = UserDefaults.standard.integer(forKey: "previewTab")
    #else
    @State private var tab = 0
    #endif
    @State private var browser = Browser()
    @State private var replay = false
    @State private var practiceID = UUID()

    var body: some View {
        Group {
            if introduced {
                TabView(selection: $tab) {
                    simulator.tabItem { Label("Simulator", systemImage: "chart.xyaxis.line") }.tag(0)
                    Practice().id(practiceID).tabItem { Label("Practice", systemImage: "flame") }.tag(1)
                    DictionaryView().tabItem { Label("Glossary", systemImage: "book") }.tag(2)
                    Profile(replay: $replay).tabItem { Label("You", systemImage: "person.crop.circle") }.tag(3)
                }
                .sheet(isPresented: $replay) { Lesson(repeatMode: true) { replay = false } }
                .onChange(of: Services.shared.destination, initial: true) { _, url in
                    if let url {
                        replay = false
                        tab = 0
                        browser.load(url)
                        Services.shared.destination = nil
                    }
                }
                .onChange(of: Services.shared.showPractice, initial: true) { _, show in
                    if show {
                        replay = false
                        practiceID = UUID()
                        tab = 1
                        Services.shared.showPractice = false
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

    var simulator: some View {
        VStack(spacing: 0) {
            HStack {
                Button { browser.web.goBack() } label: { Image(systemName: "chevron.left").frame(width: 44,height: 44) }
                    .disabled(!browser.back).accessibilityLabel("Back")
                Text("Alfie").bold()
                Spacer()
                Menu {
                    Button("Repeat lesson") { replay = true }
                    Button("Reload") { browser.reload() }
                    Link("App settings", destination: URL(string: UIApplication.openSettingsURLString)!)
                } label: { Image(systemName: "ellipsis.circle").frame(width: 44,height: 44) }
            }.padding(.horizontal, 6)
            WebScreen(browser: browser)
        }.background(forest)
        .onAppear {
            if browser.web.url == nil && !browser.web.isLoading && Services.shared.destination == nil { browser.load(Settings.home) }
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
            Text(text).bold().frame(maxWidth: .infinity).padding().foregroundStyle(forest).background(lime, in: Capsule())
        }
    }
}
