import SwiftUI
import WebKit
import ARKit

/// Pantalla principal: la app web de lentes (GitHub Pages) dentro de un WKWebView.
/// La página muestra el botón "Escanear con Face ID" cuando corre aquí dentro.
struct ContentView: View {
    @StateObject private var bridge = WebBridge()

    var body: some View {
        WebView(bridge: bridge)
            .ignoresSafeArea(edges: .bottom)
            .fullScreenCover(isPresented: $bridge.showScanner) {
                FaceScanView { payload in
                    bridge.showScanner = false
                    if let payload { bridge.send(payload) }
                }
            }
    }
}

final class WebBridge: NSObject, ObservableObject, WKScriptMessageHandler {
    static let pageURL = URL(string: "https://andresmaturana-ui.github.io/Lentes-3d/")!
    @Published var showScanner = false
    weak var webView: WKWebView?

    func userContentController(_ c: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.name == "lentes", (message.body as? String) == "scan" else { return }
        guard ARFaceTrackingConfiguration.isSupported else {
            webView?.evaluateJavaScript("document.getElementById('scanmsg').textContent = 'Este iPhone no tiene cámara TrueDepth (Face ID).'")
            return
        }
        DispatchQueue.main.async { self.showScanner = true }
    }

    func send(_ payload: ScanPayload) {
        guard let data = try? JSONEncoder().encode(payload), let json = String(data: data, encoding: .utf8) else { return }
        webView?.evaluateJavaScript("window.loadFaceScan(\(json))")
    }
}

struct WebView: UIViewRepresentable {
    let bridge: WebBridge

    func makeUIView(context: Context) -> WKWebView {
        let ucc = WKUserContentController()
        ucc.add(bridge, name: "lentes")
        ucc.addUserScript(WKUserScript(source: "window.LENTES_NATIVE = true;", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let cfg = WKWebViewConfiguration()
        cfg.userContentController = ucc
        cfg.allowsInlineMediaPlayback = true
        let wv = WKWebView(frame: .zero, configuration: cfg)
        wv.isInspectable = true // Safari > Desarrollo, para depurar
        bridge.webView = wv
        wv.load(URLRequest(url: WebBridge.pageURL, cachePolicy: .reloadIgnoringLocalCacheData))
        return wv
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
