# ANDCORE · Estación Raspberry Pi

Parte de la estación que corre en la **Raspberry Pi 4 Model B (4 GB)**: recibe las sesiones reales
grabadas por la app **CosmoPix** en el iPhone 15 Pro Max (sensor de la cámara tapado), registra el
ambiente con el sensor **BME280**, verifica las detecciones con **OpenCV** y hace el análisis
estadístico (Poisson, intervalo de confianza, χ², regresión, validación 70/30) con un **dashboard** en
Streamlit.

```
iPhone 15 Pro Max (CosmoPix)            Raspberry Pi 4 (esta carpeta)
  dark frames 0.5 s, ISO máx.             BME280: temperatura, presión, humedad (cada 30 s)
  detector en vivo → events.csv   ──►     importar: intervalos de conteo + ambiente por hora
  frames PNG sin pérdida                  verificar-opencv: segundo detector sobre los PNG
                                          kp: índice geomagnético (GFZ + NOAA)
                                          analizar / dashboard
```

## Estructura

| Carpeta / archivo | Contenido |
|---|---|
| `main.py` | Comandos: `importar`, `verificar-opencv`, `registrar-ambiente`, `sensor`, `kp`, `analizar`, `capturar` |
| `captura/cosmopix.py` | **Fuente real**: lee las sesiones de CosmoPix y las divide en intervalos de conteo |
| `captura/sensores.py` | BME280 por I²C (y un sensor simulado solo para pruebas) |
| `captura/fuentes.py`, `captura/sesion.py` | Cámara simulada y webcam USB (versión anterior, solo demostración) |
| `procesamiento/deteccion.py` | Algoritmo OpenCV: fotograma oscuro de referencia, umbral, agrupación de píxeles |
| `procesamiento/verificacion.py` | Reprocesa los PNG reales con OpenCV y compara con la app |
| `datos/almacenamiento.py` | Base SQLite: sesiones, intervalos, eventos, lecturas ambientales |
| `datos/kp.py` | Descarga del índice Kp |
| `estadistica/analisis.py` | Poisson, IC exacto, χ², validación 70/30, regresión, tasa por hora |
| `dashboard/app.py` | Panel web |
| `pruebas/` | Pruebas automáticas (`python -m unittest discover -s pruebas -t .`) |

## Resultados con datos reales (3 de diciembre de 2026)

Instalación real en la Raspberry Pi 4 (Debian 13 «trixie», Python 3.13.5, reloj sincronizado en UTC):
código en `~/ANDCORE/repo/RaspberryPi`, entorno `.venv`, OpenCV 5.1 y Streamlit 1.68. Las **12 pruebas
automáticas pasan** también en la Raspberry Pi.

**Sesión del iPhone importada:** `2026-12-03_00-01-27` (1 h 01 min de captura, 7 377 frames de 0.5 s).

```text
python main.py importar datos/sesiones/2026-12-03_00-01-27 --intervalo 300
✓ 12 intervalos de 300 s (1 incompleto descartado), 6 eventos, 1.00 h de exposición

python main.py analizar -k 5
Tasa: 6.01 eventos/h · IC 95 %: [2.20, 13.07]
P(N >= 5) en la próxima hora: 71.6%
Media: 0.500 · varianza: 0.636 · varianza/media: 1.273
```

| Resultado | Valor |
|---|---|
| Conteos por intervalo de 5 min | 0, 0, 0, 0, 0, 2, 2, 0, 0, 0, 1, 1 |
| Tasa λ | **6.0 eventos por hora** (IC 95 % exacto: 2.2 – 13.1) |
| Prueba de dispersión | D = 14.0, gl = 11, **p = 0.47** → no se rechaza Poisson |
| Predicción | P(al menos 5 eventos en la próxima hora) = **71.6 %** |
| Validación 70/30 | Tasa 0.50 por intervalo en ambas partes; P(≥ 1 evento) predicha 39 %, observada 50 % |
| χ² de bondad de ajuste | No aplicable todavía: con 6 eventos no hay clases con frecuencia esperada ≥ 5 |
| Kp | 2 919 valores (12 meses) descargados de GFZ Potsdam y NOAA SWPC |

El séptimo evento de la sesión cayó en el último intervalo, que quedó incompleto y se descartó.

**Verificación con OpenCV** sobre los 743 PNG reales (12 MP) de la sesión, en la propia Raspberry Pi
(3 min 44 s):

```text
python main.py verificar-opencv datos/sesiones/2026-12-03_00-01-27
Frames PNG procesados: 743 (rechazados por luz: 0)
Eventos OpenCV: 7 · eventos de la app en esos frames: 7
Coinciden: 7 · solo la app: 0 · solo OpenCV: 0
```

Dos detectores independientes, el de la app (Swift) y el de OpenCV (Python), encontraron
exactamente los mismos 7 eventos.

**Dashboard** en la red local: `http://<ip-de-la-raspberry>:8501`, probado con estos datos.

**BME280:** el módulo llegó con los pines sin soldar. El código del sensor está listo y probado con
lecturas simuladas; la prueba con el sensor físico queda para cuando esté soldado.

## Guía de la noche: BME280 + sesión larga

### 1. Conectar el BME280 (Raspberry Pi **apagada y desenchufada**)

| BME280 | Raspberry Pi (pin físico) |
|---|---|
| VCC / VIN | 1 (3,3 V) — **no** usar 5 V salvo que el módulo lo indique |
| GND | 9 |
| SDA | 3 |
| SCL | 5 |

Comprobar que el ventilador no use esos pines.

### 2. Preparar la Raspberry Pi (desde la Mac, misma red WiFi)

```bash
ssh <usuario>@<ip-de-la-raspberry>
cd ~/ANDCORE
git clone https://github.com/MxnuForget/PEP3-2026-SKYSHOWER.git repo   # la primera vez
cd repo/RaspberryPi                                                  # luego: git pull
python3 -m venv --system-site-packages .venv
source .venv/bin/activate
pip install -r requirements.txt -r requirements-raspberry.txt
sudo raspi-config nonint do_i2c 0
sudo apt install -y i2c-tools
i2cdetect -y 1          # debe aparecer 76 o 77
python main.py sensor   # una lectura real
```

Si aparece `77`, agregar `--direccion-bme280 77` a los comandos del sensor.

### 3. Iniciar el registro del ambiente (queda corriendo toda la noche)

```bash
tmux new -s ambiente                     # o: nohup ... &
source .venv/bin/activate
python main.py registrar-ambiente --cada 30
# Ctrl+B y luego D para dejarlo en segundo plano
```

La hora se guarda en UTC con el reloj de la Raspberry Pi (sincronizado por internet). El iPhone también
guarda UTC, así se cruzan los datos.

### 4. Iniciar la sesión larga en el iPhone

Cámara trasera tapada con cinta, iPhone **boca abajo junto a la Raspberry Pi**, conectado al cargador,
CosmoPix abierto → Captura → exposición 1/2 s, ISO máximo, duración *Sin límite* → Iniciar.
No salir de la app (iOS detiene la cámara en segundo plano).

### 5. A la mañana siguiente

1. En el iPhone: Detener sesión.
2. Copiar la carpeta de la sesión a la Raspberry Pi: Finder (iPhone conectado) → Archivos → CosmoPix →
   `Sessions/<fecha>` → copiar a la Mac, y luego:
   ```bash
   scp -r ~/Desktop/<fecha> <usuario>@<ip>:~/ANDCORE/repo/RaspberryPi/datos/sesiones/
   ```
3. En la Raspberry Pi:
   ```bash
   python main.py importar datos/sesiones --intervalo 600     # intervalos de 10 min
   python main.py verificar-opencv datos/sesiones/<fecha>
   python main.py kp
   python main.py analizar -k 5
   streamlit run dashboard/app.py --server.address 0.0.0.0
   ```
4. Abrir el panel desde la Mac o el celular: `http://<ip-de-la-raspberry>:8501`.

**Tamaño del intervalo:** con ~0.4 eventos/min, intervalos de 10 min dan ~4 eventos por intervalo, lo
que permite la prueba χ². Se pueden importar varias veces con distinto `--intervalo`.

## Verificación realizada (2 y 3 de diciembre de 2026)

- Las 12 pruebas automáticas originales siguen pasando con los cambios.
- `importar` con la sesión real de 3 min del iPhone: 3 intervalos completos de 60 s (el último,
  incompleto, se descarta), 0 eventos (igual que la app); las 17 sesiones anteriores al detector se
  omiten con su motivo.
- `verificar-opencv` sobre 37 PNG reales de 12 MP: 0 eventos, igual que la app. Con 6 eventos
  artificiales inyectados en esos PNG: **6/6 detectados y 6/6 coincidentes con la app**, 0 de más.
- Cruce con el BME280 probado con lecturas **simuladas** cada 30 s en el horario de la sesión:
  2 lecturas por intervalo de 1 min, promediadas correctamente. **Falta la prueba con el sensor real.**
- Resultados con la sesión real de 1 hora: ver [Resultados con datos reales](#resultados-con-datos-reales-3-de-diciembre-de-2026).
- La referencia oscura se calcula fotograma a fotograma para que los frames de 12 MP quepan en la
  memoria de la Raspberry Pi.

## Limitaciones

- Un evento candidato no es una detección confirmada de un muón.
- El iPhone entrega frames procesados por su ISP, no el sensor sin procesar.
- La regresión con presión y temperatura necesita muchas horas de datos: con una noche, la presión
  varía poco y el resultado será exploratorio.
- El índice Kp es solo contexto: no se usa para predecir.
