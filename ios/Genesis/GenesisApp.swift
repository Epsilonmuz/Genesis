import SwiftUI

@main
struct GenesisApp: App {
    @StateObject private var sim = Simulation()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(sim)
                .preferredColorScheme(.dark)
                .tint(.gMint)
        }
        .onChange(of: phase) { newPhase in
            if newPhase != .active { sim.saveNow() }
        }
    }
}
