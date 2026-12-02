# ANDCORE 🌌
## Observatorio estadístico de eventos astronómicos visibles desde Cochabamba

Proyecto de Probabilidad y Estadística — Ingeniería en Sistemas  
Universidad Privada Franz Tamayo (Unifranz), Cochabamba · 2026  
**Grupo: ORION X**

## ¿Qué es ANDCORE?

ANDCORE es un proyecto que busca estudiar eventos astronómicos que se puedan observar desde Cochabamba. La idea es reunir información del cielo y utilizar programación y estadística para analizar los datos y, más adelante, estimar la posibilidad de observar ciertos eventos.

El proyecto se está realizando por etapas. Primero trabajamos en preparar la Raspberry Pi y dejar listo el entorno para poder continuar con el desarrollo. Todavía estamos buscando una cámara compatible para la Raspberry Pi.

Mientras tanto, desarrollamos **[CosmoPix](CosmoPix/)**, una aplicación iOS propia programada en Xcode que **usa la cámara del iPhone en lugar de la cámara de la Raspberry Pi**. Con ella se aprovecha el sensor CMOS del iPhone 15 Pro Max para registrar posibles eventos de partículas cósmicas.

## Avance del proyecto

Hasta el momento se trabajó en la preparación inicial del equipo:

| Área | Avance |
|---|---|
| Hardware | Se identificó y preparó una Raspberry Pi 4 Model B de 4 GB. |
| Sistema operativo | Se preparó la tarjeta de almacenamiento con Raspberry Pi Imager. |
| Conexión | Se trabajó en la conexión de red y el acceso remoto mediante SSH. |
| Refrigeración | Se instaló un ventilador y se colocaron disipadores para ayudar a controlar la temperatura de la Raspberry Pi. |
| Python | Se instaló y comprobó Python 3.13.5. |
| Entorno virtual | Se creó y activó el entorno virtual `.venv` dentro de la carpeta de trabajo. |
| Herramientas | Se instalaron o comprobaron Git 2.47.3, `python3-venv`, `python3-pip` y `python3-dev`. |
| Organización | Se creó la estructura inicial de carpetas para separar las distintas partes del proyecto. |
| Cámara | Seguimos buscando una cámara compatible con la Raspberry Pi 4. Como alternativa se usa la cámara del iPhone mediante la app CosmoPix. |
| App móvil CosmoPix | App iOS instalada y probada en el iPhone 15 Pro Max: captura *dark frames* de forma estable (5 min, 602 frames, exposición 0.5 s, ISO 12 500) y guarda CSV y PNG. Ya aparecieron los primeros frames con píxeles brillantes. |
| Programación | El grupo continúa trabajando en el desarrollo del código Python. |

Por ahora, el avance corresponde principalmente a la preparación del hardware y del entorno de trabajo. Los módulos del observatorio todavía deben desarrollarse y probarse.

## 📱 CosmoPix: la cámara del iPhone como sensor

**Responsable:** Emanuel Flores Torrico · **Carpeta:** [`CosmoPix/`](CosmoPix/)

### La idea
Como todavía no tenemos una cámara compatible para la Raspberry Pi, decidimos usar el sensor de imagen que ya tenemos: el de un **iPhone 15 Pro Max**. Para eso se programa una aplicación propia en **Xcode (Swift + SwiftUI)**.

### La propuesta
Con la cámara **completamente tapada**, el sensor CMOS no recibe luz. Si aun así se encienden píxeles, una de las causas posibles es el paso de **partículas cargadas**, como los muones de rayos cósmicos. Es el mismo principio que usa el proyecto científico CREDO. CosmoPix:

1. Captura **imágenes oscuras (dark frames)** con exposición e ISO fijos.
2. Mide los píxeles de cada imagen y guarda los datos (CSV + PNG sin pérdida).
3. Más adelante detectará agrupaciones de píxeles brillantes como **eventos candidatos** y calculará estadísticas.

Un píxel brillante no siempre es una partícula: también puede ser ruido térmico o un píxel defectuoso. Por eso hablamos de **eventos candidatos** y la validación estadística es parte del proyecto, lo que conecta con la materia de Probabilidad y Estadística.

### Avance
| Etapa | Estado |
|---|---|
| 1. App funcional (interfaz, navegación, permisos, datos del dispositivo) | ✅ Completa |
| 2. Captura de dark frames y guardado de datos | ✅ Completa y verificada en el iPhone 15 Pro Max |
| 3. Detección de eventos candidatos | ✅ Completa y verificada (eventos sintéticos + sesión real en el iPhone) |
| 4. Estadísticas e historial | ✅ Completa (Poisson, IC exacto, pruebas χ², verificadas contra SciPy) |
| 5. Pruebas reales en el iPhone 15 Pro Max | ⏳ En curso (sesiones cortas listas; faltan sesiones largas) |

### Herramientas
iPhone 15 Pro Max · MacBook Pro · Xcode 26.6 · Swift · SwiftUI · AVFoundation · Accelerate · Core Image · Git y GitHub

**Primera prueba real (2 de diciembre):** con la cámara tapada con cinta aislante, el iPhone registró 602 imágenes oscuras en 5 minutos sin perder ninguna. El fondo quedó casi negro (0.24 sobre 255) y dos imágenes mostraron píxeles muy brillantes (241 y 170), posibles eventos que se analizarán en la etapa de detección. También se descubrió que la exposición máxima estable del iPhone es de 0.5 s. Todo está documentado en las [pruebas reales](CosmoPix/docs/ARQUITECTURA.md#pruebas-reales-en-el-iphone-15-pro-max-2-de-diciembre-de-2026).

Los datos que genera la app (CSV y PNG) se copian a la Raspberry Pi y se analizan con Python y OpenCV: ver [RaspberryPi/](RaspberryPi/README.md).

Toda la documentación de la app está en el [README de CosmoPix](CosmoPix/README.md) y en su [arquitectura](CosmoPix/docs/ARQUITECTURA.md).

## Organización del repositorio

```text
PEP3-2026-ANDCORE/
├── ANDCORE/          Documento del proyecto, presentación y planificación (Gantt)
├── docs/             Configuración y evidencias de la Raspberry Pi
├── CosmoPix/         App iOS (Xcode) que usa la cámara del iPhone como sensor
├── RaspberryPi/      Estación en Python: BME280, verificación OpenCV, estadística y dashboard
└── README.md
```

### Cómo funciona la estación completa

```text
iPhone 15 Pro Max · CosmoPix                 Raspberry Pi 4 · Python
  cámara tapada, dark frames de 0.5 s          BME280: temperatura, presión, humedad
  detector de eventos en vivo         ──►      importar sesiones → intervalos de conteo
  frames.csv, events.csv, PNG                  verificación independiente con OpenCV
                                               índice Kp (GFZ Potsdam + NOAA SWPC)
                                               Poisson, IC 95 %, χ², regresión, 70/30
                                               dashboard web (Streamlit)
```

## Trabajo realizado en la Raspberry Pi

Como parte de la preparación inicial se realizaron estos pasos:

1. Identificación de la Raspberry Pi 4 Model B de 4 GB.
2. Preparación de la tarjeta de almacenamiento utilizando Raspberry Pi Imager.
3. Configuración de la conexión de red y del acceso remoto por SSH.
4. Comprobación de la dirección IP local desde la terminal.
5. Instalación y comprobación de Python, Git y las herramientas necesarias.
6. Creación y activación de un entorno virtual de Python.
7. Creación de las carpetas iniciales para organizar el proyecto.
8. Instalación del ventilador y colocación de disipadores para mejorar la refrigeración del equipo.

Los comandos y datos técnicos que se pudieron registrar están en [Configuración inicial de Raspberry Pi](docs/configuracion-raspberry-pi.md). También se puede revisar el [avance de hardware](docs/avance-hardware.md).

## Estructura inicial de trabajo

En la terminal de la Raspberry Pi se creó la siguiente estructura dentro de la carpeta `~/ANDCORE`:

```text
ANDCORE/
├── captura/
├── dashboard/
├── datos/
├── estadistica/
├── main.py
├── procesamiento/
├── pruebas/
├── README.md
├── requirements.txt
└── .venv/
```

Esta es la estructura que se preparó en la Raspberry Pi para organizar el trabajo. La presencia de los archivos y carpetas en esa estructura no significa que todos los módulos ya estén desarrollados. El entorno virtual `.venv` es local y no se incluye en este repositorio.

## Herramientas y recursos

| Recurso | Uso en el proyecto |
|---|---|
| Raspberry Pi 4 Model B (4 GB) | Equipo principal para las pruebas del observatorio. |
| Raspberry Pi OS | Sistema operativo de la Raspberry Pi. |
| SSH | Acceso remoto al equipo desde otra computadora. |
| Python 3.13.5 | Lenguaje preparado para el desarrollo. |
| Git 2.47.3 y GitHub | Control de versiones y almacenamiento del proyecto. |
| Ventilador y disipadores | Ayudan a mantener la temperatura del equipo. |

Para la app móvil se utilizan además un **iPhone 15 Pro Max**, **Xcode 26.6**, **Swift / SwiftUI**, **AVFoundation** y **Accelerate** (ver [CosmoPix](CosmoPix/)).

Para las siguientes etapas se tiene previsto trabajar con herramientas como OpenCV, NumPy, pandas, SciPy, Matplotlib y Streamlit. También se considera utilizar información abierta de NASA y NOAA. Su integración se realizará conforme avance el desarrollo.

## Integrantes y responsabilidades

| Integrante | Responsabilidad |
|---|---|
| Emanuel Flores Torrico | Hardware y captura. Desarrollo de la app CosmoPix. |
| Jhenny Puma Velásquez | Investigación y desarrollo. |
| Marcelo Andrés Gantier Rodríguez | Dashboard. |

El grupo continúa avanzando en el código Python y en la búsqueda de una cámara adecuada para la Raspberry Pi 4.

## Evidencias del trabajo

En [docs/evidencias](docs/evidencias/) se encuentran las 10 fotografías del trabajo realizado con la Raspberry Pi. En ellas se puede observar la placa, la preparación del almacenamiento, las comprobaciones de red, el trabajo desde la terminal, la instalación de herramientas, la estructura inicial y el montaje del sistema de refrigeración.

Estas imágenes corresponden al proceso realizado y sirven como respaldo del avance de hardware y configuración.

## Estado del software

| Parte | Estado |
|---|---|
| CosmoPix: captura, detección y estadística en el iPhone | ✅ Verificada en el iPhone 15 Pro Max |
| Python: importar sesiones reales de CosmoPix | ✅ Probado con una sesión real |
| Python: verificación con OpenCV sobre los PNG reales | ✅ Probada (eventos inyectados: 6/6) |
| Python: registro del BME280 y cruce por hora | 🟡 Código probado con lecturas simuladas; falta el sensor físico |
| Python: índice Kp, estadística y dashboard | 🟡 Listos; falta la sesión larga de datos reales |

Instrucciones de instalación y uso en [RaspberryPi/README.md](RaspberryPi/README.md).

## Próximas tareas

- Conectar el sensor BME280 y probarlo en la Raspberry Pi.
- Sesión larga de captura (toda una noche) con el BME280 registrando al mismo tiempo.
- Importar la sesión, verificarla con OpenCV y publicar los resultados en el dashboard.
- Informe final y presentación.
- Fase 2 (próximo año): NASA NeoWs, meteoros, red de estaciones.

## Fuentes que se tienen previstas

- NASA Open APIs: https://api.nasa.gov
- NOAA Space Weather Prediction Center: https://www.swpc.noaa.gov

---

**Grupo ORION X · Unifranz · 2026**
