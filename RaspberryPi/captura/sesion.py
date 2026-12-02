import time
from collections.abc import Iterator

from configuracion import ParametrosDeteccion
from datos.almacenamiento import RepositorioCapturas
from procesamiento.deteccion import construir_referencia_oscura, detectar_eventos

MAXIMO_RECHAZOS_CONSECUTIVOS = 100


class CapturaInvalidaError(Exception):
    pass


def ejecutar_captura(
    camara,
    sensor,
    repositorio: RepositorioCapturas,
    parametros: ParametrosDeteccion,
    total_intervalos: int,
    fotogramas_por_intervalo: int,
    segundos_simulados_por_fotograma: float | None = None,
) -> Iterator[tuple[int, int]]:
    referencia = construir_referencia_oscura(
        [camara.leer(con_particulas=False) for _ in range(parametros.fotogramas_calibracion)],
        parametros,
    )
    sesion_id = repositorio.crear_sesion(camara.nombre, sensor.nombre, fotogramas_por_intervalo)

    # Solo se guardan intervalos completos para que todos tengan la misma exposición.
    for numero_intervalo in range(1, total_intervalos + 1):
        inicio = time.monotonic()
        eventos_intervalo = []
        fotogramas_validos = 0
        rechazos_consecutivos = 0
        while fotogramas_validos < fotogramas_por_intervalo:
            eventos = detectar_eventos(camara.leer(), referencia, parametros)
            if eventos is None:
                rechazos_consecutivos += 1
                if rechazos_consecutivos >= MAXIMO_RECHAZOS_CONSECUTIVOS:
                    raise CapturaInvalidaError(
                        "Demasiados fotogramas saturados: revisa que no entre luz."
                    )
                continue
            rechazos_consecutivos = 0
            fotogramas_validos += 1
            eventos_intervalo.extend(eventos)

        if segundos_simulados_por_fotograma is None:
            duracion_segundos = time.monotonic() - inicio
        else:
            duracion_segundos = fotogramas_por_intervalo * segundos_simulados_por_fotograma

        repositorio.guardar_intervalo(sesion_id, duracion_segundos, eventos_intervalo, sensor.leer())
        yield numero_intervalo, len(eventos_intervalo)
