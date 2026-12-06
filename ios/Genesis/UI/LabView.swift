import SwiftUI
import UniformTypeIdentifiers

struct LabView: View {
    @EnvironmentObject var sim: Simulation
    @Environment(\.dismiss) private var dismiss

    @State private var habitat: Habitat = .scattered
    @State private var density: Double = 90
    @State private var mutation: Double = 12
    @State private var selection: Selection = .tournament
    @State private var population = 1024
    @State private var seedText = ""
    @State private var confirmNew = false
    @State private var importing = false
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Habitat", selection: $habitat) {
                        ForEach(Habitat.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: habitat) { _ in applyLive() }

                    VStack(alignment: .leading) {
                        LabeledContent("Light density", value: "\(Int(density)) per 160 swimmers")
                        Slider(value: $density, in: 15...160, step: 1, onEditingChanged: { editing in if !editing { applyLive() } })
                    }
                    VStack(alignment: .leading) {
                        LabeledContent("Mutation", value: "\(Int(mutation))% per gene")
                        Slider(value: $mutation, in: 0...50, step: 1, onEditingChanged: { editing in if !editing { applyLive() } })
                    }
                    Picker("Selection", selection: $selection) {
                        ForEach(Selection.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .onChange(of: selection) { _ in applyLive() }
                    Text(selection.blurb).font(.footnote).foregroundStyle(Color.gQuiet)
                } header: {
                    Text("This world · changes apply now")
                } footer: {
                    Text("Changing the habitat or density rescatters the lights, like the web version. Changes are marked on the history chart.")
                }

                Section {
                    Picker("Swimmers", selection: $population) {
                        ForEach(WorldConfig.populations, id: \.self) { n in
                            Text(n == 160 ? "160 · Classic" : n >= Engines.gpuThreshold ? "\(n.formatted()) · GPU" : "\(n.formatted()) · CPU").tag(n)
                        }
                    }
                    HStack {
                        TextField("Seed", text: $seedText)
                            .keyboardType(.numberPad)
                            .font(.body.monospacedDigit())
                        Button {
                            seedText = String(UInt64.random(in: 1...999_999_999))
                        } label: { Image(systemName: "dice") }
                        .accessibilityLabel("Random seed")
                    }
                    Button(role: .destructive) { confirmNew = true } label: {
                        Label("Start a new world", systemImage: "sparkles")
                    }
                } header: {
                    Text("New world")
                } footer: {
                    Text("The tank grows with the population so density stays fair. The same seed and settings replay the same evolution. 160 matches the web version. Up to 16,384 runs on the CPU cores; 65,536 and up runs entirely on the GPU, up to a million swimmers.")
                }

                Section {
                    LabeledContent("Status", value: sim.saveStatus)
                    ShareLink(item: Simulation.saveURL) {
                        Label("Export world file", systemImage: "square.and.arrow.up")
                    }
                    Button { importing = true } label: {
                        Label("Open a world file…", systemImage: "square.and.arrow.down")
                    }
                } header: {
                    Text("Save")
                } footer: {
                    Text("Saves itself every 30 seconds and when you leave the app. Opens files from this app and worlds downloaded from the Genesis web page.")
                }

                Section("Inside the engine") {
                    LabeledContent("Running on", value: sim.engineName)
                    Text("GPU worlds run each tick as seven compute passes on the graphics chip (rebuild the light grid, think, settle catches, respawn lights), hundreds of ticks per batch, and the tank is drawn straight from the same GPU memory with no copying. CPU worlds: every tick, each swimmer looks only at the lights in the nine grid cells around it instead of every light in the tank, and the swimmers are split across all \(sim.cores) CPU cores to sense, think and swim at the same time. Catches are then settled one by one in swimmer order, so a seed always gives the same result. The tank is drawn on the GPU with Metal: every swimmer, light and trail in one pass at up to 120 frames per second.")
                        .font(.footnote).foregroundStyle(Color.gQuiet)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.gBg)
            .navigationTitle("Lab")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Replace this world?", isPresented: $confirmNew, titleVisibility: .visible) {
                Button("Start new world", role: .destructive) { startNew() }
            } message: {
                Text("Export it first if you want to keep it.")
            }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.json, .data]) { result in
                if case .success(let url) = result {
                    sim.importWorld(from: url)
                    dismiss()
                }
            }
        }
        .onAppear {
            guard !loaded else { return }
            let c = sim.config
            habitat = c.habitat
            density = Double(c.density)
            mutation = Double(c.mutation)
            selection = c.selection
            population = WorldConfig.populations.contains(c.population) ? c.population : 1024
            seedText = String(sim.lastSeed)
            sim.saveNow()
            DispatchQueue.main.async { loaded = true }
        }
    }

    private func applyLive() {
        guard loaded else { return }
        sim.applyLive(habitat: habitat, density: Int(density), mutation: Float(mutation), selection: selection)
    }

    private func startNew() {
        var c = WorldConfig()
        c.population = population
        c.habitat = habitat
        c.density = Int(density)
        c.mutation = Float(mutation)
        c.selection = selection
        c.seed = UInt64(seedText.filter(\.isASCII).filter(\.isNumber).prefix(15)) ?? SplitMix64.randomSeed()
        c.seed = min(SplitMix64.maxSeed, max(1, c.seed))
        sim.newWorld(c)
        dismiss()
    }
}
