from dataclasses import dataclass

import cv2
import numpy as np

from configuracion import ParametrosDeteccion


class LenteDestapadoError(Exception):
    pass


@dataclass(frozen=True)
class Evento:
    pixeles: int
    intensidad_maxima: int
    centro_x: float
    centro_y: float
    ancho: int
    alto: int


@dataclass(frozen=True)
class ReferenciaOscura:
    fondo: np.ndarray
    pixeles_calientes: np.ndarray


def construir_referencia_oscura(
    fotogramas: list[np.ndarray], parametros: ParametrosDeteccion
) -> ReferenciaOscura:
    # La mediana evita que una partícula captada durante la calibración contamine el fondo.
    # Se calcula sobre la pila en uint8 y la comparación se hace fotograma a fotograma, para que
    # los frames de 12 MP del iPhone quepan en la memoria de la Raspberry Pi.
    fondo = np.median(np.stack(fotogramas), axis=0).astype(np.float32)
    brillo_fondo = float(fondo.mean())
    if brillo_fondo > parametros.brillo_maximo_fondo:
        raise LenteDestapadoError(
            f"Brillo medio del fondo {brillo_fondo:.1f}: entra luz en el sensor."
        )

    veces_sobre_umbral = np.zeros(fondo.shape, dtype=np.uint16)
    for fotograma in fotogramas:
        veces_sobre_umbral += (fotograma.astype(np.float32) - fondo) > parametros.umbral_brillo
    parpadeantes = veces_sobre_umbral >= 2
    siempre_encendidos = fondo > np.median(fondo) + parametros.umbral_brillo
    pixeles_calientes = parpadeantes | siempre_encendidos
    return ReferenciaOscura(fondo.astype(np.uint8), pixeles_calientes)


def detectar_eventos(
    fotograma: np.ndarray, referencia: ReferenciaOscura, parametros: ParametrosDeteccion
) -> list[Evento] | None:
    """Devuelve None si el fotograma no es válido y no debe contar como tiempo de captura."""
    diferencia = cv2.subtract(fotograma, referencia.fondo)
    diferencia[referencia.pixeles_calientes] = 0
    mascara = (diferencia > parametros.umbral_brillo).astype(np.uint8)

    if mascara.mean() > parametros.fraccion_maxima_pixeles_brillantes:
        return None

    cantidad, etiquetas, estadisticas, centros = cv2.connectedComponentsWithStats(
        mascara, connectivity=8
    )
    eventos = []
    for etiqueta in range(1, cantidad):
        area = int(estadisticas[etiqueta, cv2.CC_STAT_AREA])
        if not parametros.area_minima_pixeles <= area <= parametros.area_maxima_pixeles:
            continue
        eventos.append(
            Evento(
                pixeles=area,
                intensidad_maxima=int(diferencia[etiquetas == etiqueta].max()),
                centro_x=float(centros[etiqueta, 0]),
                centro_y=float(centros[etiqueta, 1]),
                ancho=int(estadisticas[etiqueta, cv2.CC_STAT_WIDTH]),
                alto=int(estadisticas[etiqueta, cv2.CC_STAT_HEIGHT]),
            )
        )
    return eventos
