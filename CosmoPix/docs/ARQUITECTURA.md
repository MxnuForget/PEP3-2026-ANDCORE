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
│   ├── ParticleDetection/     Módulo 2 — pendiente (Prioridad 3)
│   ├── EventAnalysis/         Módulo 3 — pendiente (Prioridad 4)
│   └── AndcoreData/           Módulo 4
│       ├── ExperimentSession.swift     Modelo de sesión (session.json)
│       ├── SessionRecorder.swift       Estadísticas por frame (vDSP), frames.csv y PNG sin pérdida
│       └── SessionStore.swift          Lectura/escritura de sesiones en Documents/Sessions
└── Features/                  Pantallas
    ├── Dashboard/             1. Resumen y estado del dispositivo
    ├── Capture/               2. Cámara y configuración experimental
    ├── History/               5. Historial y detalle de sesiones, exportar CSV
    ├── PendingScreens.swift   3–4. Detección y Análisis (por implementar)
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
├── frames.csv      frame_index,t_seconds,exposure_s,iso,mean_luma,max_luma,saved_file
└── frames/frame_000000.png …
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
3. ⏳ Detección: umbral k·σ, agrupación de píxeles vecinos, mapa de píxeles calientes.
4. ⏳ Estadísticas e historial de sesiones.
5. ⏳ Pruebas en el iPhone 15 Pro Max y documentación de resultados.
