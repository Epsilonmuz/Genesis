import SwiftUI

/// Two ways to play, one app:
/// - Aquarium: the full Genesis 4 world (talking brains, species, sound, voice, breakthroughs, missions).
/// - Swarm: the native Metal engine for giant classic swarms (65,536 to 1,048,576 swimmers).
struct RootView: View {
    @EnvironmentObject var sim: Simulation
    @AppStorage("genesisMode") private var mode = "aquarium"

    private var showSwarm: Bool { Simulation.smokePopulation != nil || mode == "swarm" }

    var body: some View {
        ZStack {
            if showSwarm {
                ContentView(openAquarium: { switchTo("aquarium") })
                    .transition(.opacity)
            } else {
                AquariumView(openSwarm: { switchTo("swarm") })
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: showSwarm)
        .onAppear { sim.running = showSwarm }
    }

    private func switchTo(_ m: String) {
        if m == "aquarium" { sim.saveNow() }
        mode = m
        sim.running = (m == "swarm")   // the swarm rests while the aquarium plays, so they don't share the CPU
    }
}
