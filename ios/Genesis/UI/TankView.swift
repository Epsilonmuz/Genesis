import SwiftUI
import MetalKit

/// The Metal tank, with pinch-zoom, drag-pan and tap (select a swimmer / drop lights).
struct TankView: UIViewRepresentable {
    let sim: Simulation
    let camera: Camera
    var onFollowBroken: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(sim: sim, camera: camera, onFollowBroken: onFollowBroken)
    }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: MTLCreateSystemDefaultDevice())
        view.colorPixelFormat = .bgra8Unorm
        view.framebufferOnly = true
        view.preferredFramesPerSecond = 120
        view.isMultipleTouchEnabled = true
        view.backgroundColor = UIColor(red: 0.02, green: 0.05, blue: 0.08, alpha: 1)
        context.coordinator.renderer = Renderer(view: view, sim: sim, camera: camera)
        trace(context.coordinator.renderer == nil ? "renderer unavailable" : "renderer ready on \(view.device?.name ?? "no GPU")")
        view.delegate = context.coordinator.renderer

        let c = context.coordinator
        let pan = UIPanGestureRecognizer(target: c, action: #selector(Coordinator.pan(_:)))
        pan.maximumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target: c, action: #selector(Coordinator.pinch(_:)))
        let tap = UITapGestureRecognizer(target: c, action: #selector(Coordinator.tap(_:)))
        for g in [pan, pinch, tap] as [UIGestureRecognizer] {
            g.delegate = c
            view.addGestureRecognizer(g)
        }
        return view
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.onFollowBroken = onFollowBroken
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var renderer: Renderer?
        let sim: Simulation
        let camera: Camera
        var onFollowBroken: () -> Void
        private let haptic = UIImpactFeedbackGenerator(style: .light)

        init(sim: Simulation, camera: Camera, onFollowBroken: @escaping () -> Void) {
            self.sim = sim
            self.camera = camera
            self.onFollowBroken = onFollowBroken
        }

        @objc func pan(_ g: UIPanGestureRecognizer) {
            let t = g.translation(in: g.view)
            guard t != .zero else { return }
            let wasFollowing = camera.follow
            camera.pan(byPoints: CGSize(width: t.x, height: t.y))
            g.setTranslation(.zero, in: g.view)
            if wasFollowing { onFollowBroken() }
        }

        @objc func pinch(_ g: UIPinchGestureRecognizer) {
            camera.scaleZoom(Float(g.scale), around: g.location(in: g.view))
            g.scale = 1
        }

        @objc func tap(_ g: UITapGestureRecognizer) {
            let p = camera.toWorld(g.location(in: g.view))
            sim.tap(at: p, radius: 26 / camera.pointsPerUnit)
            haptic.impactOccurred()
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
