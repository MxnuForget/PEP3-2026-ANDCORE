# Cómo ejecutar ANDCORE

## En la computadora (sin cámara ni sensor)

```bash
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt

python -m unittest discover -s pruebas -t .
python main.py capturar
python main.py analizar -k 5
streamlit run dashboard/app.py
```

La captura usa por defecto datos **simulados**: sirven para demostrar el funcionamiento, no son mediciones. Como la simulación genera las trazas con una distribución de Poisson, el resultado de chi-cuadrado no dice nada sobre los rayos cósmicos reales.

En la simulación, cada fotograma representa 1 segundo de exposición.

## BME280 en la Raspberry Pi

Con la Raspberry Pi **apagada y desconectada**, para un módulo BME280 con interfaz I2C compatible con 3,3 V:

| BME280 | Raspberry Pi (pin físico) |
|---|---|
| VCC / VIN | 1 (3,3 V) |
| GND | 9 |
| SDA | 3 |
| SCL | 5 |

Antes de conectar, comprobar las etiquetas del módulo y que el ventilador no ocupe esos pines.

```bash
sudo raspi-config nonint do_i2c 0
sudo apt install -y i2c-tools
i2cdetect -y 1

source .venv/bin/activate
pip install -r requirements-raspberry.txt
python main.py sensor
```

`i2cdetect` debe mostrar `76` o `77`. Si muestra `77`, agregar `--direccion-bme280 77`.

Captura de prueba con el sensor real y la cámara simulada:

```bash
python main.py capturar --sensor bme280 --intervalos 20
```

## Con cámara

Para una webcam USB, con el lente completamente cubierto:

```bash
python main.py capturar --camara webcam --sensor bme280
```

Pendiente antes de tomar datos válidos:

- Probar con la cámara definitiva (la opción `webcam` todavía no se probó con hardware).
- Fijar exposición y ganancia, y desactivar los ajustes automáticos.
- Si la cámara es un módulo CSI, agregar una fuente basada en `picamera2`.
- Ajustar los umbrales de `configuracion.py` con una prueba piloto.
- Revisar manualmente las detecciones (el sistema guarda sus medidas, todavía no sus imágenes).
- Medir el tiempo muerto entre fotogramas: la duración guardada es tiempo de reloj, no exposición efectiva.
