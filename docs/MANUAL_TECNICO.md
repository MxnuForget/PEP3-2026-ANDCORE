# Manual técnico · SkyShower

**Proyecto ANDCORE · Grupo ORION X · Probabilidad y Estadística · Unifranz · Versión 1.0.0**

Este documento describe la arquitectura, las tecnologías, las fuentes de datos, la metodología, los
modelos matemáticos, los algoritmos y los procedimientos de implementación del sistema.

---

## Contenido

1. [Descripción general](#1-descripción-general)
2. [Arquitectura del sistema](#2-arquitectura-del-sistema)
3. [Tecnologías](#3-tecnologías)
4. [Fuentes de datos](#4-fuentes-de-datos)
5. [Metodología experimental](#5-metodología-experimental)
6. [Algoritmo de detección en el iPhone](#6-algoritmo-de-detección-en-el-iphone)
7. [Verificación independiente con OpenCV](#7-verificación-independiente-con-opencv)
8. [Modelos matemáticos y fórmulas](#8-modelos-matemáticos-y-fórmulas)
9. [Estructura del código](#9-estructura-del-código)
10. [Formato y almacenamiento de datos](#10-formato-y-almacenamiento-de-datos)
11. [Comunicación iPhone → Raspberry Pi](#11-comunicación-iphone--raspberry-pi)
12. [Implementación y despliegue](#12-implementación-y-despliegue)
13. [Pruebas y verificación del software](#13-pruebas-y-verificación-del-software)
14. [Limitaciones](#14-limitaciones)

---

## 1. Descripción general

SkyShower es un observatorio de rayos cósmicos de bajo costo formado por dos componentes:

- **CosmoPix**, una app iOS que usa el sensor CMOS de un iPhone 15 Pro Max, con la cámara tapada,
  como detector de partículas cargadas. Captura imágenes oscuras (*dark frames*), detecta destellos en
  tiempo real y calcula la estadística en el propio teléfono.
- **La estación Raspberry Pi**, en Python, que recibe las sesiones por Wi-Fi, verifica cada evento con
  un segundo algoritmo independiente (OpenCV), guarda los datos en SQLite, descarga el índice
  geomagnético Kp y publica un dashboard web.

**Principio físico.** Un muón que atraviesa el silicio del sensor deposita energía y libera
electrones en uno o varios píxeles. Sin luz, el fondo del sensor es casi negro (≈ 0.2 / 255), así que
ese depósito aparece como un punto o una línea brillante. Es el mismo principio que usan proyectos
como CREDO.

## 2. Arquitectura del sistema

```text
iPHONE 15 PRO MAX · CosmoPix (Swift)
  AVFoundation        cámara en modo manual: exposición 0.5 s, ISO 12 320
       ↓
  Accelerate (vDSP)   media, σ y máximo de cada frame
       ↓
  ParticleDetector    umbral + agrupación de píxeles + mapa de píxeles calientes
       ↓
  PoissonStatistics   tasa, IC de Garwood, dispersión, χ², homogeneidad (Swift Charts)
       ↓
  SessionRecorder     session.json · frames.csv · events.csv · PNG sin pérdida
       ↓
  PiUploader          HTTP PUT cada 60 s por la red Wi-Fi local
       ↓
RASPBERRY PI 4 · Estación (Python)
  cosmopix_receiver.py            recibe y guarda las sesiones
       ↓
  captura/cosmopix.py             divide cada sesión en intervalos de conteo → SQLite
       ↓
  procesamiento/verificacion.py   segundo detector independiente con OpenCV
  captura/sensores.py             BME280: temperatura, presión y humedad
  datos/kp.py                     índice geomagnético Kp (GFZ Potsdam + NOAA)
       ↓
  estadistica/analisis.py         Poisson, IC, χ², validación 70/30, regresión
       ↓
  dashboard/app.py                panel web en la red local (Streamlit)
```

| Capa | Responsabilidad | Ubicación |
|---|---|---|
| Captura | Configurar la cámara en modo manual y obtener frames | `CosmoPix/CosmoPix/Modules/SensorCapture/` |
| Detección | Encontrar eventos candidatos en cada frame | `CosmoPix/CosmoPix/Modules/ParticleDetection/` |
| Análisis en el teléfono | Estadística de Poisson | `CosmoPix/CosmoPix/Modules/EventAnalysis/` |
| Datos | Guardar y enviar las sesiones | `CosmoPix/CosmoPix/Modules/AndcoreData/` |
| Recepción | Servidor HTTP en la Pi | `CosmoPix/raspberry/cosmopix_receiver.py` |
| Estación | Importación, verificación, estadística, dashboard | `RaspberryPi/` |

## 3. Tecnologías

| Componente | Tecnología | Uso |
|---|---|---|
| App móvil | Swift (modo de lenguaje 5), SwiftUI, iOS 26.5, Xcode 26.6 | Interfaz y lógica |
| Cámara | AVFoundation (`AVCaptureVideoDataOutput`) | Exposición e ISO manuales, foco y balance bloqueados |
| Procesamiento de imagen | Accelerate (vDSP), Core Image | Estadísticas por frame y PNG sin pérdida |
| Gráficos | Swift Charts | Conteos, distribuciones y tasas |
| Hardware de la estación | Raspberry Pi 4 Model B, 4 GB, con ventilador y disipadores | Servidor y análisis |
| Sistema operativo | Raspberry Pi OS (Debian 13 «trixie») | — |
| Lenguaje de la estación | Python 3.13.5 | — |
| Visión por computadora | OpenCV 5.1 | Verificación independiente |
| Estadística | NumPy, SciPy 1.18, pandas 3.1 | Pruebas y modelos |
| Base de datos | SQLite | Sesiones, intervalos, eventos, ambiente |
| Dashboard | Streamlit | Panel web en la red local |
| Sensor ambiental | BME280 por I²C | Temperatura, presión y humedad |
| Control de versiones | Git y GitHub | Trabajo colaborativo |

La app **no usa dependencias externas**: todo el cálculo estadístico, incluidas la función gamma
incompleta y los cuantiles χ², está programado a mano y verificado contra SciPy.

## 4. Fuentes de datos

| Fuente | Tipo | Descripción |
|---|---|---|
| Sensor CMOS del iPhone 15 Pro Max | Primaria, propia | Frames de 4032 × 3024 px, plano de luminancia Y de 8 bits |
| Sesiones de CosmoPix | Primaria, propia | `session.json`, `frames.csv`, `events.csv` y PNG; publicadas en [`datasets/`](../datasets/) |
| BME280 | Primaria, propia | Temperatura, presión y humedad cada 30 s (código listo; sensor pendiente de soldar) |
| Índice Kp, GFZ Potsdam | Secundaria, abierta | Histórico cada 3 h desde 1932 · Matzka et al. (2021), doi:10.5880/Kp.0001, CC BY 4.0 |
| NOAA Space Weather Prediction Center | Secundaria, abierta | Índice Kp de los últimos 7 días |

## 5. Metodología experimental

1. **Preparación del detector.** Cámara trasera tapada con cinta aislante negra; iPhone boca abajo,
   conectado al cargador, en una caja con ventilación, en Cochabamba (≈ 2 560 m s. n. m.).
2. **Configuración de la cámara.** Formato `420f` (YUV 4:2:0 full range); se elige el formato con
   mayor exposición máxima. Exposición **0.5 s** (la máxima estable en este modelo) e ISO **12 320**
   (el máximo), en modo manual. Foco y balance de blancos bloqueados; estabilización, HDR y
   *low-light boost* desactivados.
3. **Captura.** Dos frames por segundo de forma continua. Se registra la exposición y el ISO **reales**
   de cada frame, leídos del EXIF.
4. **Control de calidad por frame.** Solo se analizan frames con la exposición manual ya aplicada
   (± 5 % de la pedida) y sin entrada de luz (media ≤ 25 / 255).
5. **Detección en vivo** (sección 6) y guardado de los frames con candidatos.
6. **Envío a la Raspberry Pi** por Wi-Fi y **verificación independiente** con OpenCV (sección 7).
7. **Análisis estadístico** con intervalos de conteo de 5 minutos de exposición efectiva (sección 8).
8. **Comparación entre sesiones** para comprobar que el resultado se repite.

**Variable de estudio:** X = número de eventos candidatos en un intervalo de 5 minutos. Es una
variable aleatoria discreta.

**Exposición efectiva:** T = frames analizados × tiempo de exposición. Las tasas se calculan sobre T y
no sobre el tiempo de reloj.

## 6. Algoritmo de detección en el iPhone

Implementado en `ParticleDetector.swift`. Parámetros calibrados con datos reales del sensor tapado:

| Paso | Descripción | Parámetro |
|---|---|---|
| 1 | Se calcula la media y σ del frame con vDSP | — |
| 2 | Umbral de semilla T = máx(umbral absoluto, media + k·σ) | absoluto = 30, k = 5 |
| 3 | Solo se recorren las filas cuyo máximo es ≥ 10 (optimización) | — |
| 4 | Cada píxel ≥ T es semilla; el grupo crece con vecinos (8-conexión) ≥ máx(10, 0.4·T), en una ventana de 64 × 64 | `growFraction` = 0.4 |
| 5 | Se mide centroide ponderado, número de píxeles, ancho, alto, pico, integral Σ(valor − media) y alargamiento | — |
| 6 | **Alargamiento** = √(λ₁ / λ₂), con λ₁ ≥ λ₂ los valores propios de la matriz de momentos de segundo orden | — |
| 7 | **Clasificación:** traza si alargamiento ≥ 2.5 y n ≥ 5 píxeles; si no, puntual | — |
| 8 | **Píxeles calientes:** un píxel que supera 10 en ≥ 3 frames, o que está en el mapa persistente, descarta el grupo cuyo pico cae sobre él | `hotPixelLevel` = 10, `hotPixelMinFrames` = 3 |
| 9 | Un frame con más de 200 semillas se considera ruidoso y no se analiza | `maxSeedsPerFrame` = 200 |
| 10 | Al terminar la sesión se reclasifican todos los eventos con el mapa completo de píxeles calientes | — |

**Calibración.** En la sesión de prueba del 2 de diciembre, con la cámara tapada, el fondo tuvo media
0.24 y σ 0.52, pero con colas largas: un umbral de solo media + 3σ habría producido miles de falsos
positivos. Con un umbral de 25 o más, los grupos de ruido que no son píxeles calientes bajaron a 0 por
minuto. Por eso el umbral absoluto es 30.

## 7. Verificación independiente con OpenCV

Implementada en `RaspberryPi/procesamiento/verificacion.py` y `deteccion.py`, con un algoritmo
distinto al de la app:

1. **Fotograma oscuro de referencia:** mediana de los frames de calibración. La mediana evita que
   una partícula captada durante la calibración contamine el fondo.
2. **Mapa de píxeles calientes** del fondo.
3. Para cada PNG guardado: diferencia = frame − referencia, con los píxeles calientes a cero.
4. **Umbral** de brillo (30) y **componentes conexas** con `cv2.connectedComponentsWithStats`
   (8-conexión), con área entre 2 y 200 píxeles.
5. Se descarta el frame si más del 1 % de sus píxeles superan el umbral (entrada de luz).
6. **Comparación:** un evento de OpenCV coincide con uno de la app si está a menos de **10 píxeles**.

| Sesión | PNG procesados | Coinciden | Solo la app | Solo OpenCV |
|---|---|---|---|---|
| 3 dic (1 h) | 743 | **7 / 7** | 0 | 0 |
| 10 dic (noche) | 4 209 | **44 / 44** | 0 | 6 manchas débiles o fragmentos |
| 10 dic (mañana) | 1 050 | **9 / 9** | 0 | 2 manchas |

## 8. Modelos matemáticos y fórmulas

### 8.1 Distribución de Poisson

Los eventos son raros, independientes y ocurren a una tasa media constante, así que el número de
eventos en un intervalo sigue una distribución de Poisson:

```text
P(X = k) = e^(−μ) · μ^k / k!        con μ = λ · t,   E[X] = Var[X] = μ
```

### 8.2 Estimación de la tasa y su error

```text
λ̂ = k / T                      (k eventos en una exposición efectiva T)
σ(λ̂) = √k / T                  (en Poisson, la varianza del conteo es k)
error relativo = 1 / √k
```

### 8.3 Intervalo de confianza del 95 %

**Aproximación normal:** λ̂ ± 1.96 · √k / T.

**Exacto de Garwood**, el que usan la app y la estación, porque respeta la asimetría de Poisson con
pocos eventos:

```text
λ_inf = ½ · χ²(α/2; 2k) / T          λ_sup = ½ · χ²(1 − α/2; 2k + 2) / T
```

### 8.4 Predicción

```text
P(X ≥ k) = 1 − Σ_{i=0}^{k−1} e^(−μ) μ^i / i!
P(al menos uno en t) = 1 − e^(−λ t)
```

### 8.5 Prueba de dispersión

En Poisson la varianza es igual a la media. El índice de dispersión:

```text
D = (n − 1) · s² / x̄  ~  χ²(n − 1)          prueba de dos colas, α = 0.05
```

### 8.6 Prueba χ² de bondad de ajuste

```text
χ² = Σ (Oᵢ − Eᵢ)² / Eᵢ,     Eᵢ = n · P(X = i | μ = x̄)
gl = clases − 1 − 1          (se resta un grado más porque μ se estima de los datos)
```

Las clases se agrupan hasta que cada frecuencia esperada sea ≥ 5; la última clase absorbe toda la cola.

### 8.7 Homogeneidad entre sesiones

```text
λ̂ = Σkᵢ / ΣTᵢ,     χ² = Σ (kᵢ − λ̂Tᵢ)² / (λ̂Tᵢ),     gl = sesiones − 1
```

### 8.8 Validación del modelo y regresión

- **Validación 70 / 30** (estación): los intervalos se dividen en orden cronológico; la tasa se ajusta
  con el 70 % inicial y se compara la probabilidad predicha de ver al menos k eventos con la
  proporción observada en el 30 % final.
- **Regresión lineal** entre el conteo por intervalo y una variable ambiental (presión, temperatura)
  con `scipy.stats.linregress`; queda lista para cuando se conecte el BME280.

Todos los resultados numéricos están en la [Validación estadística](VALIDACION_ESTADISTICA.md).

## 9. Estructura del código

### App CosmoPix (`CosmoPix/CosmoPix/`)

```text
CosmoPixApp.swift                Punto de entrada; crea los servicios compartidos
ContentView.swift                Navegación: 5 pestañas
Core/
  AppSettings.swift              Claves y valores por defecto de la configuración
  Theme.swift, EventKindStyle.swift   Identidad visual y componentes
Modules/
  SensorCapture/                 CameraAuthorization, CameraInventory, CaptureEngine,
                                 CaptureController, DeviceMonitor, AutoTest
  ParticleDetection/             DetectionModels, ParticleDetector, EventStore
  EventAnalysis/                 PoissonStatistics, SessionAnalysis
  AndcoreData/                   ExperimentSession, SessionRecorder, SessionStore, PiUploader
Features/
  Dashboard/  Capture/  Detection/  Analysis/  History/  Settings/
```

### Estación (`RaspberryPi/`)

| Archivo | Función |
|---|---|
| `main.py` | Comandos: `importar`, `verificar-opencv`, `registrar-ambiente`, `sensor`, `kp`, `analizar`, `capturar` |
| `configuracion.py` | Rutas y parámetros de detección |
| `captura/cosmopix.py` | Lee las sesiones y las divide en intervalos de conteo |
| `captura/sensores.py` | BME280 por I²C |
| `procesamiento/deteccion.py`, `verificacion.py` | Algoritmo OpenCV y comparación con la app |
| `datos/almacenamiento.py` | Base SQLite |
| `datos/kp.py` | Descarga del índice Kp |
| `estadistica/analisis.py` | Poisson, IC exacto, χ², validación 70/30, regresión |
| `dashboard/app.py` | Panel web |
| `pruebas/` | 12 pruebas automáticas |

## 10. Formato y almacenamiento de datos

**En el iPhone**, cada sesión es una carpeta `Documents/Sessions/AAAA-MM-DD_hh-mm-ss/` con
`session.json`, `frames.csv`, `events.csv`, `frames/*.png` (1 de cada 10 frames y todos los que
tuvieron candidatos) y `events/*.png` (recortes de 48 × 48). El mapa de píxeles calientes se guarda
en `Documents/Calibration/hotpixels.json`. El diccionario de datos completo está en
[`datasets/README.md`](../datasets/README.md).

**En la Raspberry Pi**, la base SQLite tiene cuatro tablas:

| Tabla | Contenido |
|---|---|
| `sesiones` | Inicio, fuente, exposición, ISO, dispositivo |
| `intervalos` | Inicio, fin, exposición efectiva, conteo y ambiente promedio |
| `eventos` | Posición, tamaño y brillo de cada evento, ligado a su intervalo |
| `lecturas_ambientales` | Temperatura, presión y humedad del BME280 |

## 11. Comunicación iPhone → Raspberry Pi

`PiUploader.swift` y `cosmopix_receiver.py` usan un protocolo HTTP mínimo dentro de la red local:

| Método | Ruta | Uso |
|---|---|---|
| `GET` | `/status` | Responde `ok`; la app lo usa para saber si la Pi está disponible |
| `PUT` | `/upload/<sesión>/<archivo>` | Guarda el archivo en `~/cosmopix_data/<sesión>/<archivo>` |

La app sincroniza **cada 60 segundos**, también durante la observación, y envía solo los archivos
nuevos. La sesión de toda la noche (9.5 GB) se transfirió completa por este canal. El receptor solo
usa la biblioteca estándar de Python.

## 12. Implementación y despliegue

### App

1. Abrir `CosmoPix/CosmoPix.xcodeproj` en Xcode 26.6 o superior.
2. Elegir el equipo de desarrollo en *Signing & Capabilities*.
3. Compilar y ejecutar en un iPhone real; el simulador no tiene cámara.

### Raspberry Pi

```bash
git clone https://github.com/MxnuForget/PEP3-2026-SKYSHOWER.git ~/ANDCORE/repo
cd ~/ANDCORE/repo/RaspberryPi
python3 -m venv --system-site-packages .venv
source .venv/bin/activate
pip install -r requirements.txt -r requirements-raspberry.txt
python -m unittest discover -s pruebas -t .          # 12 pruebas

# BME280 (opcional)
sudo raspi-config nonint do_i2c 0
i2cdetect -y 1                                       # dirección 76 o 77

# Receptor y análisis
python3 ../CosmoPix/raspberry/cosmopix_receiver.py &
python main.py importar ~/cosmopix_data --intervalo 300
python main.py verificar-opencv ~/cosmopix_data/<sesión>
python main.py kp
python main.py analizar -k 5
streamlit run dashboard/app.py --server.address 0.0.0.0
```

### Reproducir la validación desde el repositorio

```bash
pip install -r RaspberryPi/requirements.txt
python datasets/validacion/reproducir_validacion.py
```

## 13. Pruebas y verificación del software

| Prueba | Resultado |
|---|---|
| Funciones estadísticas de la app frente a SciPy (Garwood, χ², Poisson, dispersión) | Coinciden hasta ~10⁻¹² |
| 30 eventos sintéticos inyectados en 60 frames reales | 30 / 30 encontrados y bien clasificados, 0 falsos |
| 6 eventos inyectados en la verificación OpenCV | 6 / 6 |
| Eventos reales, app frente a OpenCV | **60 / 60** en las tres sesiones |
| Pruebas automáticas de la estación | **12 / 12** en la Raspberry Pi |
| Sesión de 5 h 48 min | 41 711 frames, ninguno perdido, estado térmico normal |
| Envío por Wi-Fi | 9.5 GB transferidos a la Pi |

## 14. Limitaciones

**Técnicas**

- `AVCaptureVideoDataOutput` entrega frames ya procesados por el ISP de iOS (reducción de ruido,
  *tone mapping*), que puede atenuar impactos débiles. El RAW/DNG existe, pero solo foto a foto, con
  más latencia y menor tiempo efectivo de exposición.
- La exposición máxima estable es 0.5 s; más allá, el servicio de cámara de iOS se reinicia.
- iOS detiene la cámara si la app pasa a segundo plano.
- El área sensible es menor a 1 cm² y la eficiencia de detección no se conoce con precisión.

**Científicas**

- Un destello no es necesariamente un muón: la radiactividad natural (radón, potasio-40), el ruido
  térmico y los artefactos del ISP también producen eventos. Por eso se reportan **candidatos**.
- Falta separar la señal cósmica de la radiactividad con mediciones con y sin blindaje.
- El BME280 todavía no está conectado, así que la regresión con presión y temperatura no se ha
  podido aplicar con datos reales.
