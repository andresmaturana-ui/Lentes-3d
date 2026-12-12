import SwiftUI
import ARKit
import SceneKit

/// Pantalla del escáner: cámara frontal con la malla de la cara encima, instrucciones y progreso.
struct FaceScanView: View {
    let onDone: (ScanPayload?) -> Void
    @StateObject private var scanner = FaceScanner()

    var body: some View {
        ZStack {
            ARFaceView(scanner: scanner).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(scanner.message)
                    .font(.title3.weight(.semibold)).multilineTextAlignment(.center)
                    .padding(14).frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                ProgressView(value: scanner.progress).tint(.green)
                Spacer()
                Text("Pelo detrás de las orejas, sin lentes y con buena luz.")
                    .font(.footnote).padding(10)
                    .background(.ultraThinMaterial, in: Capsule())
                Button("Cancelar") { onDone(nil) }
                    .buttonStyle(.bordered).controlSize(.large)
            }
            .padding()
        }
        .onAppear { scanner.onFinish = { onDone($0) } }
    }
}

struct ARFaceView: UIViewRepresentable {
    let scanner: FaceScanner

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARSCNView {
        let view = ARSCNView(frame: .zero)
        view.delegate = context.coordinator
        view.automaticallyUpdatesLighting = true
        view.session.delegate = scanner
        let cfg = ARFaceTrackingConfiguration()
        cfg.isLightEstimationEnabled = true
        view.session.run(cfg, options: [.resetTracking, .removeExistingAnchors])
        return view
    }

    static func dismantleUIView(_ uiView: ARSCNView, coordinator: Coordinator) { uiView.session.pause() }
    func updateUIView(_ uiView: ARSCNView, context: Context) {}

    final class Coordinator: NSObject, ARSCNViewDelegate {
        func renderer(_ renderer: SCNSceneRenderer, nodeFor anchor: ARAnchor) -> SCNNode? {
            guard anchor is ARFaceAnchor, let device = renderer.device, let g = ARSCNFaceGeometry(device: device) else { return nil }
            g.firstMaterial?.fillMode = .lines
            g.firstMaterial?.diffuse.contents = UIColor(red: 0.72, green: 0.96, blue: 0.82, alpha: 0.9)
            return SCNNode(geometry: g)
        }
        func renderer(_ renderer: SCNSceneRenderer, didUpdate node: SCNNode, for anchor: ARAnchor) {
            guard let face = anchor as? ARFaceAnchor, let g = node.geometry as? ARSCNFaceGeometry else { return }
            g.update(from: face.geometry)
        }
    }
}
