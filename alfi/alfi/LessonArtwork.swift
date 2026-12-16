import SwiftUI

struct LessonArtwork: View {
    let page: Int
    let answer: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var revealed = false
    @State private var selected = 7
    private let prices = [10, 13, 11, 15, 17, 14, 16, 20, 23]
    private let coral = Color(red: 1, green: 0.42, blue: 0.49)

    var body: some View {
        ZStack {
            RadialGradient(colors: [lime.opacity(0.13), .clear], center: .topTrailing, startRadius: 0, endRadius: 300)
            if page == 0 { chart }
            else if page == 1 { question }
            else { reminders }
        }
        .background(Color.primary.opacity(0.045))
        .clipShape(.rect(cornerRadius: 28))
        .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(.primary.opacity(0.09)))
        .onAppear { revealed = true }
    }

    private var chart: some View {
        VStack(spacing: 12) {
            HStack {
                Text("OPEN  $\(prices[selected])")
                Spacer()
                Text("CLOSE  $\(prices[selected+1])")
                    .foregroundStyle(prices[selected+1] > prices[selected] ? lime : coral)
            }
            .font(.subheadline.monospaced().bold())
            .contentTransition(.numericText())
            GeometryReader { geo in
                let step = geo.size.width / 8
                ZStack {
                    Path { path in
                        for row in 0...4 {
                            let y = geo.size.height * CGFloat(row) / 4
                            path.move(to: CGPoint(x: 0, y: y))
                            path.addLine(to: CGPoint(x: geo.size.width, y: y))
                        }
                    }.stroke(.primary.opacity(0.12), style: StrokeStyle(dash: [3, 5]))
                    ForEach(0..<8, id: \.self) { i in
                        candle(i, height: geo.size.height)
                            .position(x: (CGFloat(i) + 0.5) * step, y: geo.size.height / 2)
                    }
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged {
                    selected = min(7, max(0, Int($0.location.x / step)))
                })
            }
            Text("←   Slide to explore   →").font(.caption).foregroundStyle(.secondary)
        }
        .padding(20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Practice chart")
        .accessibilityValue("Candle \(selected+1), opens at \(prices[selected]), closes at \(prices[selected+1])")
        .accessibilityAdjustableAction { direction in
            selected = min(7, max(0, selected + (direction == .increment ? 1 : -1)))
        }
        .sensoryFeedback(.selection, trigger: selected)
        .animation(reduced ? nil : .easeOut(duration: 0.15), value: selected)
    }

    private func candle(_ i: Int, height: CGFloat) -> some View {
        let open = prices[i], close = prices[i+1]
        let tint = close > open ? lime : coral
        let unit = height / 17
        let size = CGFloat(abs(close-open)) * unit
        return ZStack {
            Capsule().fill(.primary.opacity(selected == i ? 0.09 : 0)).frame(width: 26, height: height)
            ZStack {
                Rectangle().frame(width: 2, height: size + unit * 2)
                RoundedRectangle(cornerRadius: 3).frame(width: 15, height: size)
            }
            .foregroundStyle(tint)
            .shadow(color: selected == i ? tint.opacity(0.5) : .clear, radius: 9)
            .scaleEffect(y: revealed || reduced ? 1 : 0.01)
            .animation(reduced ? nil : .spring(duration: 0.55).delay(Double(i)*0.075), value: revealed)
            .offset(y: (16.5 - CGFloat(open+close)/2) * unit)
        }
    }

    private var question: some View {
        HStack(spacing: 28) {
            ZStack(alignment: .bottom) {
                Rectangle().frame(width: 2, height: 160)
                RoundedRectangle(cornerRadius: 5).frame(width: 46, height: 32)
            }
            .foregroundStyle(answer == nil ? .primary : coral)
            .scaleEffect(y: revealed || reduced ? 1 : 0.01, anchor: .bottom)
            .animation(reduced ? nil : .spring(duration: 0.65), value: revealed)
            VStack(alignment: .leading, spacing: 0) {
                Text("$14   HIGH").frame(height: 32)
                Spacer()
                Text("$10   OPEN").frame(height: 32)
                Text("$9    CLOSE").frame(height: 32)
            }.font(.callout.monospaced()).frame(height: 192)
        }.accessibilityHidden(true)
    }

    private var reminders: some View {
        ZStack {
            ForEach(0..<3, id: \.self) { i in
                Circle().stroke(lime.opacity(0.35 - Double(i)*0.09))
                    .frame(width: CGFloat(104+i*58))
                    .scaleEffect(revealed || reduced ? 1 : 0.4)
                    .animation(reduced ? nil : .easeOut(duration: 0.7).delay(0.13*Double(i)), value: revealed)
            }
            Image(systemName: "bell.badge.fill").font(.system(size: 54)).foregroundStyle(lime)
                .symbolEffect(.bounce, value: !reduced && revealed)
        }.accessibilityHidden(true)
    }
}
