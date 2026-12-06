import SwiftUI

struct ContentView: View {
    @EnvironmentObject var sim: Simulation
    var openAquarium: () -> Void = {}
    @State private var camera = Camera()
    @State private var following = false
    @State private var showLab = false
    @State private var showInsights = false

    var body: some View {
        ZStack {
            Color.gBg.ignoresSafeArea()
            TankView(sim: sim, camera: camera, onFollowBroken: { following = false })
                .ignoresSafeArea()

            VStack(spacing: 10) {
                TopBar()
                if let banner = sim.banner {
                    Notice(text: banner, tint: .gGold) { sim.dismissBanner() }
                }
                Spacer(minLength: 0)
                if let legacy = sim.legacy {
                    Notice(text: legacy, tint: .gLav) { sim.dismissLegacy() }
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                if let card = sim.card {
                    InspectorCard(card: card, following: $following, camera: camera)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                ControlBar(showLab: $showLab, showInsights: $showInsights, following: $following, camera: camera, openAquarium: openAquarium)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 4)
            .animation(.spring(response: 0.35, dampingFraction: 0.85), value: sim.card?.uid)
            .animation(.easeOut(duration: 0.25), value: sim.legacy)
        }
        .onChange(of: following) { camera.follow = $0 }
        .onChange(of: sim.card == nil) { gone in
            if gone { following = false }
        }
        .sheet(isPresented: $showLab) {
            LabView().environmentObject(sim)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showInsights) {
            InsightsView().environmentObject(sim)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}

struct Notice: View {
    var text: String
    var tint: Color
    var close: () -> Void
    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle().fill(tint).frame(width: 7, height: 7).padding(.top, 5)
            Text(text).font(.footnote).foregroundStyle(Color.gInk)
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark").font(.caption.weight(.bold)).foregroundStyle(Color.gQuiet)
                    .frame(width: 28, height: 28)
            }
            .accessibilityLabel("Dismiss")
        }
        .padding(.leading, 12).padding(.vertical, 6).padding(.trailing, 4)
        .glass(14)
    }
}

// MARK: - Top bar

struct TopBar: View {
    @EnvironmentObject var sim: Simulation

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                EpsilonMark()
                Text("GENESIS")
                    .font(.system(size: 20, weight: .heavy, design: .rounded))
                    .tracking(2)
                    .foregroundStyle(Color.gInk)
            }
            Spacer(minLength: 4)
            CycleChip(generation: sim.generation,
                      progress: Double(sim.tickInGeneration) / Double(World.ticksPerGeneration),
                      running: sim.running)
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(sim.population.formatted()) swimmers")
                    .font(.caption.weight(.semibold)).foregroundStyle(Color.gInk)
                Text("\(sim.ticksPerSecond.compact) ticks/s · \(sim.engineName.hasPrefix("GPU") ? "GPU" : "\(sim.cores) cores")")
                    .font(.caption2.monospacedDigit()).foregroundStyle(Color.gQuiet)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .glass()
    }
}

struct CycleChip: View {
    var generation: Int
    var progress: Double
    var running: Bool

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().stroke(Color.gLine, lineWidth: 4)
                Circle().trim(from: 0, to: max(0.001, progress))
                    .stroke(Color.gMint, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 0) {
                Text(running ? "EVOLVING" : "PAUSED")
                    .font(.system(size: 9, weight: .bold, design: .rounded)).tracking(1.2)
                    .foregroundStyle(running ? Color.gMint : Color.gGold)
                Text("Gen \(generation.formatted())")
                    .font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(Color.gInk)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Generation \(generation), \(Int(progress * 100)) percent through the cycle, \(running ? "evolving" : "paused")")
    }
}

// MARK: - Control bar

struct ControlBar: View {
    @EnvironmentObject var sim: Simulation
    @Binding var showLab: Bool
    @Binding var showInsights: Bool
    @Binding var following: Bool
    let camera: Camera
    var openAquarium: () -> Void = {}

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                ForEach(SimSpeed.allCases) { s in
                    Button { sim.speed = s; if !sim.running { sim.running = true } } label: {
                        Text(s.label)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .frame(maxWidth: .infinity, minHeight: 34)
                            .foregroundStyle(sim.speed == s ? Color.gBg : Color.gQuiet)
                            .background(sim.speed == s ? (s == .max ? Color.gCoral : Color.gMint) : Color.gCard2.opacity(0.6),
                                        in: Capsule())
                    }
                    .accessibilityLabel(s == .max ? "Maximum speed" : "Speed \(s.rawValue) times")
                }
                Button(action: openAquarium) {
                    Image(systemName: "fish.fill")
                        .font(.system(size: 14, weight: .bold))
                        .frame(width: 44, height: 34)
                        .foregroundStyle(Color.gBg)
                        .background(Color.gLav, in: Capsule())
                }
                .accessibilityLabel("Back to the talking aquarium")
            }
            HStack(spacing: 10) {
                Button { sim.running.toggle() } label: {
                    Label(sim.running ? "Pause" : "Resume", systemImage: sim.running ? "pause.fill" : "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .foregroundStyle(Color.gBg)
                        .background(sim.running ? Color.gMint : Color.gGold, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                IconButton(system: "forward.end.fill", label: "Next generation") { sim.stepGeneration() }
                IconButton(system: "viewfinder", label: "Show the whole tank") { following = false; camera.reset() }
                IconButton(system: "slider.horizontal.3", label: "Lab") { showLab = true }
                IconButton(system: "chart.xyaxis.line", label: "Insights") { showInsights = true }
            }
        }
        .padding(10)
        .glass(22)
    }
}

struct IconButton: View {
    var system: String
    var label: String
    var tint: Color = .gInk
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: system)
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 48, height: 48)
                .foregroundStyle(tint)
                .background(Color.gCard2.opacity(0.75), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .accessibilityLabel(label)
    }
}
