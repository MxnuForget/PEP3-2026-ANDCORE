"""Verificación independiente con OpenCV sobre los frames REALES guardados por CosmoPix.

La app del iPhone detecta los eventos en vivo con su propio algoritmo (Swift + vDSP). Aquí se
vuelve a procesar cada PNG guardado con el algoritmo del documento del proyecto (resta del
fotograma oscuro de referencia, umbral y agrupación de píxeles con OpenCV) y se compara:

- eventos que detectan los dos (coincidencia a menos de 10 píxeles);
- eventos que solo detecta la app;
- eventos que solo detecta OpenCV.

Solo se comparan los frames que CosmoPix guardó como PNG (1 de cada N y todos los que tuvieron
candidatos), con exposición manual ya aplicada.
"""

from dataclasses import dataclass, replace
from pathlib import Path

import cv2
import numpy as np
import pandas as pd

from captura.cosmopix import TIPO_PIXEL_CALIENTE, leer_sesion
from configuracion import ParametrosDeteccion
from procesamiento.deteccion import Evento, construir_referencia_oscura, detectar_eventos

DISTANCIA_COINCIDENCIA = 10.0


@dataclass(frozen=True)
class ResultadoVerificacion:
    frames_procesados: int
    frames_rechazados: int
    frames_referencia: int
    pixeles_calientes: int
    eventos_opencv: list[tuple[int, Evento]]
    eventos_app: pd.DataFrame
    coincidencias: int
    solo_app: int
    solo_opencv: int


def _leer_png(ruta: Path) -> np.ndarray:
    imagen = cv2.imread(str(ruta), cv2.IMREAD_UNCHANGED)
    if imagen is None:
        raise FileNotFoundError(ruta)
    return imagen if imagen.ndim == 2 else cv2.cvtColor(imagen, cv2.COLOR_BGR2GRAY)


def verificar_sesion(
    carpeta: Path, parametros: ParametrosDeteccion, maximo_referencia: int = 15
) -> ResultadoVerificacion:
    sesion = leer_sesion(carpeta)
    frames = sesion.frames
    guardados = frames[(frames["analyzed"] == 1) & frames["saved_file"].notna()]
    rutas = [(int(f.frame_index), sesion.carpeta / "frames" / f.saved_file) for f in guardados.itertuples()]
    rutas = [(i, r) for i, r in rutas if r.exists()]
    if len(rutas) < 3:
        raise FileNotFoundError(f"{sesion.nombre}: hacen falta al menos 3 PNG en frames/ (hay {len(rutas)}).")

    # Referencia oscura con frames repartidos por la sesión.
    pasos = np.linspace(0, len(rutas) - 1, min(maximo_referencia, len(rutas))).round().astype(int)
    referencia = construir_referencia_oscura([_leer_png(rutas[p][1]) for p in sorted(set(pasos))], parametros)

    detectados: list[tuple[int, Evento]] = []
    rechazados = 0
    for indice, ruta in rutas:
        eventos = detectar_eventos(_leer_png(ruta), referencia, parametros)
        if eventos is None:
            rechazados += 1
            continue
        detectados.extend((indice, e) for e in eventos)

    procesados = {i for i, _ in rutas}
    app = sesion.eventos[
        (sesion.eventos["kind"] != TIPO_PIXEL_CALIENTE) & sesion.eventos["frame_index"].isin(procesados)
    ]
    usados = set()
    coincidencias = 0
    for fila in app.itertuples():
        for n, (indice, evento) in enumerate(detectados):
            if n in usados or indice != fila.frame_index:
                continue
            if np.hypot(evento.centro_x - fila.x, evento.centro_y - fila.y) <= DISTANCIA_COINCIDENCIA:
                usados.add(n)
                coincidencias += 1
                break

    return ResultadoVerificacion(
        frames_procesados=len(rutas) - rechazados,
        frames_rechazados=rechazados,
        frames_referencia=len(set(pasos)),
        pixeles_calientes=int(referencia.pixeles_calientes.sum()),
        eventos_opencv=detectados,
        eventos_app=app,
        coincidencias=coincidencias,
        solo_app=len(app) - coincidencias,
        solo_opencv=len(detectados) - len(usados),
    )


def parametros_para_iphone(umbral: int) -> ParametrosDeteccion:
    """Los frames del iPhone tienen un fondo de ~0.24/255; el umbral se calibró en 30 en la app."""
    return replace(ParametrosDeteccion(), umbral_brillo=umbral, area_minima_pixeles=1)
