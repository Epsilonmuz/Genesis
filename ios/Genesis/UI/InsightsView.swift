import SwiftUI
import Charts

struct InsightsView: View {
    @EnvironmentObject var sim: Simulation
    @Environment(\.dismiss) private var dismiss

    private var recent: [GenStats] { Array(sim.history.suffix(300)) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    performance
                    chartCard(title: "Lights per swimmer", caption: "Gold: average · faint: best swimmer · lavender: you changed the world") {
                        Chart {
                            ForEach(recent) { s in
                                LineMark(x: .value("Generation", s.g), y: .value("Best", s.bestCatch), series: .value("Series", "Best"))
                                    .foregroundStyle(Color.gGold.opacity(0.3))
                                    .lineStyle(StrokeStyle(lineWidth: 1))
                                LineMark(x: .value("Generation", s.g), y: .value("Average", s.meanCatch), series: .value("Series", "Average"))
                                    .foregroundStyle(Color.gGold)
                                    .lineStyle(StrokeStyle(lineWidth: 2.2))
                            }
                            ForEach(recent.filter(\.intervened)) { s in
                                RuleMark(x: .value("Generation", s.g))
                                    .foregroundStyle(Color.gLav.opacity(0.6))
                                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                            }
                        }
                    }
                    chartCard(title: "Surviving founding families", caption: "Competition and chance thin the families out") {
                        Chart(recent) { s in
                            AreaMark(x: .value("Generation", s.g), y: .value("Families", s.families))
                                .foregroundStyle(LinearGradient(colors: [Color.gMint.opacity(0.35), Color.gMint.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                            LineMark(x: .value("Generation", s.g), y: .value("Families", s.families))
                                .foregroundStyle(Color.gMint)
                        }
                    }
                    chartCard(title: "Evolving body", caption: "Average speed (coral, left) and vision radius (lavender, scaled ÷100)") {
                        Chart {
                            ForEach(recent) { s in
                                LineMark(x: .value("Generation", s.g), y: .value("Value", s.meanSpeed), series: .value("Series", "Speed"))
                                    .foregroundStyle(Color.gCoral)
                                LineMark(x: .value("Generation", s.g), y: .value("Value", s.meanVision / 100), series: .value("Series", "Vision"))
                                    .foregroundStyle(Color.gLav)
                            }
                        }
                    }
                    families
                    notes
                }
                .padding(16)
            }
            .background(Color.gBg)
            .navigationTitle("Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    private var performance: some View {
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "This iPhone, right now")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                Stat(title: "Ticks per second", value: sim.ticksPerSecond.compact, tint: .gMint)
                Stat(title: "Time per tick", value: String(format: "%.2f ms", sim.msPerTick), tint: .gInk)
                Stat(title: "Distance checks / s", value: sim.checksPerSecond.compact, tint: .gGold)
                Stat(title: "Brains run / s", value: (sim.ticksPerSecond * Double(sim.population)).compact, tint: .gLav)
                Stat(title: "Swimmers", value: sim.population.formatted(), tint: .gInk)
                Stat(title: "CPU cores", value: "\(sim.cores)", tint: .gInk)
                Stat(title: "Engine", value: sim.engineName, tint: .gMint)
                Stat(title: "Temperature", value: sim.thermal, tint: sim.thermal == "Normal" ? .gInk : .gCoral)
            }
            Text("Tap MAX to let evolution run as fast as this phone allows.")
                .font(.caption).foregroundStyle(Color.gFaint)
        }
        .padding(14)
        .background(Color.gCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func chartCard<C: View>(title: String, caption: String, @ViewBuilder chart: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: title)
            if recent.isEmpty {
                Text("The chart starts after the first generation ends.")
                    .font(.footnote).foregroundStyle(Color.gQuiet)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                chart()
                    .chartXAxisLabel("Generation")
                    .frame(height: 150)
            }
            Text(caption).font(.caption).foregroundStyle(Color.gFaint)
        }
        .padding(14)
        .background(Color.gCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var families: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Eyebrow(text: "Leading families")
                Spacer()
                Text("\(sim.familyCount.formatted()) still alive").font(.caption).foregroundStyle(Color.gQuiet)
            }
            ForEach(sim.families) { f in
                Button {
                    sim.focusFamily = sim.focusFamily == f.family ? nil : f.family
                } label: {
                    HStack(spacing: 10) {
                        Circle().fill(Color.family(f.family)).frame(width: 10, height: 10)
                        Text("F\(f.family)").font(.subheadline.weight(.semibold).monospacedDigit()).foregroundStyle(Color.gInk)
                            .frame(width: 64, alignment: .leading)
                        GeometryReader { geo in
                            let share = CGFloat(f.count) / CGFloat(max(1, sim.population))
                            Capsule().fill(Color.gCard2)
                                .overlay(alignment: .leading) {
                                    Capsule().fill(Color.family(f.family)).frame(width: max(4, geo.size.width * share))
                                }
                        }
                        .frame(height: 8)
                        Text(String(format: "%.0f%%", Double(f.count) * 100 / Double(max(1, sim.population))))
                            .font(.caption.monospacedDigit()).foregroundStyle(Color.gQuiet)
                            .frame(width: 40, alignment: .trailing)
                        Image(systemName: sim.focusFamily == f.family ? "sun.max.fill" : "sun.max")
                            .foregroundStyle(sim.focusFamily == f.family ? Color.gGold : Color.gFaint)
                    }
                    .frame(minHeight: 36)
                }
                .accessibilityLabel("Family \(f.family), \(f.count) swimmers. \(sim.focusFamily == f.family ? "Spotlighted" : "Tap to spotlight")")
            }
            Text("Tap a family to spotlight it in the tank.").font(.caption).foregroundStyle(Color.gFaint)
        }
        .padding(14)
        .background(Color.gCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var notes: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: "Notebook")
            ForEach(Array(sim.notes.enumerated()), id: \.offset) { _, n in
                Text(n).font(.footnote).foregroundStyle(Color.gQuiet)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.gCard, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
