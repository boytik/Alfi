import SwiftUI
import UserNotifications

enum Reminder {
    nonisolated static let id = "alfie.daily.practice"

    static func schedule(_ date: Date) async throws -> Bool {
        let center = UNUserNotificationCenter.current()
        guard try await center.requestAuthorization(options: [.alert, .sound, .badge]) else { return false }
        let content = UNMutableNotificationContent()
        content.title = "Your daily candle"
        content.body = "Take a minute to read a chart in Alfie."
        content.sound = .default
        content.categoryIdentifier = id
        let time = Calendar.current.dateComponents([.hour,.minute], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
        try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        UIApplication.shared.registerForRemoteNotifications()
        return true
    }
}

struct ReminderPicker: View {
    @State private var date = Calendar.current.date(bySettingHour: 18, minute: 0, second: 0, of: .now) ?? .now
    @State private var enabled = false
    @State private var busy = false
    @State private var error = ""
    @Environment(\.scenePhase) private var phase
    var done: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: 16) {
            DatePicker("Daily reminder", selection: $date, displayedComponents: .hourAndMinute)
            if !error.isEmpty {
                Text(error).font(.footnote)
                Link("Open settings", destination: URL(string: UIApplication.openSettingsURLString)!)
            }
            ActionButton(enabled ? "Save reminder" : "Enable reminder") {
                busy = true
                Task {
                    defer { busy = false }
                    do {
                        if try await Reminder.schedule(date) {
                            enabled = true
                            error = ""
                            done?()
                        } else { error = "Allow notifications in Settings to use reminders." }
                    } catch { self.error = "Unable to save. Please try again." }
                }
            }
            if enabled {
                Button("Turn off reminder") {
                    UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [Reminder.id])
                    enabled = false
                    error = ""
                }
            }
        }
        .disabled(busy)
        .task(id: phase) {
            guard phase == .active else { return }
            let center = UNUserNotificationCenter.current()
            let pending = await center.pendingNotificationRequests()
            if let trigger = pending.first(where: { $0.identifier == Reminder.id })?.trigger as? UNCalendarNotificationTrigger {
                enabled = true
                date = trigger.nextTriggerDate() ?? date
                if await center.notificationSettings().authorizationStatus == .denied {
                    error = "Notifications are disabled in Settings."
                } else { error = "" }
            }
        }
    }
}

struct Confetti: View {
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var burst = false
    var body: some View {
        GeometryReader { geo in
            if !reduced {
                ForEach(0..<30, id: \.self) { i in
                    Capsule().fill([lime, Color.orange, .mint, .pink][i % 4])
                        .frame(width: 6, height: 12)
                        .rotationEffect(.degrees(Double(i * (burst ? 73 : 9))))
                        .position(x: geo.size.width * (burst ? CGFloat((i*37)%101)/100 : 0.5),
                                  y: burst ? geo.size.height * CGFloat(60+i%7*7)/100 : 5)
                        .opacity(burst ? 0 : 1)
                        .animation(.easeOut(duration: 1.4).delay(Double(i%6)*0.065), value: burst)
                }
            }
        }.onAppear { burst = true }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct Lesson: View {
    let repeatMode: Bool
    let finish: () -> Void
    @Environment(Study.self) private var study
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var page = 0
    @State private var red: Bool?
    @State private var branded = false
    private let titles = ["Welcome to Alfie", "Where are you starting?", "What’s your goal?", "Red or green?", "First candle!", "Set your daily goal", "Stay consistent", "Your plan is ready"]
    var body: some View {
        VStack(spacing: 18) {
            HStack {
                Image(systemName: "chart.bar.xaxis")
                Text("Alfie").font(.title2.bold())
                    .scaleEffect(branded || reduced ? 1 : 0.7)
                    .onAppear { withAnimation(reduced ? nil : .spring(duration: 0.65)) { branded = true } }
                Spacer()
                Text("\(page+1) / 8").font(.caption.monospacedDigit())
                Button(repeatMode ? "Close" : "Skip", action: finish)
            }.foregroundStyle(lime)
            ProgressView(value: Double(page+1), total: 8)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if [0,3,6].contains(page) {
                        LessonArtwork(page: page == 0 ? 0 : page == 3 ? 1 : 2, answer: red)
                            .frame(height: page == 0 ? 250 : 208)
                    } else {
                        Image(systemName: ["","graduationcap.fill","scope","","medal.fill","timer","","checkmark.seal.fill"][page])
                            .font(.system(size: 66)).foregroundStyle(lime).frame(height: 130)
                            .frame(maxWidth: .infinity).background(lime.opacity(0.08), in: .rect(cornerRadius: 28))
                    }
                    Text(titles[page]).font(.largeTitle.bold())
                    detail
                }.frame(maxWidth: .infinity, alignment: .leading)
            }
            .id(page)
            .transition(reduced ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
            if page != 6 {
                ActionButton(page == 7 ? "Open simulator" : page == 0 ? "Get started" : "Continue") {
                    if page == 7 { finish() } else { page += 1 }
                }.disabled(page == 3 && red == nil).opacity(page == 3 && red == nil ? 0.45 : 1)
            } else { Button("Continue without changes") { page = 7 } }
        }
        .padding(22).background(LinearGradient(colors: [lime.opacity(0.09), .clear], startPoint: .top, endPoint: .center).background(forest).ignoresSafeArea())
        .overlay { if page == 4 { Confetti() } }
        .animation(reduced ? nil : .spring(duration: 0.42, bounce: 0.09), value: page)
        .animation(reduced ? nil : .easeInOut(duration: 0.3), value: red)
        .sensoryFeedback(.selection, trigger: page)
        .sensoryFeedback(trigger: red) { _, value in value == true ? .success : .warning }
    }

    @ViewBuilder private var detail: some View {
        @Bindable var model = study
        switch page {
        case 0:
            Text("Slide across the chart to compare opening and closing prices. Practice with virtual funds only.")
        case 1: choices(Study.levels, $model.record.level)
        case 2: choices(Study.goals, $model.record.focus)
        case 3:
            Text("The price opens at $10, rises to $14 and closes at $9. What color is the candle?")
            HStack {
                ForEach([true,false], id: \.self) { value in
                    Button {
                        guard red == nil else { return }
                        red = value
                        if !study.record.firstLesson {
                            study.record.firstLesson = true
                            study.record.complete(day: Record.day(), right: value)
                        }
                    } label: {
                        Label(value ? "Red" : "Green", systemImage: value ? "arrow.down.right" : "arrow.up.right")
                            .frame(maxWidth: .infinity).padding()
                            .background(lime.opacity(red == value ? 0.24 : 0.08), in: Capsule())
                    }
                }
            }
            if let red { Text((red ? "Correct! " : "It’s red. ") + "The close was $1 below the open. The peak doesn’t decide the color.").foregroundStyle(lime) }
        case 4: Text("You read your first candle. The body shows the move from open to close. The wick shows how far the price travelled.")
        case 5:
            Text("Choose how much time you want to spend exploring charts each day.")
            choices(["5 minutes","10 minutes","15 minutes"], Binding(get: { study.record.minutes/5-1 }, set: { study.record.minutes = ($0+1)*5 }))
        case 6:
            Text("Choose a daily reminder to practice. Touch and hold a reminder to turn it off.")
            ReminderPicker { page = 7 }
        default:
            Text(Study.goals[study.record.focus]).font(.title2.bold())
            Text("\(Study.levels[study.record.level]) · \(study.record.minutes) min a day").foregroundStyle(lime)
            Text(study.recommendation)
            Text("Explore the lessons in Academy, then try a virtual trade. Review your results in Progress.").panel()
        }
    }

    func choices(_ labels: [String], _ selection: Binding<Int>) -> some View {
        ForEach(labels.indices, id: \.self) { i in
            Button { selection.wrappedValue = i } label: {
                HStack {
                    Text(labels[i]).foregroundStyle(.primary)
                    Spacer()
                    Image(systemName: selection.wrappedValue == i ? "checkmark.circle.fill" : "circle")
                }.panel()
                    .background(lime.opacity(selection.wrappedValue == i ? 0.1 : 0), in: .rect(cornerRadius: 22))
                    .overlay(RoundedRectangle(cornerRadius: 22).stroke(lime.opacity(selection.wrappedValue == i ? 0.7 : 0), lineWidth: 1.5))
            }.accessibilityAddTraits(selection.wrappedValue == i ? .isSelected : [])
        }
    }
}
