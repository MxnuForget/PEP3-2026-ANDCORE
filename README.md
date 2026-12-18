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
| App móvil CosmoPix | App iOS completa e instalada en el iPhone 15 Pro Max: captura *dark frames*, detecta eventos candidatos y calcula la estadística. Sesión de toda la noche (5 h 48 min): **44 eventos candidatos, 6 con traza**, compatibles con Poisson y **verificados 44/44 con OpenCV** en la Raspberry Pi. |
| Programación | Código Python de la estación terminado y funcionando en la Raspberry Pi con datos reales: importación de sesiones, verificación con OpenCV, estadística, índice Kp y dashboard web. |
| Sensor ambiental | BME280 comprado; falta soldarle los pines para conectarlo. El código ya está listo. |

El hardware y el entorno quedaron preparados, y el software de las dos partes (iPhone y Raspberry Pi) ya funciona con datos reales. Los resultados están más abajo, en [Primeros resultados reales](#-primeros-resultados-reales-3-de-diciembre-de-2026).

## 📱 CosmoPix: la cámara del iPhone como sensor

**Responsable:** Emanuel Flores Torrico · **Carpeta:** [`CosmoPix/`](CosmoPix/)

### La idea
Como todavía no tenemos una cámara compatible para la Raspberry Pi, decidimos usar el sensor de imagen que ya tenemos: el de un **iPhone 15 Pro Max**. Para eso se programa una aplicación propia en **Xcode (Swift + SwiftUI)**.

### La propuesta
Con la cámara **completamente tapada**, el sensor CMOS no recibe luz. Si aun así se encienden píxeles, una de las causas posibles es el paso de **partículas cargadas**, como los muones de rayos cósmicos. Es el mismo principio que usa el proyecto científico CREDO. CosmoPix:

1. Captura **imágenes oscuras (dark frames)** con exposición e ISO fijos.
2. Mide los píxeles de cada imagen y guarda los datos (CSV + PNG sin pérdida).
3. Detecta agrupaciones de píxeles brillantes como **eventos candidatos** y calcula sus estadísticas.

Un píxel brillante no siempre es una partícula: también puede ser ruido térmico o un píxel defectuoso. Por eso hablamos de **eventos candidatos** y la validación estadística es parte del proyecto, lo que conecta con la materia de Probabilidad y Estadística.

### Avance
| Etapa | Estado |
|---|---|
| 1. App funcional (interfaz, navegación, permisos, datos del dispositivo) | ✅ Completa |
| 2. Captura de dark frames y guardado de datos | ✅ Completa y verificada en el iPhone 15 Pro Max |
| 3. Detección de eventos candidatos | ✅ Completa y verificada (eventos sintéticos + sesión real en el iPhone) |
| 4. Estadísticas e historial | ✅ Completa (Poisson, IC exacto, pruebas χ², verificadas contra SciPy) |
| 5. Pruebas reales en el iPhone 15 Pro Max | ✅ Sesión de 1 hora con 7 eventos candidatos, verificados 7/7 con OpenCV |
| 6. Sesión de toda la noche | ✅ 5 h 48 min, 44 eventos candidatos (6 con traza), 7.6 por hora |
| 7. Interfaz para el público | ✅ Rediseño visual con explicación de los rayos cósmicos, fórmulas con valores reales y modo científico |
| 8. Envío automático a la Raspberry Pi | ✅ Probado en la Pi real: la sesión de toda la noche (9.5 GB) llegó por Wi-Fi a `CosmoPix/raspberry/cosmopix_receiver.py` |

### Herramientas
iPhone 15 Pro Max · MacBook Pro · Xcode 26.6 · Swift · SwiftUI · AVFoundation · Accelerate · Core Image · Git y GitHub

**Primera prueba real (2 de diciembre):** con la cámara tapada con cinta aislante, el iPhone registró 602 imágenes oscuras en 5 minutos sin perder ninguna. El fondo quedó casi negro (0.24 sobre 255) y dos imágenes mostraron píxeles muy brillantes (241 y 170), posibles eventos que se analizarán en la etapa de detección. También se descubrió que la exposición máxima estable del iPhone es de 0.5 s. Todo está documentado en las [pruebas reales](CosmoPix/docs/ARQUITECTURA.md#pruebas-reales-en-el-iphone-15-pro-max-2-de-diciembre-de-2026).

## 🌌 Primeros resultados reales (3 de diciembre de 2026)

Sesión de **1 hora** con el iPhone 15 Pro Max tapado dentro de una caja, en Cochabamba:

| Resultado | Valor |
|---|---|
| Frames analizados | 7 377 de 0.5 s (61.5 min de exposición efectiva), sin interrupciones |
| Eventos candidatos | **7**: 5 puntuales y **2 con traza** (la más larga: 33 píxeles, alargamiento 9.6) |
| Verificación independiente | OpenCV en la Raspberry Pi encontró **los mismos 7 eventos** (7/7, 0 de más) |
| Tasa | **λ = 6.0 eventos por hora**, IC 95 % exacto: 2.2 – 13.1 |
| ¿Siguen una distribución de Poisson? | Varianza/media = 1.27; prueba de dispersión p = 0.47 → **no se rechaza** |
| Predicción | P(al menos 5 eventos en la próxima hora) = **71.6 %** |

Un evento candidato **no** es una detección confirmada de un muón: también puede ser ruido del
sensor o del procesador de imagen. Con más horas de datos se podrá aplicar la prueba χ² de bondad
de ajuste y estimar la tasa con más precisión. Detalle en el
[README de CosmoPix](CosmoPix/README.md#-resultados-de-la-primera-sesión-larga-3-de-diciembre-de-2026)
y en el [README de la Raspberry Pi](RaspberryPi/README.md#resultados-con-datos-reales-3-de-diciembre-de-2026).

## 🌙 Sesión de toda la noche (10 de diciembre de 2026)

| Resultado | Valor |
|---|---|
| Duración | **5 h 48 min** (41 711 frames, ninguno descartado), estado térmico Normal todo el tiempo |
| Eventos candidatos | **44**: 38 puntuales y **6 con traza** |
| Tasa | **7.6 por hora**, IC 95 % exacto: 5.5 – 10.2 (error estadístico ± 15 %) |
| ¿Siguen una distribución de Poisson? | Dispersión p = 0.51 · **χ² de bondad de ajuste p = 0.35** → sí, son compatibles |
| Verificación en la Raspberry Pi | Sesión recibida por Wi-Fi (9.5 GB); OpenCV confirmó **44 de 44** eventos de la app |
| ¿Se repite el resultado? | Comparada con la sesión del 3 de diciembre: χ² = 0.07, **p = 0.79** → la misma tasa |
| Tasa combinada | 51 eventos en 6.8 h = **7.5 por hora** (IC 95 %: 5.6 – 9.8) |
| Sesión de la mañana (10 dic, enviada en vivo por Wi-Fi) | 9 eventos en 1.42 h = 6.3 por hora, misma tasa que la noche (p = 0.62) · OpenCV confirmó **9 de 9** |
| Las tres sesiones juntas | **60 eventos en 8.24 h = 7.3 por hora** (IC 95 %: 5.6 – 9.4) · homogéneas (p = 0.87) |
| Predicción | P(al menos 5 eventos en la próxima hora) = **87.5 %** |

![Trazas y destellos de la noche](CosmoPix/docs/resultados_noche_2026-12-10.png)

Detalle de cada fórmula en el [README de CosmoPix](CosmoPix/README.md#-resultados-de-la-sesión-de-toda-la-noche-10-de-diciembre-de-2026).

Los datos que genera la app (CSV y PNG) se copian a la Raspberry Pi y se analizan con Python y OpenCV: ver [RaspberryPi/](RaspberryPi/README.md).

Toda la documentación de la app está en el [README de CosmoPix](CosmoPix/README.md) y en su [arquitectura](CosmoPix/docs/ARQUITECTURA.md).

## 🎤 Defensa del proyecto

| Material | Archivo |
|---|---|
| Presentación | [CosmoPix: un detector de rayos cósmicos en tu bolsillo](<CosmoPix/docs/defensa/CosmoPix Un detector de rayos cosmicos en tu bolsillo.pdf>) |
| Guion de la exposición | [Guion de la defensa de CosmoPix](<CosmoPix/docs/defensa/Guion de la defensa de CosmoPix.pdf>) |

| Parte | Contenido | Expuso |
|---|---|---|
| 1 | Introducción: qué es un rayo cósmico, video, nuestro proyecto, LAGO, nuestra historia, cómo funciona y lo que encontramos | Emanuel Flores Torrico |
| 2 | La estadística: variable, tasa, intervalo de confianza, predicción, prueba χ², dispersión y homogeneidad | Jhenny Puma Velásquez |
| 3 | Margen de error, el sistema, visión a futuro y despedida | Marcelo Andrés Gantier Rodríguez |

## Organización del repositorio

```text
PEP3-2026-ANDCORE/
├── ANDCORE/          Documento del proyecto, presentación y planificación (Gantt)
├── docs/             Configuración y evidencias de la Raspberry Pi
├── CosmoPix/         App iOS (Xcode) que usa la cámara del iPhone como sensor; en docs/defensa, la presentación y el guion de la defensa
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

En la Raspberry Pi se usan **OpenCV, NumPy, pandas, SciPy, SQLite y Streamlit**, y datos abiertos del índice geomagnético Kp (GFZ Potsdam y NOAA SWPC). Para la fase 2 se considera utilizar también las APIs abiertas de NASA.

## Integrantes y responsabilidades

| Integrante | Responsabilidad |
|---|---|
| Emanuel Flores Torrico | Hardware y captura. Desarrollo de la app CosmoPix. |
| Jhenny Puma Velásquez | Investigación y desarrollo. |
| Marcelo Andrés Gantier Rodríguez | Dashboard. |

Como cámara se usa el iPhone 15 Pro Max mediante la app CosmoPix, mientras se consigue una cámara compatible con la Raspberry Pi 4.

## Evidencias del trabajo

En [docs/evidencias](docs/evidencias/) se encuentran las 10 fotografías del trabajo realizado con la Raspberry Pi. En ellas se puede observar la placa, la preparación del almacenamiento, las comprobaciones de red, el trabajo desde la terminal, la instalación de herramientas, la estructura inicial y el montaje del sistema de refrigeración.

Estas imágenes corresponden al proceso realizado y sirven como respaldo del avance de hardware y configuración.

## Estado del software

| Parte | Estado |
|---|---|
| CosmoPix: captura, detección, estadística y detalle de eventos con zoom | ✅ Verificada en el iPhone 15 Pro Max con la sesión de 1 hora y la de toda la noche |
| CosmoPix: envío automático de sesiones a la Raspberry Pi por Wi-Fi | ✅ Probado en la Pi real con la sesión de toda la noche (9.5 GB) |
| Python: importar sesiones reales de CosmoPix | ✅ Funcionando en la Raspberry Pi con la sesión de 1 hora |
| Python: verificación con OpenCV sobre los PNG reales | ✅ 7/7 (sesión de 1 h) y 44/44 (toda la noche) eventos reales coinciden con la app (y 6/6 inyectados) |
| Python: índice Kp, estadística y dashboard | ✅ Funcionando en la Raspberry Pi con datos reales |
| Python: registro del BME280 y cruce por hora | 🟡 Código probado con lecturas simuladas; falta soldar y conectar el sensor |

Instrucciones de instalación y uso en [RaspberryPi/README.md](RaspberryPi/README.md).

## Próximas tareas

- Soldar los pines del BME280, conectarlo y probarlo en la Raspberry Pi.
- Nuevas sesiones con el BME280 registrando al mismo tiempo, para la regresión con presión y temperatura.
- Acumular más horas de captura para aplicar la prueba χ² y reducir el intervalo de confianza.
- Informe final.
- Fase 2 (próximo año): NASA NeoWs, meteoros, red de estaciones.

## Fuentes de datos

- Índice Kp, GFZ Potsdam: https://kp.gfz.de (Matzka et al., 2021, doi:10.5880/Kp.0001)
- NOAA Space Weather Prediction Center: https://www.swpc.noaa.gov
- NASA Open APIs (prevista para la fase 2): https://api.nasa.gov

---

**Grupo ORION X · Unifranz · 2026**
