# Lentes 3D para iPhone (prototipo)

App mínima que usa la **cámara TrueDepth** (la misma de Face ID) para escanear la cara en 3D a escala real
y se la entrega a la app web de lentes (`https://andresmaturana-ui.github.io/Lentes-3d/`), que ya hace el resto:
medidas, montura, plantilla Camilo y STL.

> Los datos de Face ID del desbloqueo **no** son accesibles para ninguna app. Lo que se usa es la cámara TrueDepth vía ARKit.

## Qué hace
1. Abre la página web dentro de la app. Ahí aparece el botón **"Escanear con Face ID"**.
2. El escáner pide mirar de frente (guarda la malla de la cara y el centro de los ojos) y luego girar la cabeza
   a cada lado (acumula puntos de profundidad de sienes y orejas).
3. La página recibe el escaneo, pone solos los puntos de pupilas y puente, y pide tocar las dos orejas en la nube de puntos.
4. Calcula distancia pupilar, ancho entre orejas y ojo–oreja, y muestra la montura sobre tu cara en 3D.

Archivos: `Lentes3D/*.swift` (SwiftUI + ARKit + WKWebView). Requiere iPhone con Face ID (X o posterior) e iOS 17.

## Cómo compilarla (Mac con Xcode 15 o posterior)
1. Xcode → **File › New › Project › iOS › App**. Nombre `Lentes3D`, interfaz **SwiftUI**, lenguaje **Swift**.
2. Borra el `ContentView.swift` y el `Lentes3DApp.swift` que crea Xcode y arrastra los 5 archivos de `Lentes3D/` al proyecto.
3. En el target › **Info**, agrega la clave **Privacy - Camera Usage Description** con un texto como
   "Usamos la cámara TrueDepth para medir tu cara en 3D".
4. En **Signing & Capabilities** elige tu equipo (tu Apple ID sirve).
5. Conecta el iPhone por cable, elígelo arriba y presiona ▶︎. La primera vez, en el iPhone: Ajustes › General ›
   VPN y gestión de dispositivos › confía en tu perfil de desarrollador, y activa el **Modo desarrollador**.

Alternativa: `brew install xcodegen && xcodegen` en esta carpeta genera el proyecto con `project.yml`.

## Cómo compartirla con socios
| Opción | Costo | Cómo instalan | Dura |
|---|---|---|---|
| Apple ID gratis | 0 | Cada iPhone conectado por cable al Mac, desde Xcode | 7 días, luego reinstalar |
| **TestFlight** (recomendado) | 99 USD/año (Apple Developer Program) | Invitación por correo o link; instalan la app TestFlight | 90 días por versión |
| Ad Hoc | 99 USD/año | Registrar el UDID de cada iPhone y enviar el .ipa | 1 año |

Para TestFlight: inscribirse en developer.apple.com/programs, crear la app en App Store Connect,
en Xcode **Product › Archive › Distribute App › TestFlight** y luego invitar a los socios. Como "testers internos"
(agregados al equipo de App Store Connect) no hay revisión; como "externos" hay una revisión breve de Apple.

## Pendiente de probar en un iPhone real
- Que la nube de puntos de profundidad calce con la malla (la app elige sola si la cámara viene espejada).
- Si con 26° de giro se ven bien las orejas; si no, subir el umbral `abs(yaw) > 0.45` en `FaceScanner.swift`.
