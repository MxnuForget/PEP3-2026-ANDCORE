# CosmoPix 📱🌌
### Detección experimental de partículas cósmicas con el sensor CMOS del iPhone

Componente móvil del proyecto **ANDCORE** — Grupo **ORION X** · Unifranz · Cochabamba · 2026
**Autor y responsable:** Emanuel Flores Torrico (Hardware y captura)

---

## 💡 La idea

ANDCORE necesita una cámara para empezar a capturar datos, y todavía no se consiguió una compatible
con la Raspberry Pi 4. Mientras tanto contamos con un sensor de imagen de buena calidad que ya
tenemos en la mano: **la cámara del iPhone 15 Pro Max**.

**CosmoPix** es una aplicación iOS propia, programada en **Xcode con Swift y SwiftUI**, que reemplaza a
la cámara de la Raspberry Pi por la del iPhone. Su objetivo no es tomar fotos: usa el **sensor CMOS**
para registrar posibles impactos de **partículas cargadas** (por ejemplo, muones de rayos cósmicos).

## 🔬 La propuesta

Cuando una partícula cargada atraviesa el sensor CMOS, deposita energía en uno o varios píxeles.
Si la cámara está completamente **tapada**, el sensor no recibe luz y cualquier píxel que se encienda
se debe a otra causa. Es el mismo principio que usa el proyecto científico
**CREDO** (Cosmic-Ray Extremely Distributed Observatory) con teléfonos móviles.

Procedimiento experimental:

1. Tapar la cámara y bloquear toda entrada de luz.
2. Capturar **dark frames** (imágenes oscuras) de forma continua, con exposición e ISO fijos.
3. Analizar los píxeles de cada frame.
4. Encontrar agrupaciones de píxeles brillantes.
5. Medir forma, intensidad y distribución de cada agrupación.
6. Clasificarlas como **eventos candidatos** y separarlas del ruido.

> ⚠️ **Honestidad científica:** un píxel brillante **no** es automáticamente un muón. También puede
> ser ruido térmico, un píxel defectuoso, un artefacto del procesador de imagen o una fuga de luz.
> CosmoPix registra **eventos candidatos**, no detecciones confirmadas. Validarlos es parte del proyecto.

## 🛠️ Herramientas

| Herramienta | Uso |
|---|---|
| iPhone 15 Pro Max | Dispositivo de experimentación (cámara principal de 48 MP, sensor CMOS) |
| MacBook Pro 2019 (Intel i9, 32 GB) | Equipo de desarrollo |
| Xcode 26.6 | Entorno de desarrollo y compilación |
| Swift + SwiftUI | Lenguaje e interfaz |
| Swift Charts | Gráficos estadísticos |
| AVFoundation | Acceso a la cámara, control manual de exposición e ISO |
| Accelerate (vDSP) | Procesamiento numérico rápido de los píxeles |
| Core Image | Procesamiento de imágenes (detección, próximas etapas) |
| Git + GitHub | Control de versiones |
| Claude Code y ChatGPT | Asistentes de programación, arquitectura e investigación |

Sin dependencias externas: todo se hace con frameworks de Apple.

## 📊 Avance (actualizado el 10 de diciembre de 2026)

| Etapa | Estado | Detalle |
|---|---|---|
| **1. Aplicación funcional** | ✅ Completa | Navegación con 5 pestañas y Ajustes, Dashboard con datos reales del dispositivo (estado térmico, batería, almacenamiento), permiso de cámara, inventario de los parámetros reales de cada cámara (ISO, exposición, resoluciones). |
| **2. Captura experimental** | ✅ Completa y **verificada en el iPhone 15 Pro Max** | Sesiones de dark frames con exposición e ISO manuales; foco y balance de blancos bloqueados; estabilización y HDR desactivados; estadísticas por frame; guardado en CSV y PNG sin pérdida; historial de sesiones. |
| **3. Detección de eventos** | ✅ Completa, verificada con eventos sintéticos y en el iPhone | Umbral calibrado con datos reales (≥ 30 y ≥ media + 5σ), agrupación de píxeles vecinos, clasificación puntual / traza por alargamiento, mapa persistente de píxeles calientes, `events.csv` y recortes PNG de cada evento. |
| **4. Estadísticas** | ✅ Completa, verificada contra SciPy | Tasa por minuto con intervalo de confianza exacto de Poisson, prueba de dispersión y χ² de bondad de ajuste, histogramas, evolución del fondo y comparación de tasas entre sesiones (Swift Charts). |
| **5. Pruebas reales** | ✅ Completa | Sesión real de **1 hora** en el iPhone 15 Pro Max: 7 eventos candidatos (2 con traza), verificados 7/7 con OpenCV en la Raspberry Pi. Ver resultados abajo. |
| **6. Sesión de toda la noche** | ✅ Completa | **5 h 48 min**, 41 711 frames, **44 candidatos (6 con traza)**, 7.6 / h. La χ² de bondad de ajuste ya se puede aplicar y es compatible con Poisson; la tasa coincide con la de la primera sesión. |
| **7. Interfaz para el público** | ✅ Completa | Rediseño con colores vivos, explicación de los rayos cósmicos, galería de eventos, fórmulas con los valores reales, calculadora de proyecciones, fuentes de error y modo sencillo / científico. |
| **8. Envío a la Raspberry Pi** | ✅ Probado en la Pi real | La app envía cada sesión por Wi-Fi a `raspberry/cosmopix_receiver.py`, incluso durante la captura. La sesión de toda la noche (4 255 PNG, 9.5 GB) llegó completa a la Raspberry Pi. |

### Lo que ya se verificó
- La app compila sin errores ni warnings, tanto para el simulador como para el iPhone.
- Interfaz, permiso de cámara y navegación probados en el simulador y en el iPhone.
- El grabador de frames se probó con frames sintéticos: media, máximo, CSV y PNG coinciden
  **píxel por píxel** con los valores esperados.
- **Probada en el iPhone 15 Pro Max real** (iOS 27.2.1), con la cámara tapada con cinta aislante:
  sesión de **5 minutos estable**, 602 frames, 0 descartados, exposición **0.5 s** e ISO **12 500**
  bloqueados y **ciclo útil del 100 %**.
- Se encontraron y corrigieron dos problemas reales: la cámara volvía a la autoexposición y el
  servicio de cámara de iOS se reiniciaba con exposiciones de 0.75 s o más. El máximo estable es **0.5 s**.
- Aparecieron los **primeros frames con píxeles brillantes** (241 y 170 sobre un fondo de 0.24/255),
  que se analizarán con el detector de la Etapa 3.

- **Detector de eventos (Etapa 3)** probado con 60 frames reales del iPhone a los que se les
  inyectaron 30 eventos artificiales: los encontró **todos**, los clasificó bien y no dio
  **ningún candidato falso**. Descartó los 278 píxeles calientes del sensor.
- **Detector probado en el iPhone** (sesión de 3 min): 354 frames analizados, 183 brillos
  descartados por ser píxeles calientes, **0 eventos candidatos**. Es coherente con la tasa baja
  observada (≈ 0.4/min); para medirla bien se necesitan sesiones largas (próxima etapa).

- **Estadística (Etapa 4)**: intervalos de confianza, pruebas χ² y de dispersión comparados con
  SciPy: coinciden hasta 12 decimales. Pantalla probada con la sesión real y con una sesión
  sintética de Poisson de 60 minutos.

## 🌌 Resultados de la primera sesión larga (3 de diciembre de 2026)

Sesión `2026-12-03_00-01-27`: iPhone 15 Pro Max con la cámara trasera tapada con cinta, boca abajo
dentro de una caja de cartón y conectado al cargador, en Cochabamba (≈ 2 560 m s. n. m.).

| Dato | Valor |
|---|---|
| Duración | 1 h 01 min (00:01 a 01:03, hora de Bolivia) |
| Exposición / ISO | 0.5 s por frame · ISO 12 320 |
| Frames analizados | **7 377** (8 descartados) · ningún hueco en la captura |
| Exposición efectiva | **61.5 min** |
| Fondo del sensor | luminancia media ≤ 1.67 / 255 (sin entrada de luz) |
| Píxeles calientes excluidos | 2 623 píxeles · 4 576 brillos descartados |
| **Eventos candidatos** | **7**: 5 puntuales y **2 con traza** |
| Tasa | **0.11 / min ≈ 6.8 / h** |

| # | Tiempo | Tipo | Píxeles | Pico | Alargamiento | Comentario |
|---|---|---|---|---|---|---|
| 1 | 26 min 18 s | Puntual | 16 | 181 | 1.3 | Mancha compacta |
| 2 | 26 min 37 s | Puntual | 67 | 222 | 1.7 | El más brillante |
| 3 | 34 min 32 s | **Traza** | 123 | 175 | **9.6** | Línea de 33 × 7 px: el candidato más claro |
| 4 | 34 min 54 s | **Traza** | 22 | 164 | 2.6 | Traza corta en el borde del sensor |
| 5 | 54 min 37 s | Puntual | 25 | 105 | 1.3 | Mancha compacta |
| 6 | 58 min 35 s | Puntual | 5 | 79 | 1.0 | Débil, forma de "+" |
| 7 | 1 h 0 min 25 s | Puntual | 5 | 46 | 1.0 | Débil, forma de "+" |

**Verificación independiente:** los 743 frames PNG guardados se procesaron en la Raspberry Pi con
OpenCV, con otro algoritmo (fotograma oscuro de referencia + umbral + contornos). Encontró
**los mismos 7 eventos, en los mismos frames y posiciones**: 7 coincidencias, 0 de más y 0 de menos.

**Análisis estadístico** (intervalos de 5 min de exposición, 12 intervalos completos, 6 eventos):
- Tasa λ = **6.0 eventos por hora**, IC 95 % exacto: **2.2 a 13.1**.
- Varianza / media = 1.27; prueba de dispersión D = 14.0 con 11 gl, **p = 0.47**: no se rechaza
  que los conteos sigan una distribución de Poisson.
- Probabilidad de detectar al menos 5 eventos en la próxima hora: **71.6 %**.
- La prueba χ² de bondad de ajuste todavía no se puede aplicar: con 6 eventos no se forman clases
  con frecuencia esperada ≥ 5. Hacen falta más horas de datos.

**Interpretación honesta:** los eventos 3 y 4 tienen la forma alargada que deja una partícula
cargada que cruza el sensor en ángulo. Los eventos 6 y 7 son débiles y simétricos: pueden ser ruido
del procesador de imagen. Ninguno es una detección confirmada de un muón.

Detalle de las pruebas en [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md#pruebas-reales-en-el-iphone-15-pro-max-2-de-diciembre-de-2026).

## 🌙 Resultados de la sesión de toda la noche (10 de diciembre de 2026)

Sesión `2026-12-10_03-10-51`: iPhone 15 Pro Max con la cámara tapada, boca abajo y conectado al
cargador, en Cochabamba (≈ 2 560 m s. n. m.), de 03:10 a 08:58 (hora de Bolivia).

| Dato | Primera sesión (3 dic) | **Toda la noche (10 dic)** |
|---|---|---|
| Duración / exposición efectiva | 1 h 01 min / 61.5 min | **5 h 48 min / 347.6 min** |
| Frames analizados | 7 377 | **41 711** (0 descartados) |
| Exposición / ISO | 0.5 s · ISO 12 320 | 0.5 s · ISO 12 320 |
| Eventos candidatos | 7 (2 con traza) | **44 (6 con traza)** |
| Tasa | 6.8 / h | **7.6 / h** |
| IC 95 % exacto (Garwood) | 2.7 – 14.1 / h | **5.5 – 10.2 / h** |
| Error estadístico relativo (1/√k) | ± 38 % | **± 15 %** |
| Estado térmico | Normal | Normal todo el tiempo |

![Trazas y destellos más grandes de la noche](docs/resultados_noche_2026-12-10.png)

**Análisis estadístico** (calculado con NumPy y SciPy a partir de `frames.csv` y `events.csv`):

| Prueba | Fórmula | Resultado | Conclusión |
|---|---|---|---|
| Tasa | λ = k / T = 44 / 347.6 min | 0.127 / min = **7.6 / h** | — |
| Dispersión (intervalos de 5 min) | D = Σ(xᵢ − x̄)² / x̄ ~ χ²(n−1) | s²/x̄ = 1.11 · D = 75.2 · gl = 68 · **p = 0.51** | Compatible con Poisson |
| Bondad de ajuste χ² (5 min) | χ² = Σ(Oᵢ − Eᵢ)² / Eᵢ | O = 36 / 26 / 7 frente a E = 36.5 / 23.3 / 9.3 · χ² = 0.89 · gl = 1 · **p = 0.35** | Compatible con Poisson |
| Conteos por hora | — | 3, 10, 9, 9, 8 · s²/x̄ = 0.99 · p = 0.83 | Tasa estable durante la noche |
| Homogeneidad entre sesiones | χ² = Σ(kᵢ − λ̂Tᵢ)² / (λ̂Tᵢ) | χ² = 0.07 · gl = 1 · **p = 0.79** | **Las dos noches dan la misma tasa** |
| Tasa combinada (51 eventos, 6.8 h) | IC de Garwood | **7.5 / h**, IC 95 %: 5.6 – 9.8 | — |
| Proyección | P(X ≥ 5) = 1 − Σᵢ₌₀⁴ e^(−μ) μⁱ / i!, μ = 7.6 | **87.5 %** | Probabilidad de ver 5 o más en la próxima hora |

**El ruido térmico no explica los eventos:** la luminancia media del fondo apenas pasó de 0.208 a
0.215 / 255 en seis horas y σ de 0.498 a 0.512, mientras la tasa se mantuvo constante.

**Verificación independiente en la Raspberry Pi:** la sesión llegó por Wi-Fi y los 4 209 frames PNG
guardados se procesaron con OpenCV (fotograma oscuro de referencia + umbral + contornos). Resultado:
**44 de 44 eventos de la app confirmados** (a menos de 10 px), ninguno visto solo por la app. OpenCV
encontró además 6 manchas extra: la mayoría son fragmentos de 1 a 3 px pegados a un evento ya contado
o puntos muy débiles; quedan por revisar uno por uno.

**Observaciones honestas:**
- En dos frames aparecieron **dos candidatos a la vez**: los #9 y #10, a unos 13 px, y los #31 y #32,
  a unos 39 px. Pueden ser una misma partícula dividida en dos grupos, una pequeña lluvia o una
  coincidencia.
- La traza #10 (61 px, alargamiento 6.0) es el candidato más claro de la noche.
- Algunos destellos alargados (por ejemplo, el #28) quedan como "puntuales" porque su alargamiento
  no supera el límite de traza: el clasificador es conservador a propósito.
- Que los datos sigan una distribución de Poisson y tengan una tasa estable es **lo esperado para los
  rayos cósmicos**, pero no demuestra que sean muones: la radiactividad natural (radón, potasio-40)
  también produce eventos al azar. El siguiente paso es comparar con blindaje.

## ☀️ Sesión de la mañana (10 de diciembre de 2026)

Sesión `2026-12-10_10-13-01`, capturada mientras la app enviaba los datos **en vivo por Wi-Fi** a la
Raspberry Pi. Números calculados en la Raspberry Pi al importarla (solo intervalos completos de 5 min):

| Dato | Valor |
|---|---|
| Exposición (17 intervalos completos de 5 min) | **1.42 h** |
| Eventos candidatos | **9** |
| Tasa | **6.3 / h**, IC 95 % exacto: 2.9 – 12.0 / h (error ± 33 %) |
| Homogeneidad con la noche (44 en 5.79 h) | χ² = 0.25 · gl = 1 · **p = 0.62** → la misma tasa |
| Verificación con OpenCV en la Raspberry Pi | 1 050 PNG revisados · **9 de 9 eventos confirmados** (2 manchas extra solo de OpenCV) |

**Las tres sesiones juntas** (3 dic, noche y mañana del 10 dic): **60 eventos en 8.24 h = 7.3 / h**
(IC 95 %: 5.6 – 9.4 / h) · homogeneidad entre las tres: χ² = 0.28 · gl = 2 · **p = 0.87**.

## 📱 Pantallas

| Pantalla | Función |
|---|---|
La interfaz está pensada para personas que no conocen los rayos cósmicos. El **modo científico**
(en Ajustes) muestra además todos los datos técnicos.

| Pantalla | Función |
|---|---|
| **Inicio** | Animación de una lluvia de partículas, números principales, el mejor evento, "¿Qué es un rayo cósmico?" en tarjetas, cómo funciona el experimento y las redes LAGO y CREDO |
| **Observar** | Botón grande para empezar, duración rápida, vista en vivo del sensor, estado del envío a la Raspberry Pi y detalles técnicos plegados |
| **Eventos** | Galería de candidatos con paleta de calor y filtros (trazas / destellos). Al tocar uno se ve ampliado píxel a píxel, con su explicación y el frame completo con zoom |
| **Números** | Tasa por hora con IC 95 %, calculadora de proyecciones (Poisson), cada fórmula con los valores reales, pruebas de Poisson, fuentes de error y comparación entre sesiones |
| **Historial** | Sesiones guardadas, detalle y exportación del CSV |
| **Ajustes** | Modo sencillo / científico, envío a la Raspberry Pi, umbrales de detección y límites del método |

## 🗂️ Estructura del código

```text
CosmoPix/
├── CosmoPix.xcodeproj         Proyecto de Xcode
├── CosmoPix-Info.plist        Habilita el acceso a los datos desde la app Archivos
├── CosmoPix/
│   ├── CosmoPixApp.swift      Punto de entrada
│   ├── ContentView.swift      Navegación principal
│   ├── Core/                  Tema visual y configuración
│   ├── Modules/
│   │   ├── SensorCapture/     Módulo 1: cámara, permisos, motor de captura
│   │   ├── ParticleDetection/ Módulo 2: detector de eventos candidatos y píxeles calientes
│   │   ├── EventAnalysis/     Módulo 3: estadística de Poisson (IC, dispersión, χ²)
│   │   └── AndcoreData/       Módulo 4: sesiones, grabador de frames, almacenamiento
│   └── Features/              Pantallas (Dashboard, Captura, Historial, Ajustes…)
├── raspberry/
│   └── cosmopix_receiver.py   Receptor en la Pi: recibe las sesiones que envía la app por Wi-Fi
└── docs/
    ├── ARQUITECTURA.md        Decisiones técnicas y limitaciones en detalle
    ├── resultados_noche_2026-12-10.png  Trazas y destellos de la sesión de toda la noche
    └── anexos/                Material para los anexos del informe
```

El módulo 3 (Event Analysis) contiene la estadística de Poisson y el análisis de cada sesión.

## 💾 Datos que genera (formato para ANDCORE)

Cada sesión se guarda en el iPhone, en **Archivos → En mi iPhone → CosmoPix → Sessions**:

```text
Sessions/2026-12-02_14-03-27/
├── session.json   Metadatos: dispositivo, parámetros aplicados, conteos, estado térmico
├── frames.csv     Una fila por frame: tiempo, exposición e ISO reales, luminancia, candidatos
├── events.csv     Una fila por evento: frame, tiempo, posición, nº de píxeles, pico, alargamiento, tipo
├── frames/        frame_000000.png …  (PNG de 8 bits sin pérdida; incluye todo frame con candidatos)
└── events/        event_0001.png …    (recorte de 48×48 de cada evento)
```

Estos archivos se pueden copiar a la Raspberry Pi y analizar con **Python, OpenCV, pandas y NumPy**:

```python
import cv2, pandas as pd
frames = pd.read_csv("frames.csv")
events = pd.read_csv("events.csv")
candidatos = events[events.kind != "pixel_caliente"]
img = cv2.imread("frames/frame_000000.png", cv2.IMREAD_UNCHANGED)  # valores 0–255 originales
```

## ▶️ Cómo ejecutarlo

1. Abrir `CosmoPix/CosmoPix.xcodeproj` en Xcode 26 o posterior.
2. En **Signing & Capabilities**, elegir el equipo (Apple ID) propio.
3. Conectar el iPhone (iOS 26.5 o posterior, con el Modo desarrollador activado) y presionar ▶︎.
4. En la app: **Captura → tapar la cámara → Iniciar sesión de dark frames**.

## ⚠️ Limitaciones conocidas

- **No es acceso RAW al sensor.** En modo video, iOS entrega frames procesados por el ISP (reducción
  de ruido, etc.). Eso puede atenuar señales débiles. Se estudiará la captura RAW (DNG) como modo
  comparativo.
- **La exposición máxima estable es 0.5 s.** Aunque iOS anuncia hasta 1 s, con 0.75 s o más el servicio de cámara se reinicia.
- **El ruido térmico aumenta con la temperatura.** Por eso cada sesión registra el estado térmico.
- **iOS detiene la cámara si la app pasa a segundo plano.** La sesión se cierra y queda registrado
  el motivo.
- El aviso de "posible entrada de luz" usa un umbral heurístico (25/255) que hay que calibrar.

Más detalle en [docs/ARQUITECTURA.md](docs/ARQUITECTURA.md).

## 🔭 Relación con ANDCORE

| ANDCORE (Raspberry Pi) | CosmoPix (iPhone) |
|---|---|
| Observatorio principal | Componente experimental móvil |
| Python + OpenCV | Swift + SwiftUI + AVFoundation |
| Observación y estadística astronómica | Captura con el CMOS y registro de eventos candidatos |

La integración ya funciona: las sesiones de CosmoPix (CSV y PNG) se copian a la Raspberry Pi, que
las importa, las verifica con OpenCV, las cruza con el sensor BME280 y las publica en un dashboard
web. Ver [RaspberryPi/README.md](../RaspberryPi/README.md).

---

> *"No buscamos aparentar que funciona. Buscamos construir algo que podamos demostrar que funciona."*

**Emanuel Flores Torrico · Grupo ORION X · Unifranz · 2026**
