# Lentes 3D

Prototipo: escanea la cara con una foto de frente, estima las medidas (distancia pupilar, ancho en sienes, puente, curvatura) y genera una montura de anteojos paramétrica que se descarga como STL para imprimir en 3D.

- Detección facial: MediaPipe Face Landmarker (escala a partir del iris, ≈ 11,7 mm).
- Montura 3D y exportación STL: three.js.
- Todo corre en el navegador; la foto no se sube a ningún servidor.
