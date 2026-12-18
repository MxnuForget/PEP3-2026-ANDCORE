# Conjuntos de datos

Datos reales capturados por la app **CosmoPix** en un iPhone 15 Pro Max con la cámara tapada, en
Cochabamba (≈ 2 560 m s. n. m.), y analizados en la Raspberry Pi 4. Son los datos con los que se
calcularon todos los resultados del proyecto.

## Sesiones incluidas

| Carpeta | Fecha (hora de Bolivia) | Frames analizados | Exposición efectiva | Eventos candidatos | Uso |
|---|---|---|---|---|---|
| [`2026-12-02_11-06-12`](sesiones/2026-12-02_11-06-12/) | 2 dic, 11:06 · 5 min | 602 | 5 min | — | Primera prueba de captura (antes del detector) |
| [`2026-12-03_00-01-27`](sesiones/2026-12-03_00-01-27/) | 3 dic, 00:01 · 1 h 01 min | 7 377 | 1.03 h | **7** (2 trazas) | Primera sesión larga |
| [`2026-12-10_03-10-51`](sesiones/2026-12-10_03-10-51/) | 10 dic, 03:10 · 5 h 48 min | 41 711 | 5.79 h | **44** (6 trazas) | Sesión principal del análisis |
| [`2026-12-10_10-13-01`](sesiones/2026-12-10_10-13-01/) | 10 dic, 10:13 · 1 h 29 min | 10 644 | 1.48 h | **10** (1 traza) | Enviada en vivo por Wi-Fi a la Raspberry Pi |

En la sesión de la mañana, uno de los 10 eventos ocurrió a los 4 s, en un intervalo incompleto que el
análisis por intervalos descarta. Por eso en las pruebas de homogeneidad se usan **9 eventos en
1.42 h**.

## Archivos de cada sesión

| Archivo | Contenido |
|---|---|
| `session.json` | Metadatos: inicio y fin en UTC, modelo del dispositivo, ajustes de la cámara (exposición, ISO, resolución, formato) y resumen del detector (parámetros, píxeles calientes, candidatos, trazas) |
| `frames.csv` | Una fila por frame capturado |
| `events.csv` | Una fila por evento detectado |
| `events/event_NNNN.png` | Recorte ampliado de cada evento, sin pérdida |

Los frames completos de 12 MP (944 PNG, 1.9 GB) no se incluyen por su tamaño: los conserva la
estación Raspberry Pi y se usaron para la verificación con OpenCV.

### `frames.csv`

| Columna | Descripción |
|---|---|
| `frame_index` | Número de frame desde el inicio de la sesión |
| `t_seconds` | Segundos desde el inicio de la sesión |
| `exposure_s` | Tiempo de exposición real del frame, en segundos |
| `iso` | Sensibilidad ISO real del frame |
| `mean_luma` | Luminancia media del frame (0 a 255) |
| `sigma_luma` | Desviación estándar de la luminancia |
| `max_luma` | Luminancia máxima del frame |
| `analyzed` | 1 si el detector analizó el frame, 0 si se descartó (calentamiento o luz) |
| `candidates` | Eventos candidatos encontrados en el frame |
| `saved_file` | Nombre del PNG guardado, si se guardó |

### `events.csv`

| Columna | Descripción |
|---|---|
| `event_id` | Número de evento dentro de la sesión |
| `frame_index`, `t_seconds` | Frame y momento en que ocurrió |
| `x`, `y` | Centroide del evento en el sensor, en píxeles (4032 × 3024) |
| `n_pixels` | Píxeles que forman el evento |
| `width`, `height` | Tamaño del rectángulo que lo contiene |
| `peak` | Brillo máximo (0 a 255) |
| `integral` | Brillo total sobre el fondo: suma de (valor − media del frame) |
| `elongation` | Alargamiento √(λ₁/λ₂) de los momentos de segundo orden; es **traza** si es ≥ 2.5 y tiene ≥ 5 píxeles |
| `kind` | `puntual`, `traza` o `pixel_caliente` (los píxeles calientes se excluyen del análisis) |
| `crop_file`, `frame_file` | Recorte del evento y frame completo |
| `peak_pixel` | Índice lineal del píxel más brillante |

## Validación reproducible

La carpeta [`validacion/`](validacion/) contiene el script que recalcula todos los resultados
estadísticos desde estos archivos, con el mismo código de la estación:

```bash
pip install -r RaspberryPi/requirements.txt
python datasets/validacion/reproducir_validacion.py
```

| Archivo | Contenido |
|---|---|
| [`reproducir_validacion.py`](validacion/reproducir_validacion.py) | Script de análisis |
| [`intervalos_5min.csv`](validacion/intervalos_5min.csv) | Conteo de eventos en cada intervalo de 5 min (98 intervalos) |
| [`resultados.json`](validacion/resultados.json) | Todos los resultados: tasas, intervalos de confianza, pruebas χ², dispersión y homogeneidad |

Los resultados de este script se ejecutaron en la Raspberry Pi 4 (Debian 13, Python 3.13.5, SciPy
1.18) y se explican en la [Validación estadística](../docs/VALIDACION_ESTADISTICA.md).

## Licencia y uso

Datos publicados bajo la misma [licencia MIT](../LICENSE) del repositorio. Si los usas, cita el
proyecto: *SkyShower / ANDCORE, Grupo ORION X, Unifranz, 2026.*
