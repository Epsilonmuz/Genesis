import SwiftUI

struct InspectorCard: View {
    @EnvironmentObject var sim: Simulation
    var card: FishCard
    @Binding var following: Bool
    let camera: Camera

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Circle().fill(Color.family(card.family)).frame(width: 14, height: 14)
                    .shadow(color: Color.family(card.family).opacity(0.8), radius: 6)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Swimmer #\(card.uid)")
                        .font(.headline).foregroundStyle(Color.gInk)
                    Text("Family F\(card.family) · " + (card.parent == 0 ? "founder" : "parent #\(card.parent)") + " · G\(card.generation)")
                        .font(.caption).foregroundStyle(Color.gQuiet)
                }
                Spacer()
                Button { sim.deselect() } label: {
                    Image(systemName: "xmark").font(.caption.weight(.bold))
                        .frame(width: 32, height: 32).foregroundStyle(Color.gQuiet)
                        .background(Color.gCard2.opacity(0.7), in: Circle())
                }
                .accessibilityLabel("Close inspector")
            }

            HStack(spacing: 8) {
                Stat(title: "Lights", value: "\(card.catches)", tint: .gGold)
                Stat(title: "Score", value: String(format: "%.1f", card.score), tint: .gInk)
                Stat(title: "Speed", value: String(format: "%.2f", card.speed), tint: .gInk)
                Stat(title: "Vision", value: "\(Int(card.vision))", tint: .gInk)
            }

            BrainView(genome: card.genome, inputs: card.inputs)
                .frame(height: 118)

            HStack(spacing: 8) {
                Toggle(isOn: $following) {
                    Label("Follow", systemImage: "scope")
                }
                .toggleStyle(.button)
                .tint(.gMint)

                Toggle(isOn: $sim.followLineage) {
                    Label("Lineage", systemImage: "arrow.triangle.branch")
                }
                .toggleStyle(.button)
                .tint(.gLav)

                Button {
                    sim.focusFamily = sim.focusFamily == card.family ? nil : card.family
                } label: {
                    Label("Family", systemImage: sim.focusFamily == card.family ? "sun.max.fill" : "sun.max")
                }
                .buttonStyle(.bordered)
                .tint(.gGold)
            }
            .font(.footnote.weight(.semibold))
            .labelStyle(.titleAndIcon)
        }
        .padding(14)
        .glass()
    }
}

struct Stat: View {
    var title: String
    var value: String
    var tint: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Eyebrow(text: title)
            Text(value).font(.subheadline.weight(.bold).monospacedDigit()).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9).padding(.vertical, 6)
        .background(Color.gCard.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// The swimmer's controller, drawn live: 4 inputs → 4 tanh units → steering.
/// Edges: mint = positive weight, coral = negative, thickness = strength. Nodes glow with activity.
struct BrainView: View {
    var genome: [Float]
    var inputs: [Float]

    var body: some View {
        let act: Brain.Activity = genome.count == Brain.genes && inputs.count == 4
            ? genome.withUnsafeBufferPointer { Brain.evaluate($0.baseAddress!, side: inputs[0], ahead: inputs[1], near: inputs[2], turn: inputs[3]) }
            : Brain.Activity(inputs: [0, 0, 0, 0], hidden: [0, 0, 0, 0], output: 0)

        Canvas { ctx, size in
            let left: CGFloat = 46, right = size.width - 46
            let midX = (left + right) / 2
            func y(_ i: Int, _ count: Int) -> CGFloat {
                let top: CGFloat = 12, bottom = size.height - 12
                return count == 1 ? size.height / 2 : top + (bottom - top) * CGFloat(i) / CGFloat(count - 1)
            }
            let inPts = (0..<4).map { CGPoint(x: left, y: y($0, 4)) }
            let hidPts = (0..<4).map { CGPoint(x: midX, y: y($0, 4)) }
            let outPt = CGPoint(x: right, y: size.height / 2)

            func edge(_ a: CGPoint, _ b: CGPoint, _ w: Float) {
                var p = Path(); p.move(to: a); p.addLine(to: b)
                let color: Color = w >= 0 ? .gMint : .gCoral
                ctx.stroke(p, with: .color(color.opacity(0.25 + 0.5 * Double(min(1, abs(w) / 4)))),
                           lineWidth: 0.5 + 2.8 * CGFloat(min(1, abs(w) / 4)))
            }
            if genome.count == Brain.genes {
                for h in 0..<4 {
                    let base = 2 + h * 6
                    for i in 0..<4 { edge(inPts[i], hidPts[h], genome[base + i]) }
                    edge(hidPts[h], outPt, genome[base + 5])
                }
            }
            func node(_ p: CGPoint, _ v: Float, _ tint: Color) {
                let glow = CGFloat(min(1, abs(v)))
                let r: CGFloat = 7
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 2, y: p.y - r * 2, width: r * 4, height: r * 4)),
                         with: .color(tint.opacity(0.18 * glow)))
                ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                         with: .color(Color.gCard2))
                ctx.stroke(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                           with: .color(tint.opacity(0.4 + 0.6 * glow)), lineWidth: 1.5)
            }
            let names = ["side", "ahead", "near", "turn"]
            for i in 0..<4 {
                node(inPts[i], act.inputs[i], .gQuiet)
                ctx.draw(Text(names[i]).font(.system(size: 9, weight: .medium)).foregroundColor(.gFaint),
                         at: CGPoint(x: inPts[i].x - 12, y: inPts[i].y), anchor: .trailing)
            }
            for h in 0..<4 { node(hidPts[h], act.hidden[h], act.hidden[h] >= 0 ? .gMint : .gCoral) }
            node(outPt, act.output, .gGold)
            ctx.draw(Text(act.output >= 0 ? "steer →" : "← steer").font(.system(size: 9, weight: .medium)).foregroundColor(.gGold),
                     at: CGPoint(x: outPt.x, y: outPt.y + 18), anchor: .center)
        }
        .background(Color.gCard.opacity(0.55), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityLabel("Brain view. Steering output \(String(format: "%.2f", act.output)).")
    }
}
