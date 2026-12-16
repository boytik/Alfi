import SwiftUI

struct Profile: View {
    @Environment(Study.self) private var study
    @AppStorage("theme") private var theme = "Dark"
    @Binding var replay: Bool

    var body: some View {
        @Bindable var model = study
        NavigationStack {
            Form {
                Section("Your plan") {
                    Picker("Experience", selection: $model.record.level) {
                        ForEach(Study.levels.indices, id: \.self) { Text(Study.levels[$0]) }
                    }
                    Picker("Goal", selection: $model.record.focus) {
                        ForEach(Study.goals.indices, id: \.self) { Text(Study.goals[$0]) }
                    }
                    Picker("Daily practice", selection: $model.record.minutes) {
                        ForEach([5,10,15], id: \.self) { Text("\($0) min") }
                    }
                    Button("Repeat lesson") { replay = true }
                }
                Section("Achievements") {
                    let r = study.record
                    badge("First candle", "medal.fill", r.firstLesson)
                    badge("First daily challenge", "sun.max.fill", !r.daily.isEmpty)
                    badge("10 correct answers", "star.fill", r.correct >= 10)
                    badge("3 days in a row", "flame.fill", r.best >= 3)
                    badge("7 days in a row", "trophy.fill", r.best >= 7)
                    Text("\(r.correct) correct · \(r.attempts) completed · Best streak \(r.best)").font(.footnote)
                }
                Section("Practice notifications") { ReminderPicker() }
                Section {
                    Picker("Appearance", selection: $theme) {
                        ForEach(["System","Light","Dark"], id: \.self) { Text($0) }
                    }.pickerStyle(.segmented)
                } header: { Text("App theme") } footer: { Text("The web simulator has its own theme setting.") }
            }.scrollContentBackground(.hidden).background(forest).navigationTitle("You")
        }
    }
    func badge(_ name: String, _ symbol: String, _ unlocked: Bool) -> some View {
        HStack {
            Image(systemName: symbol).frame(width: 34, height: 34)
                .foregroundStyle(unlocked ? lime : Color.secondary)
                .background(lime.opacity(unlocked ? 0.16 : 0.04), in: Circle())
            Text(name)
            Spacer()
            Image(systemName: unlocked ? "checkmark.circle.fill" : "lock")
                .accessibilityLabel(unlocked ? "Unlocked" : "Locked")
        }
    }
}

struct DictionaryView: View {
    @State private var query = ""
    private let terms = [
        "Ask":"The lowest price a seller currently offers.",
        "Bearish":"Describes downward movement or an expectation of falling prices.",
        "Bid":"The highest price a buyer currently offers.",
        "Body":"The part of a candle between the opening and closing prices.",
        "Bullish":"Describes upward movement or an expectation of rising prices.",
        "Candlestick":"A chart symbol showing open, high, low and close for one period.",
        "Close":"The final price of the period.",
        "Doji":"A candle with an open and close at nearly the same level.",
        "High":"The highest price reached during the period.",
        "Low":"The lowest price reached during the period.",
        "Open":"The first price of the period.",
        "Range":"High minus low. A high of $14 and low of $9 give a $5 range.",
        "Resistance":"An area where rising prices have previously stalled.",
        "Spread":"The difference between ask and bid.",
        "Support":"An area where falling prices have previously stabilized.",
        "Time frame":"The length of time represented by one candle.",
        "Trend":"The general direction of prices over several periods.",
        "Volatility":"How much prices vary over time.",
        "Volume":"How many units changed hands over a period.",
        "Wick":"The thin line showing prices beyond the candle body."
    ]
    var body: some View {
        NavigationStack {
            let keys = terms.keys.sorted().filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) || terms[$0]!.localizedCaseInsensitiveContains(query) }
            List(keys, id: \.self) { key in
                VStack(alignment: .leading, spacing: 6) {
                    Text(key).bold().foregroundStyle(lime)
                    Text(terms[key]!)
                }.padding(.vertical, 6)
            }.overlay { if keys.isEmpty { ContentUnavailableView.search(text: query) } }
                .scrollContentBackground(.hidden).background(forest)
                .searchable(text: $query, prompt: "Search 20 terms")
                .navigationTitle("Glossary")
        }
    }
}
