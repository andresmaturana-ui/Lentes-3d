import ARKit
import simd

/// Escáner con la cámara TrueDepth (la de Face ID) usando ARKit.
/// 1) De frente: guarda la malla de la cara (escala real) y el centro de cada ojo.
/// 2) Girando la cabeza a cada lado: acumula puntos de la cámara de profundidad para captar sienes y orejas,
///    expresados en el sistema de la cara, así se juntan aunque la cabeza se mueva.
final class FaceScanner: NSObject, ObservableObject, ARSessionDelegate {
    enum Phase { case front, sideOne, sideTwo, done }

    @Published var phase: Phase = .front
    @Published var message = "Mira de frente a la cámara, con la cara relajada"
    @Published var progress: Double = 0
    var onFinish: ((ScanPayload) -> Void)?

    private var state: Phase = .front   // estado interno (hilo de ARKit); `phase` es solo para la pantalla
    private var steady = 0
    private var vertices: [Float] = []
    private var indices: [Int] = []
    private var rightEye: [Float] = []
    private var leftEye: [Float] = []
    private var voxels = Set<Int64>()
    private var cloud: [Float] = []
    private var sideFrames = 0
    private var firstSide: Float = 0
    private var mirrorX: Bool? = nil   // se decide solo, comparando con la malla
    private let framesPerSide = 14
    private let maxPoints = 90_000

    // MARK: ARSessionDelegate
    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard state != .done,
              let face = frame.anchors.compactMap({ $0 as? ARFaceAnchor }).first, face.isTracked else { return }
        let rel = simd_inverse(frame.camera.transform) * face.transform
        let z = rel.columns.2
        let yaw = atan2(z.x, z.z), pitch = asin(max(-1, min(1, z.y)))

        switch state {
        case .front:
            if abs(yaw) < 0.10 && abs(pitch) < 0.15 { steady += 1 } else { steady = 0 }
            ui(progress: Double(min(steady, 12)) / 12 * 0.3)
            if steady >= 12 {
                captureMesh(face)
                if let d = frame.capturedDepthData { addDepth(d, frame: frame, face: face) }
                set(.sideOne, "Ahora gira la cabeza despacio hacia un lado, hasta ver la oreja", 0.33)
            }
        case .sideOne, .sideTwo:
            guard abs(yaw) > 0.45, let d = frame.capturedDepthData else { return }
            if state == .sideOne { if firstSide == 0 { firstSide = yaw > 0 ? 1 : -1 } else if (yaw > 0 ? 1 : -1) != firstSide { return } }
            if state == .sideTwo && (yaw > 0 ? 1 : -1) == firstSide { return }
            addDepth(d, frame: frame, face: face)
            sideFrames += 1
            let base = state == .sideOne ? 0.33 : 0.66
            ui(progress: base + 0.33 * Double(sideFrames) / Double(framesPerSide))
            if sideFrames >= framesPerSide {
                sideFrames = 0
                if state == .sideOne { set(.sideTwo, "Muy bien. Ahora gira despacio hacia el otro lado", 0.66) }
                else { finish() }
            }
        case .done: break
        }
    }

    // MARK: captura
    private func captureMesh(_ face: ARFaceAnchor) {
        let g = face.geometry
        vertices = g.vertices.flatMap { [$0.x, $0.y, $0.z] }
        indices = g.triangleIndices.map { Int($0) }
        let r = face.rightEyeTransform.columns.3, l = face.leftEyeTransform.columns.3
        rightEye = [r.x, r.y, r.z]; leftEye = [l.x, l.y, l.z]
    }

    private func addDepth(_ raw: AVDepthData, frame: ARFrame, face: ARFaceAnchor) {
        guard cloud.count / 3 < maxPoints, let calib = raw.cameraCalibrationData else { return }
        let depth = raw.depthDataType == kCVPixelFormatType_DepthFloat32 ? raw : raw.converting(toDepthDataType: kCVPixelFormatType_DepthFloat32)
        let map = depth.depthDataMap
        CVPixelBufferLockBaseAddress(map, .readOnly); defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return }
        let w = CVPixelBufferGetWidth(map), h = CVPixelBufferGetHeight(map)
        let row = CVPixelBufferGetBytesPerRow(map) / MemoryLayout<Float32>.size
        let ptr = base.assumingMemoryBound(to: Float32.self)
        let K = calib.intrinsicMatrix, ref = calib.intrinsicMatrixReferenceDimensions
        let sx = Float(w) / Float(ref.width), sy = Float(h) / Float(ref.height)
        let fx = K.columns.0.x * sx, fy = K.columns.1.y * sy, cx = K.columns.2.x * sx, cy = K.columns.2.y * sy
        let toFace = simd_inverse(face.transform) * frame.camera.transform

        func unproject(_ u: Int, _ v: Int, _ d: Float, mirror: Bool) -> SIMD3<Float> {
            var x = (Float(u) - cx) * d / fx
            if mirror { x = -x }
            let y = (Float(v) - cy) * d / fy
            let p = toFace * SIMD4<Float>(x, -y, -d, 1)   // de la cámara (y abajo, z adelante) al sistema de ARKit
            return SIMD3(p.x, p.y, p.z)
        }
        func keep(_ p: SIMD3<Float>) -> Bool { abs(p.x) < 0.13 && p.y > -0.14 && p.y < 0.11 && p.z > -0.20 && p.z < 0.07 }

        if mirrorX == nil { mirrorX = chooseMirror(ptr: ptr, w: w, h: h, row: row, unproject: unproject) }
        let mirror = mirrorX ?? false
        for v in stride(from: 0, to: h, by: 2) {
            for u in stride(from: 0, to: w, by: 2) {
                let d = ptr[v * row + u]
                guard d.isFinite, d > 0.12, d < 0.7 else { continue }
                let p = unproject(u, v, d, mirror: mirror)
                guard keep(p) else { continue }
                let key = (Int64((p.x * 500).rounded()) & 0x1FFFFF) << 42 | (Int64((p.y * 500).rounded()) & 0x1FFFFF) << 21 | (Int64((p.z * 500).rounded()) & 0x1FFFFF)
                if voxels.insert(key).inserted { cloud += [p.x, p.y, p.z] }   // 1 punto cada 2 mm
            }
        }
    }

    /// La cámara frontal puede venir espejada según el modelo: probamos ambas y nos quedamos con la que calza con la malla.
    private func chooseMirror(ptr: UnsafeMutablePointer<Float32>, w: Int, h: Int, row: Int,
                              unproject: (Int, Int, Float, Bool) -> SIMD3<Float>) -> Bool {
        guard !vertices.isEmpty else { return false }
        let verts = stride(from: 0, to: vertices.count, by: 3).map { SIMD3(vertices[$0], vertices[$0 + 1], vertices[$0 + 2]) }
        func score(_ mirror: Bool) -> Float {
            var sum: Float = 0, n: Float = 0
            for v in stride(from: h / 4, to: 3 * h / 4, by: 12) {
                for u in stride(from: w / 4, to: 3 * w / 4, by: 12) {
                    let d = ptr[v * row + u]; guard d.isFinite, d > 0.12, d < 0.7 else { continue }
                    let p = unproject(u, v, d, mirror)
                    var best = Float.greatestFiniteMagnitude
                    for q in verts { best = min(best, simd_distance_squared(p, q)) }
                    if best < 0.0009 { sum += best.squareRoot(); n += 1 }   // a menos de 3 cm
                }
            }
            return n < 20 ? .greatestFiniteMagnitude : sum / n - n * 1e-6
        }
        return score(true) < score(false)
    }

    private func finish() {
        let payload = ScanPayload(vertices: vertices, indices: indices, rightEye: rightEye, leftEye: leftEye, cloud: cloud)
        set(.done, "Listo: \(cloud.count / 3) puntos capturados", 1)
        DispatchQueue.main.async { self.onFinish?(payload) }
    }

    private func set(_ p: Phase, _ m: String, _ prog: Double) {
        state = p
        DispatchQueue.main.async { self.phase = p; self.message = m; self.progress = prog }
    }
    private func ui(progress: Double) { DispatchQueue.main.async { self.progress = progress } }
}
