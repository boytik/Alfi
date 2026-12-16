import SwiftUI

struct Practice: View {
    @Environment(Study.self) private var study
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pulse = false
    @State private var showDaily = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    let record = study.record
                    let streak = record.streak(study.today)
                    let time = record.seconds[study.today, default: 0]
                    let goal = record.minutes * 60
                    HStack {
                        Image(systemName: "flame.fill").font(.largeTitle).foregroundStyle(.orange)
                            .scaleEffect(pulse && streak > 0 ? 1.12 : 1, anchor: .bottom)
                            .onAppear { if !reduced { withAnimation(.easeInOut(duration: 0.6).repeatCount(4, autoreverses: true)) { pulse = true } } }
                        Text("\(streak) day streak").bold()
                        Spacer()
                        Text(String(format: "%d:%02d / %d min", time/60,time%60,record.minutes)).monospacedDigit()
                    }
                    ProgressView(value: Double(min(time,goal)), total: Double(goal))
                    if time >= goal { Label("Daily goal reached", systemImage: "checkmark.seal.fill").foregroundStyle(lime) }
                    if record.daily.contains(study.today) {
                        Label("Daily challenge complete", systemImage: "checkmark.circle.fill").panel()
                    } else {
                        Button { showDaily = true } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                Label("DAILY CHALLENGE", systemImage: "sun.max.fill").font(.caption.bold())
                                Text(Study.topics[study.today % 3]).font(.title2.bold())
                                Text("Solve today’s chart  →")
                            }.panel().foregroundStyle(forest).background(lime, in: .rect(cornerRadius: 22))
                        }
                    }
                    Text("Candle trainer").font(.title.bold())
                    Text(study.recommendation).foregroundStyle(.secondary)
                    ForEach(0..<3, id: \.self) { i in
                        let topic = study.order[i]
                        NavigationLink {
                            Trainer(topic: topic, daily: false, day: study.today)
                        } label: {
                            HStack {
                                Label(Study.topics[topic], systemImage: ["arrow.up.arrow.down","ruler","chart.bar.fill"][topic])
                                Spacer()
                                Image(systemName: "chevron.right")
                            }.panel()
                        }
                    }
                    Text("Complete a question each day to keep your streak. Progress covers native lessons and practice on this iPhone.").font(.footnote).foregroundStyle(.secondary)
                }.padding(20)
            }.background(forest).navigationTitle("Practice")
            .navigationDestination(isPresented: $showDaily) {
                Trainer(topic: study.today % 3, daily: true, day: study.today)
            }
            .onChange(of: study.today) { showDaily = false }
        }
    }
}

struct Trainer: View {
    let topic: Int
    let daily: Bool
    let day: Int
    @Environment(Study.self) private var study
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var seed = Int.random(in: 0..<10000)
    @State private var selection: String?
    @State private var visible = false
    @State private var reached = false
    private var item: Exercise {
        Exercise(seed: daily ? day : seed, topic: topic, level: daily ? 1 : study.record.level)
    }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(item.question).font(.title.bold())
                HStack(spacing: 34) {
                    let scale = 134 / CGFloat(item.high - item.low)
                    ZStack {
                        Rectangle().frame(width: 2, height: 134)
                        RoundedRectangle(cornerRadius: 3).frame(width: 34, height: max(3,CGFloat(abs(item.close-item.open))*scale))
                            .offset(y: CGFloat(item.high+item.low-item.open-item.close)*scale/2)
                    }.foregroundStyle(Color.primary)
                    VStack(alignment: .leading, spacing: 9) {
                        Text("HIGH    $\(item.high)")
                        Text("OPEN    $\(item.open)")
                        Text("CLOSE   $\(item.close)")
                        Text("LOW     $\(item.low)")
                    }.font(.body.monospaced())
                }.frame(maxWidth: .infinity).panel()
                ForEach(item.options, id: \.self) { value in
                    Button {
                        guard selection == nil else { return }
                        selection = value
                        study.record.complete(day: Record.day(), right: value == item.answer, challenge: daily)
                    } label: {
                        HStack {
                            Text(value)
                            Spacer()
                            if selection == value { Image(systemName: value == item.answer ? "checkmark.circle.fill" : "xmark.circle") }
                        }.panel()
                    }
                }
                if let selection {
                    Text(selection == item.answer ? "Correct!" : "Review the candle").bold()
                    Text(item.hint)
                    ActionButton(daily ? (selection == item.answer ? "Done" : "Try again") : "Next candle") {
                        if daily && selection == item.answer { dismiss() }
                        else {
                            self.selection = nil
                            seed += 1
                        }
                    }
                }
                if reached { Text("Daily goal reached!").foregroundStyle(lime) }
            }.padding()
        }
        .background(forest)
        .navigationTitle(daily ? "Daily challenge" : Study.topics[topic])
        .navigationBarTitleDisplayMode(.inline)
        .overlay { if selection == item.answer || reached { Confetti() } }
        .sensoryFeedback(trigger: selection) { _, value in
            guard let value else { return nil }
            return value == item.answer ? .success : .warning
        }
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .onChange(of: study.today) { _, current in if daily && day != current { dismiss() } }
        .task(id: visible && phase == .active && selection == nil) {
            guard visible && phase == .active && selection == nil else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
                let today = Record.day()
                study.record.seconds[today, default: 0] += 1
                reached = study.record.seconds[today] == study.record.minutes * 60
            }
        }
    }
}
