from dataclasses import dataclass

import numpy as np


class SensorError(Exception):
    pass


@dataclass(frozen=True)
class LecturaAmbiental:
    temperatura_c: float
    presion_hpa: float
    humedad_pct: float


class SensorSimulado:
    nombre = "simulado"

    def __init__(self, semilla: int = 2026):
        self.generador = np.random.default_rng(semilla)

    def leer(self) -> LecturaAmbiental:
        return LecturaAmbiental(
            temperatura_c=float(self.generador.normal(22, 1.5)),
            presion_hpa=float(self.generador.normal(752, 2)),
            humedad_pct=float(self.generador.normal(48, 4)),
        )


class SensorBME280:
    nombre = "bme280"

    def __init__(self, direccion: int = 0x76, puerto_i2c: int = 1):
        try:
            import bme280
            import smbus2
        except ModuleNotFoundError as error:
            raise SensorError(
                "Faltan librerías: pip install -r requirements-raspberry.txt"
            ) from error

        self.libreria = bme280
        self.direccion = direccion
        try:
            self.bus = smbus2.SMBus(puerto_i2c)
            self.calibracion = bme280.load_calibration_params(self.bus, direccion)
        except OSError as error:
            raise SensorError(
                f"El BME280 no responde en {hex(direccion)}. "
                "Revisa que I2C esté activado y ejecuta: i2cdetect -y 1"
            ) from error

    def leer(self) -> LecturaAmbiental:
        try:
            muestra = self.libreria.sample(self.bus, self.direccion, self.calibracion)
        except OSError as error:
            raise SensorError("Se perdió la comunicación con el BME280.") from error
        return LecturaAmbiental(muestra.temperature, muestra.pressure, muestra.humidity)
