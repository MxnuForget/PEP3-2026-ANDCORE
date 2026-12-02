import os
from dataclasses import dataclass
from pathlib import Path

CARPETA_DATOS = Path(__file__).parent / "datos"
# Base de datos de esta versión (datos reales de CosmoPix + BME280). La versión con datos
# simulados usaba datos/andcore.db, que no se modifica.
RUTA_BASE_DATOS = Path(os.environ.get("ANDCORE_BASE_DATOS", CARPETA_DATOS / "andcore.sqlite"))
CARPETA_KP = CARPETA_DATOS / "kp"


@dataclass(frozen=True)
class ParametrosDeteccion:
    umbral_brillo: int = 40
    area_minima_pixeles: int = 2
    area_maxima_pixeles: int = 200
    fraccion_maxima_pixeles_brillantes: float = 0.01
    brillo_maximo_fondo: float = 25.0
    fotogramas_calibracion: int = 100
