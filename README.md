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

## 📊 Avance (actualizado el 3 de diciembre de 2026)

| Etapa | Estado | Detalle |
|---|---|---|
| **1. Aplicación funcional** | ✅ Completa | Navegación con 5 pestañas y Ajustes, Dashboard con datos reales del dispositivo (estado térmico, batería, almacenamiento), permiso de cámara, inventario de los parámetros reales de cada cámara (ISO, exposición, resoluciones). |
| **2. Captura experimental** | ✅ Completa y **verificada en el iPhone 15 Pro Max** | Sesiones de dark frames con exposición e ISO manuales; foco y balance de blancos bloqueados; estabilización y HDR desactivados; estadísticas por frame; guardado en CSV y PNG sin pérdida; historial de sesiones. |
| **3. Detección de eventos** | ✅ Completa, verificada con eventos sintéticos y en el iPhone | Umbral calibrado con datos reales (≥ 30 y ≥ media + 5σ), agrupación de píxeles vecinos, clasificación puntual / traza por alargamiento, mapa persistente de píxeles calientes, `events.csv` y recortes PNG de cada evento. |
| **4. Estadísticas** | ✅ Completa, verificada contra SciPy | Tasa por minuto con intervalo de confianza exacto de Poisson, prueba de dispersión y χ² de bondad de ajuste, histogramas, evolución del fondo y comparación de tasas entre sesiones (Swift Charts). |
| **5. Pruebas reales** | ✅ Completa | Sesión real de **1 hora** en el iPhone 15 Pro Max: 7 eventos candidatos (2 con traza), verificados 7/7 con OpenCV en la Raspberry Pi. Ver resultados abajo. |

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

## 📱 Pantallas

| Pantalla | Función |
|---|---|
| **Dashboard** | Estado del dispositivo y del sensor, resumen de sesiones |
| **Captura** | Configuración experimental, iniciar o detener sesión, telemetría en vivo, parámetros aplicados |
| **Detección** | Eventos candidatos de cada sesión: recortes, posición, tamaño, pico, tipo (puntual / traza) y tasa por minuto. Al tocar un evento se ve el recorte ampliado píxel a píxel y el frame completo con el evento marcado, con zoom de hasta ×60 |
| **Análisis** | Tasa con IC 95 %, ¿siguen una distribución de Poisson?, características de los candidatos, fondo del sensor, comparación entre sesiones |
| **Historial** | Sesiones guardadas, detalle y exportación del CSV |
| **Ajustes** | Umbral absoluto, k·σ, tamaño mínimo y limitaciones del método |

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
└── docs/
    ├── ARQUITECTURA.md        Decisiones técnicas y limitaciones en detalle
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
