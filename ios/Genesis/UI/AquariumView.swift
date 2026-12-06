import SwiftUI
import WebKit
import AVFoundation
import UIKit

/// The full Genesis 4 aquarium: the repo's own index.html (bundled with the app),
/// running in WebKit's JIT on the phone. Talking brains, species, sound, voice,
/// breakthroughs and missions are identical to the web page because they are the web page.
/// The page talks to the app through `window.webkit.messageHandlers.genesis`:
///   say / hush  -> iPhone speech voices (AVSpeechSynthesizer)
///   buzz        -> haptics for breakthroughs and missions
///   save        -> writes the world to Files (On My iPhone > Genesis) and opens the share sheet
///   swarm       -> switches to the native Metal swarm
struct AquariumView: View {
    var openSwarm: () -> Void
    @Environment(\.scenePhase) private var phase
    @StateObject private var host = AquariumHost()

    var body: some View {
        AquariumWeb(host: host)
            .ignoresSafeArea(edges: .bottom)
            .background(Color.gBg.ignoresSafeArea())
            .onAppear { host.openSwarm = openSwarm }
            .onChange(of: phase) { p in
                if p != .active { host.checkpoint() }
            }
            .sheet(item: $host.share) { item in
                ShareSheet(url: item.url)
            }
    }
}

struct SharedFile: Identifiable {
    let id = UUID()
    let url: URL
}

final class AquariumHost: NSObject, ObservableObject, WKScriptMessageHandler, WKNavigationDelegate, AVSpeechSynthesizerDelegate {
    @Published var share: SharedFile?
    var openSwarm: () -> Void = {}
    weak var web: WKWebView?
    private let voice = AVSpeechSynthesizer()

    override init() {
        super.init()
        voice.delegate = self
        // Play the pad, plinks and voice even when the ring/silent switch is on,
        // and mix with music from other apps.
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func makeWebView() -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.websiteDataStore = .default()          // keeps localStorage, so worlds and found breakthroughs persist
        cfg.userContentController.add(WeakHandler(self), name: "genesis")
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.navigationDelegate = self
        w.isOpaque = false
        w.backgroundColor = UIColor(red: 0.02, green: 0.05, blue: 0.09, alpha: 1)
        w.scrollView.backgroundColor = w.backgroundColor
        w.scrollView.contentInsetAdjustmentBehavior = .automatic
        w.allowsBackForwardNavigationGestures = false
        #if DEBUG
        if #available(iOS 16.4, *) { w.isInspectable = true }
        #endif
        if let page = Bundle.main.url(forResource: "index", withExtension: "html") {
            w.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        } else {
            w.loadHTMLString("<body style='background:#05101a;color:#eee;font:17px -apple-system;padding:40px'>Genesis page missing from the app bundle.</body>", baseURL: nil)
        }
        web = w
        return w
    }

    // Proof that the aquarium starts and keeps ticking (read by the CI simulator run from trace.txt).
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        trace("aquarium page loaded")
        for delay in [3.0, 8.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.web?.evaluateJavaScript("(window.__genesisError?'ERROR ':'')+'generation '+s.g+', tick '+s.t+', swimmers '+s.p.length") { r, e in
                    trace("aquarium after \(Int(delay)) s: \(r as? String ?? "no answer \(e?.localizedDescription ?? "")")")
                }
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        trace("aquarium page failed: \(error.localizedDescription)")
    }

    func checkpoint() {
        web?.evaluateJavaScript("try{checkpoint()}catch(e){}", completionHandler: nil)
    }

    // MARK: messages from the page

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let m = message.body as? [String: Any], let kind = m["t"] as? String else { return }
        switch kind {
        case "say": say(m)
        case "hush": voice.stopSpeaking(at: .immediate)
        case "buzz": buzz(m["k"] as? String ?? "")
        case "save": save(name: m["name"] as? String ?? "Genesis.json", data: m["data"] as? String ?? "")
        case "image": saveImage(name: m["name"] as? String ?? "Genesis.png", dataURL: m["data"] as? String ?? "")
        case "swarm": openSwarm()
        default: break
        }
    }

    private func say(_ m: [String: Any]) {
        guard let text = m["text"] as? String, !text.isEmpty else { return }
        let urgent = m["urgent"] as? Bool ?? false
        if urgent { voice.stopSpeaking(at: .immediate) } else if voice.isSpeaking { return }
        let es = (m["lang"] as? String) == "es"
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: es ? "es-ES" : "en-US")
        let pitch = (m["pitch"] as? Double) ?? 1
        let rate = (m["rate"] as? Double) ?? 1
        u.pitchMultiplier = Float(min(2, max(0.5, pitch)))
        u.rate = Float(min(Double(AVSpeechUtteranceMaximumSpeechRate),
                           Double(AVSpeechUtteranceDefaultSpeechRate) * rate))
        u.volume = Float(min(1, max(0, (m["vol"] as? Double) ?? 1)))
        voice.speak(u)
    }

    private func buzz(_ kind: String) {
        switch kind {
        case "leg":
            let g = UINotificationFeedbackGenerator()
            g.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
            }
        case "bt":
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        default:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func save(name: String, data: String) {
        let safe = name.replacingOccurrences(of: "/", with: "-")
        guard let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = docs.appendingPathComponent(safe)
        do {
            try data.write(to: url, atomically: true, encoding: .utf8)
            web?.evaluateJavaScript("try{toast(t('downloaded'))}catch(e){}", completionHandler: nil)
            share = SharedFile(url: url)
        } catch {
            web?.evaluateJavaScript("try{toast(t('storeFail'))}catch(e){}", completionHandler: nil)
        }
    }
}

extension AquariumHost {
    /// Share cards: the page sends a PNG as a data URL; save it next to the worlds and open the share sheet
    /// (Save Image, Messages, Instagram and so on).
    func saveImage(name: String, dataURL: String) {
        guard let comma = dataURL.firstIndex(of: ","),
              let data = Data(base64Encoded: String(dataURL[dataURL.index(after: comma)...])),
              let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return }
        let url = docs.appendingPathComponent(name.replacingOccurrences(of: "/", with: "-"))
        do {
            try data.write(to: url, options: .atomic)
            share = SharedFile(url: url)
        } catch {
            web?.evaluateJavaScript("try{toast(t('storeFail'))}catch(e){}", completionHandler: nil)
        }
    }
}

/// WKUserContentController keeps a strong reference to its handlers; this breaks the cycle.
private final class WeakHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(_ t: WKScriptMessageHandler) { target = t }
    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(ucc, didReceive: message)
    }
}

struct AquariumWeb: UIViewRepresentable {
    let host: AquariumHost
    func makeUIView(context: Context) -> WKWebView { host.makeWebView() }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}
