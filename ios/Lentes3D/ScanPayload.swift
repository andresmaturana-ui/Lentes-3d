import Foundation

/// Lo que la app le entrega a la página. Todo en metros, en el sistema de la cara de ARKit:
/// x hacia la derecha de quien mira (la izquierda de la persona), y hacia arriba, z hacia afuera de la cara.
struct ScanPayload: Codable {
    var units = "m"
    var vertices: [Float]   // malla de la cara (1220 vértices × 3)
    var indices: [Int]      // triángulos
    var rightEye: [Float]   // centro del ojo derecho de la persona
    var leftEye: [Float]
    var cloud: [Float]      // nube de puntos de la cámara de profundidad (lados de la cabeza y orejas)
}
