import Foundation
import Observation

struct Record: Codable {
    var level = 0
    var focus = 0
    var minutes = 5
    var lessons = Set<Int>()
    var daily = Set<Int>()
    var seconds = [Int:Int]()
    var attempts = 0
    var correct = 0
    var firstLesson = false
    var best = 0

    static func day(_ date: Date = .now) -> Int {
        Calendar.current.ordinality(of: .day, in: .era, for: date)!
    }
    func streak(_ today: Int) -> Int {
        var cursor = lessons.contains(today) ? today : today - 1
        let end = cursor
        while lessons.contains(cursor) { cursor -= 1 }
        return end - cursor
    }
    mutating func complete(day: Int, right: Bool, challenge: Bool = false) {
        if challenge {
            guard right, daily.insert(day).inserted else { return }
        }
        attempts += 1
        if right { correct += 1 }
        lessons.insert(day)
        best = max(best, streak(day))
    }
}

@Observable final class Study {
    var record: Record {
        didSet {
            if let data = try? JSONEncoder().encode(record) {
                UserDefaults.standard.set(data, forKey: "study.v1")
            }
        }
    }
    var today = Record.day()
    init() {
        let data = UserDefaults.standard.data(forKey: "study.v1") ?? Data()
        record = (try? JSONDecoder().decode(Record.self, from: data)) ?? Record()
    }
    static let levels = ["Just starting", "Some experience", "Experienced"]
    static let goals = ["Read charts", "Understand price moves", "Practice patterns"]
    static let topics = ["Candle direction", "Price range", "Candle patterns"]
    var order: [Int] {
        let priority = record.level == 0 ? [0,record.focus] : [record.focus]
        return (priority + [0,1,2]).reduce(into: [Int]()) { result, topic in
            if !result.contains(topic) { result.append(topic) }
        }
    }
    var recommendation: String {
        return "Start with \(Self.topics[order[0]].lowercased()), then try \(Self.topics[order[1]].lowercased())."
    }
}

struct Exercise {
    let open, close, high, low: Int
    let question, hint: String
    let options: [String]
    let answer: String

    init(seed: Int, topic: Int, level: Int) {
        let base = 20 + seed % 21
        let size = 1 + (seed / 3) % (level + 2)
        let rising = seed % 2 == 0
        let shape = (seed / 2) % 3
        open = base
        close = topic == 2 && shape == 0 ? base : base + (rising ? size : -size)
        let wick = size * 3
        high = max(open, close) + (topic == 2 && shape == 1 ? 0 : wick)
        low = min(open, close) - (topic == 2 && shape == 2 ? 0 : wick)
        switch topic {
        case 0:
            question = "Which way did the price move?"
            options = ["Up", "Down"]
            answer = rising ? "Up" : "Down"
            hint = "Compare the close ($\(close)) with the open ($\(open)). Ignore the wicks."
        case 1:
            question = "What was the full price range?"
            let delta = high - low
            let values = [delta, size, delta + 1]
            options = (0...2).map { "$\(values[($0 + seed / 3) % 3])" }
            answer = "$\(delta)"
            hint = "Subtract the low from the high. $\(high) − $\(low) = $\(delta)."
        default:
            question = "Which shape matches this candle?"
            options = ["Doji", "Long lower wick", "Long upper wick"]
            answer = options[shape]
            hint = ["A doji opens and closes at the same or nearly the same price.",
                    "The low is far below the body. The price recovered before the close.",
                    "The high is far above the body. The price fell back before the close."][shape]
        }
    }
}
