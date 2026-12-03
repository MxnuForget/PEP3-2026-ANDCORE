# CosmoPix — Arquitectura y limitaciones

Componente experimental de ANDCORE. App iOS (Swift + SwiftUI) que usa el sensor CMOS
del iPhone, tapado y sin luz, para registrar **eventos candidatos** compatibles con
impactos de partículas cargadas.

## Estructura

```
CosmoPix/
├── CosmoPixApp.swift          Punto de entrada; crea los servicios compartidos
├── ContentView.swift          Navegación raíz (5 pestañas)
├── Core/
│   ├── Theme.swift            Identidad visual y componentes base (Panel, MetricRow)
│   └── AppSettings.swift      Claves y valores por defecto de la configuración
├── Modules/
│   ├── SensorCapture/         Módulo 1
│   │   ├── CameraAuthorization.swift   Permiso de cámara
│   │   ├── CameraInventory.swift       Cámaras y sus límites reales (ISO, exposición, resolución)
│   │   ├── DeviceMonitor.swift         Estado térmico, batería y almacenamiento
│   │   ├── CaptureEngine.swift         Sesión AVFoundation: formato, exposición/ISO manual, bloqueos
│   │   └── CaptureController.swift     Ciclo de vida de una sesión experimental y telemetría en vivo
│   ├── ParticleDetection/     Módulo 2
│   │   ├── DetectionModels.swift       Parámetros, eventos candidatos, resumen, mapa de píxeles calientes
│   │   ├── ParticleDetector.swift      Umbral, agrupación de píxeles vecinos, alargamiento, píxeles calientes
│   │   └── EventStore.swift            Lectura/escritura de events.csv
│   ├── EventAnalysis/         Módulo 3
│   │   ├── PoissonStatistics.swift     Poisson, χ², IC exacto de Garwood, dispersión, bondad de ajuste
│   │   └── SessionAnalysis.swift       Tasa, conteos por intervalo, distribuciones y fondo de una sesión
│   └── AndcoreData/           Módulo 4
│       ├── ExperimentSession.swift     Modelo de sesión (session.json)
│       ├── SessionRecorder.swift       Estadísticas por frame (vDSP), frames.csv y PNG sin pérdida
│       └── SessionStore.swift          Lectura/escritura de sesiones en Documents/Sessions
└── Features/                  Pantallas
    ├── Dashboard/             1. Resumen y estado del dispositivo
    ├── Capture/               2. Cámara y configuración experimental
    ├── Detection/             3. Eventos candidatos por sesión, con recortes de imagen
    ├── History/               5. Historial y detalle de sesiones, exportar CSV
    ├── Analysis/              4. Estadística: tasa con IC, ajuste a Poisson, gráficos, comparación de sesiones
    ├── PendingScreens.swift   (vacío: ya no quedan pantallas provisionales)
    └── Settings/              6. Parámetros de detección y limitaciones
```

`CosmoPix-Info.plist` (en la raíz, fuera del target) solo añade `UIFileSharingEnabled`;
el resto del Info.plist lo genera Xcode desde los build settings.

El proyecto usa carpetas sincronizadas de Xcode: todo `.swift` dentro de `CosmoPix/`
entra al target sin editar el `.xcodeproj`.

## Decisiones

| Decisión | Motivo |
|---|---|
| Sin dependencias externas | Requisito de la bitácora; Apple ofrece AVFoundation, Core Image y Accelerate. |
| Ajustes fuera de la barra de pestañas | Con 6 pestañas iOS esconde la última en "Más". |
| Estado térmico visible y registrado | El ruido térmico del CMOS crece con la temperatura; afecta la tasa de falsos positivos. |
| Parámetros de cámara leídos del dispositivo | No suponer capacidades de hardware (regla 9). |
| Pantallas pendientes muestran qué falta | Nada de datos simulados o decorativos. |

## Captura de dark frames (Prioridad 2)

1. Cámara trasera principal, formato **420f** (YUV 4:2:0 full range). Se analiza el plano **Y**
   (luminancia, 8 bits, 0–255).
2. Se elige el formato con **mayor exposición máxima**; a igualdad, el de mayor resolución.
3. Exposición e ISO en modo **custom**. La duración de frame se alarga lo más posible, porque la
   exposición no puede superarla. Foco y balance de blancos bloqueados. Estabilización, HDR y
   low-light boost desactivados si el hardware lo permite.
4. Por cada frame se registran en `frames.csv`: índice, tiempo, **exposición e ISO reales leídos
   del EXIF del frame**, luminancia media y máxima.
5. Se guarda 1 de cada N frames como **PNG de 8 bits sin pérdida** (cada valor de píxel se conserva).
6. Si la luminancia media supera 25/255, se avisa de una posible entrada de luz (valor heurístico,
   pendiente de calibrar con datos reales).
7. La sesión se cierra sola si iOS interrumpe la cámara (segundo plano, llamada) y queda registrado
   el motivo. Mientras corre, la pantalla no se bloquea.

### Formato de datos (para ANDCORE)

```
Documents/Sessions/2026-12-02_14-03-27/
├── session.json    metadatos: dispositivo, parámetros aplicados, conteos, estado térmico
├── frames.csv      frame_index,t_seconds,exposure_s,iso,mean_luma,sigma_luma,max_luma,analyzed,candidates,saved_file
├── events.csv      un evento candidato por fila (ver Prioridad 3)
├── frames/frame_000000.png …   1 de cada N + todos los frames con candidatos
└── events/event_0001.png …     recorte de 48×48 alrededor de cada evento

Documents/Calibration/hotpixels.json   mapa de píxeles calientes acumulado entre sesiones
```

Se accede desde **Archivos → En mi iPhone → CosmoPix** o desde Finder con el iPhone conectado.
`frames.csv` y los PNG se leen directamente con Python/OpenCV (`cv2.imread(p, cv2.IMREAD_UNCHANGED)`).

### Verificación realizada

- `SessionRecorder` probado en macOS con frames sintéticos 640×480 con relleno de fila
  (bytesPerRow 768): media, máximo, CSV, EXIF y valores exactos de píxel en el PNG, todos correctos.
- En el simulador, sin cámara, la app muestra el error y no deja carpetas vacías.
- **Pendiente:** captura real en el iPhone 15 Pro Max.

## Pruebas reales en el iPhone 15 Pro Max (2 de diciembre de 2026)

Dispositivo: iPhone 15 Pro Max (iPhone16,2), iOS 27.2.1. Cámara trasera principal cubierta
con 2–3 capas de cinta aislante negra, boca abajo dentro de un cajón.

**Formato elegido por la app:** 4032×3024, 420f, exposición 1/66 000 s – 1.0 s, ISO 55 – 12 320,
1–30 fps, sin binning.

### Problemas encontrados y corregidos
1. **La exposición manual no se mantenía.** Si se fija antes de `startRunning()`, al arrancar
   la cámara vuelve a la autoexposición (el EXIF mostró 1/120 s → 1/2 s subiendo sola).
   **Corrección:** se vuelve a fijar con la sesión ya en marcha. Los primeros ~8 frames siguen
   llegando con autoexposición mientras se aplica; el análisis debe descartarlos (columna `exposure_s`).
2. **El servicio de cámara de iOS se reinicia con exposiciones largas** (AVError −11819,
   *media services were reset*). Barrido de pruebas automáticas (`AutoTest.swift`):

| Exposición pedida | Resultado | Ciclo útil |
|---|---|---|
| 0.25 s | Estable, exposición real 0.25 s | 100 % |
| 0.5 s | **Estable 5 min**, exposición real 0.5 s cada 0.5 s | **100 %** |
| 0.6 s | Estable 15 s | — |
| 0.666 s | La cámara la cambia a 0.5 s de exposición cada 1 s | 50 % |
| 0.75 / 0.9 / 1.0 s | El servicio de cámara se reinicia a los ~4 s | — |

   **Decisión:** exposición máxima de la app = **0.5 s** (`CaptureEngine.maxStableExposureSeconds`).

### Sesión de verificación: 5 minutos, 0.5 s, ISO máximo
- 602 frames en 300.5 s, **0 descartados**, sin huecos de tiempo, **ciclo útil 100 %**.
- Modo manual desde el frame 8; después, **todos** los frames con 0.5 s e ISO 12 500 (EXIF).
- Estado térmico: Templado → Templado.
- Luminancia media del fondo: **0.24 / 255** (el ISP lleva casi todo el ruido oscuro a 0).
- Luminancia máxima por frame: mediana 34; **dos frames destacan: 170 (t = 114 s) y 241 (t = 137 s)**.
  Son los primeros candidatos a revisar con el detector (Prioridad 3). Todavía no se pueden
  clasificar: no se guardó su imagen porque solo se guardaba 1 de cada 10 frames.
- Tamaño de la sesión: 137 MB (61 PNG de 12 MP). El detector deberá guardar solo los frames con
  candidatos para reducir el espacio.

## Detección de eventos candidatos (Prioridad 3)

### Calibración con datos reales
Se analizaron 60 frames de la sesión de 5 minutos (0.5 s, ISO 12 500, cámara tapada):

- Fondo: media **0.24**, σ **0.52**, pero con colas largas (≈ 4 800 píxeles ≥ 5 por frame).
  Por eso un umbral solo de media + k·σ (≈ 3) daría miles de falsos positivos.
- **278 píxeles calientes**: superan 10 en muchos frames, siempre en el mismo lugar; a menudo en
  grupos de 5 por la interpolación de color (demosaico) del ISP.
- Grupos de ruido que no son píxeles calientes, según el umbral del píxel más brillante:
  15 → 42/min, 20 → 4/min, **≥ 25 → 0**.
- Tasa esperada de muones para un sensor de ≈ 0.7 cm² a ~2 550 m: del orden de 1–3 por minuto
  (estimación; el área efectiva y la eficiencia del sensor no se conocen con precisión).

### Algoritmo (`ParticleDetector`)
1. Solo se analizan frames con la exposición manual ya aplicada (EXIF a ±5 % de la pedida) y
   sin entrada de luz (media ≤ 25).
2. Umbral de semilla **T = máx(30, media + 5σ)** (ajustable en Ajustes).
3. Para ir rápido, solo se recorren las filas cuyo máximo (calculado con vDSP) es ≥ 10.
4. Cada píxel ≥ T es semilla; el grupo crece con vecinos (8-conexión) ≥ máx(10, 0.4·T),
   dentro de una ventana de 64×64.
5. Se miden centroide ponderado, número de píxeles, ancho y alto, pico, integral
   (suma de valor − media) y **alargamiento** √(λ₁/λ₂) de los momentos de segundo orden.
6. Clasificación descriptiva: **traza** si alargamiento ≥ 2.5 y ≥ 5 píxeles; si no, **puntual**.
7. **Píxeles calientes:** un píxel que supera 10 en ≥ 3 frames de la sesión, o que ya estaba en el
   mapa persistente (`Calibration/hotpixels.json`), descarta el grupo cuyo pico cae sobre él. Al final
   de la sesión se reclasifican todos los eventos con el mapa completo y el mapa se actualiza.
8. Un frame con más de 200 semillas se considera ruidoso y no se analiza.

La tasa se calcula sobre la **exposición efectiva** = frames analizados × exposición.

### Verificación
- **Prueba sintética con frames reales** (macOS, mismo código): a 60 frames reales del iPhone se
  les inyectaron 30 eventos artificiales (15 puntuales de 3×3 con pico 140 y 15 trazas diagonales
  de 25 px con pico 90). Resultado: **30/30 encontrados, 30/30 bien clasificados, 0 candidatos
  falsos**; los 278 píxeles calientes se reconocieron y descartaron; `events.csv` se relee completo.
- **Sesión real en el iPhone con el detector activo** (3 min, 0.5 s, ISO 12 500, cámara tapada):
  362 frames, 354 analizados (8 descartados por autoexposición), 177 s de exposición efectiva.
  Se detectaron 183 brillos, **todos sobre píxeles calientes** (el mapa quedó con 477 píxeles);
  el máximo de los frames analizados fue 42/255. **Resultado: 0 eventos candidatos.**
- Interpretación: en la sesión de 5 min del mismo día aparecieron 2 frames muy brillantes
  (170 y 241), es decir ≈ 0.4 por minuto. Con esa tasa, ver 0 en 3 minutos es esperable
  (Poisson con λ ≈ 1.2 → P(0) ≈ 30 %). Hace falta registrar sesiones largas (≥ 1 h) para medir
  la tasa con un error razonable (Prioridades 4 y 5). Que la tasa observada sea menor que la
  estimación de 1–3/min puede deberse a la reducción de ruido del ISP y a la eficiencia del sensor.

## Análisis estadístico (Prioridad 4)

Implementado sin dependencias (Swift + Swift Charts), en `Modules/EventAnalysis`.

| Cálculo | Método |
|---|---|
| Tasa | λ̂ = k / T, con T = frames analizados × exposición (solo eventos que no son píxeles calientes) |
| IC 95 % de la tasa | Exacto de Garwood: [½·χ²(0.025; 2k), ½·χ²(0.975; 2k+2)] / T. Con k = 0 da la cota superior |
| Conteos por intervalo | Intervalos de 30 s a 10 min; solo los completos (≥ 90 % de los frames del intervalo más lleno) |
| ¿Es Poisson? (1) | Índice de dispersión D = Σ(xᵢ − x̄)²/x̄ ~ χ²(n − 1), prueba bilateral |
| ¿Es Poisson? (2) | χ² de bondad de ajuste, clases agrupadas hasta frecuencia esperada ≥ 5, gl = clases − 2 |
| Comparación de sesiones | Homogeneidad de tasas de Poisson: χ² = Σ(kᵢ − λ̂Tᵢ)²/(λ̂Tᵢ), gl = sesiones − 1; aviso si algún λ̂Tᵢ < 5 |
| Gráficos | Conteos en el tiempo, observado vs. Poisson, pico, tamaño, alargamiento vs. tamaño, media/σ/máximo del fondo, tasas con IC |

La gamma incompleta regularizada (serie + fracción continua de Lentz) y los cuantiles χ² (bisección)
están programados a mano.

### Verificación
- Todas las funciones comparadas con **SciPy 1.17**: IC de Garwood (k = 0, 1, 2, 5, 10, 50), CDF y
  cuantiles χ², pmf/cdf de Poisson, índice de dispersión y bondad de ajuste. Coinciden hasta ~10⁻¹².
- Pantalla probada en el simulador con la sesión real de 3 min (0 candidatos → tasa 0, IC 0–1.25/min)
  y con una **sesión de prueba sintética** (60 min, proceso de Poisson con λ = 1.5/min, generada solo
  para la prueba y borrada después): la app dio 1.50/min, IC 1.21–1.85, D = 79.3 (p = 0.080),
  χ² = 9.95 (p = 0.007), idénticos a SciPy. El χ² rechazó una muestra que sí era Poisson: es el
  error tipo I esperado con α = 0.05, y la app lo explica en el texto de conclusión.
- Se corrigió durante la prueba: las barras con ancho relativo no se dibujaban en ejes numéricos.

## Primera sesión larga (3 de diciembre de 2026)

Sesión `2026-12-03_00-01-27`, 1 h 01 min, 0.5 s, ISO 12 320, cámara tapada con cinta, iPhone boca
abajo en una caja de cartón con una rendija de ventilación y conectado al cargador.

- **Estabilidad:** 7 385 frames, 7 377 analizados, ningún hueco mayor a 3 s entre frames. Una llamada
  entrante (contestada desde la Mac) no interrumpió la captura.
- **Oscuridad:** luminancia media máxima 1.67/255 en toda la sesión.
- **Píxeles calientes:** el mapa creció de 477 a 2 623 píxeles; 4 576 brillos se descartaron por caer
  en píxeles calientes. El ruido térmico aumenta durante una sesión larga con el cargador conectado.
- **Candidatos:** 7 (5 puntuales, 2 trazas). Tasa 0.11/min (6.8/h), menor que la estimación inicial
  de ≈ 0.4/min, que venía de una sesión de solo 3 minutos.
- **Verificación con OpenCV** en la Raspberry Pi sobre los 743 PNG guardados: 7/7 coincidencias,
  0 eventos de más y 0 de menos.
- **Estadística** (intervalos de 5 min): λ = 6.0/h, IC 95 % 2.2–13.1; D = 14.0 (gl = 11, p = 0.47).
  χ² de bondad de ajuste no aplicable todavía por pocos eventos.
- **Pantalla de detalle de evento** añadida después de la sesión: recorte ampliado sin suavizado y
  frame completo con brillo ×8, con el evento marcado y zoom de hasta ×60.

## Limitaciones técnicas

1. **El video no es el sensor sin procesar.** `AVCaptureVideoDataOutput` entrega frames ya
   procesados por el ISP (reducción de ruido, tone mapping). Esto puede atenuar o eliminar
   impactos débiles.
2. **El RAW Bayer existe, pero va foto a foto.** `AVCapturePhotoOutput` permite capturar RAW/DNG
   en la cámara principal del 15 Pro Max. Es más fiel al sensor, pero tiene más latencia y
   archivos grandes, así que el ciclo de trabajo (tiempo efectivo de exposición) es menor.
3. **La exposición máxima estable es 0.5 s** en el iPhone 15 Pro Max (ver pruebas reales). Más allá, el servicio de cámara de iOS se reinicia.
4. **Simulador:** no tiene cámaras; toda prueba de captura se hace en el dispositivo real.

## Limitaciones científicas

- Un píxel brillante **no** es un muón. Fuentes posibles: ruido térmico, píxeles calientes o
  defectuosos, artefactos del ISP, fugas de luz y radiactividad ambiental.
- CosmoPix reporta **eventos candidatos**. La validación requiere:
  - un mapa de píxeles calientes (píxeles que se repiten en muchos frames → se excluyen);
  - un umbral estadístico sobre el fondo (media + k·σ);
  - comparación de tasas entre sesiones, por ejemplo con el teléfono en distintas orientaciones
    o con blindaje, para distinguir la señal del ruido.

## Plan del MVP

1. ✅ Estructura, navegación, dashboard, permisos e inventario real de cámaras.
2. ✅ Captura: sesión AVFoundation con ISO y exposición bloqueados, dark frames, guardado y metadatos. **Verificada en el iPhone 15 Pro Max** (5 min estables).
3. ✅ Detección: umbral absoluto + k·σ, agrupación de píxeles vecinos, alargamiento, mapa de píxeles calientes. Verificada con eventos sintéticos sobre frames reales y en una sesión real de 3 min.
4. ✅ Estadísticas: tasa con IC exacto, ajuste a Poisson (dispersión y χ²), distribuciones, fondo y comparación entre sesiones. Verificadas contra SciPy.
5. ✅ Pruebas reales: sesión de 1 h con 7 candidatos, verificada con OpenCV en la Raspberry Pi.
