from dataclasses import dataclass

import numpy as np
from scipy import stats

MINIMO_ESPERADO_POR_CATEGORIA = 5
MINIMO_INTERVALOS = 10


class DatosInsuficientesError(Exception):
    pass


@dataclass(frozen=True)
class ResumenDescriptivo:
    intervalos: int
    eventos_totales: int
    media: float
    varianza: float
    indice_dispersion: float


@dataclass(frozen=True)
class PruebaChiCuadrado:
    estadistico: float
    grados_libertad: int
    valor_p: float
    categorias: list[str]
    observadas: np.ndarray
    esperadas: np.ndarray


@dataclass(frozen=True)
class Validacion:
    intervalos_entrenamiento: int
    intervalos_prueba: int
    tasa_entrenamiento: float
    tasa_prueba: float
    k: int
    probabilidad_predicha: float
    proporcion_observada: float


@dataclass(frozen=True)
class Regresion:
    pendiente: float
    intercepto: float
    r_cuadrado: float
    valor_p: float


def _validar_conteos(conteos) -> np.ndarray:
    conteos = np.asarray(conteos, dtype=int)
    if conteos.size < MINIMO_INTERVALOS:
        raise DatosInsuficientesError(
            f"Se necesitan al menos {MINIMO_INTERVALOS} intervalos; hay {conteos.size}."
        )
    return conteos


def resumir(conteos) -> ResumenDescriptivo:
    conteos = _validar_conteos(conteos)
    media = float(conteos.mean())
    varianza = float(conteos.var(ddof=1))
    return ResumenDescriptivo(
        intervalos=conteos.size,
        eventos_totales=int(conteos.sum()),
        media=media,
        varianza=varianza,
        indice_dispersion=varianza / media if media > 0 else float("nan"),
    )


def intervalo_confianza_tasa(conteos, confianza: float = 0.95) -> tuple[float, float]:
    """Intervalo exacto de Poisson para la tasa media por intervalo."""
    conteos = _validar_conteos(conteos)
    total = int(conteos.sum())
    alfa = 1 - confianza
    inferior = stats.chi2.ppf(alfa / 2, 2 * total) / 2 if total > 0 else 0.0
    superior = stats.chi2.ppf(1 - alfa / 2, 2 * total + 2) / 2
    return float(inferior / conteos.size), float(superior / conteos.size)


def probabilidad_al_menos(k: int, tasa: float) -> float:
    return float(stats.poisson.sf(k - 1, tasa))


def _agrupar_categorias(observadas: list, esperadas: list) -> tuple[list, list, list]:
    grupos = []
    inicio, suma_observada, suma_esperada = 0, 0.0, 0.0
    for valor, (observada, esperada) in enumerate(zip(observadas, esperadas)):
        suma_observada += observada
        suma_esperada += esperada
        if suma_esperada >= MINIMO_ESPERADO_POR_CATEGORIA:
            grupos.append([inicio, valor, suma_observada, suma_esperada])
            inicio, suma_observada, suma_esperada = valor + 1, 0.0, 0.0
    if suma_esperada > 0 and grupos:
        grupos[-1][1] = len(observadas) - 1
        grupos[-1][2] += suma_observada
        grupos[-1][3] += suma_esperada

    etiquetas = []
    for posicion, (desde, hasta, _, _) in enumerate(grupos):
        if posicion == len(grupos) - 1:
            etiquetas.append(f"{desde}+")
        else:
            etiquetas.append(str(desde) if desde == hasta else f"{desde}-{hasta}")
    return etiquetas, [grupo[2] for grupo in grupos], [grupo[3] for grupo in grupos]


def prueba_chi_cuadrado(conteos) -> PruebaChiCuadrado:
    conteos = _validar_conteos(conteos)
    tasa = conteos.mean()
    valor_maximo = int(conteos.max())
    observadas = np.bincount(conteos, minlength=valor_maximo + 1).astype(float)
    probabilidades = stats.poisson.pmf(np.arange(valor_maximo + 1), tasa)
    # La última categoría absorbe toda la cola para que las probabilidades sumen 1.
    probabilidades[-1] = stats.poisson.sf(valor_maximo - 1, tasa)

    categorias, observadas_agrupadas, esperadas = _agrupar_categorias(
        list(observadas), list(probabilidades * conteos.size)
    )
    # Se resta un grado de libertad adicional porque la tasa se estima de los datos.
    grados_libertad = len(categorias) - 2
    if grados_libertad < 1:
        raise DatosInsuficientesError("No hay categorías suficientes para chi-cuadrado.")

    observadas_agrupadas = np.array(observadas_agrupadas)
    esperadas = np.array(esperadas)
    estadistico = float(((observadas_agrupadas - esperadas) ** 2 / esperadas).sum())
    return PruebaChiCuadrado(
        estadistico,
        grados_libertad,
        float(stats.chi2.sf(estadistico, grados_libertad)),
        categorias,
        observadas_agrupadas,
        esperadas,
    )


def validar_modelo(conteos, k: int, proporcion_entrenamiento: float = 0.7) -> Validacion:
    """Divide en orden cronológico: ajusta con el inicio y evalúa con el final."""
    conteos = _validar_conteos(conteos)
    corte = int(conteos.size * proporcion_entrenamiento)
    entrenamiento, prueba = conteos[:corte], conteos[corte:]
    tasa_entrenamiento = float(entrenamiento.mean())
    return Validacion(
        intervalos_entrenamiento=entrenamiento.size,
        intervalos_prueba=prueba.size,
        tasa_entrenamiento=tasa_entrenamiento,
        tasa_prueba=float(prueba.mean()),
        k=k,
        probabilidad_predicha=probabilidad_al_menos(k, tasa_entrenamiento),
        proporcion_observada=float((prueba >= k).mean()),
    )


def regresion_lineal(variable_ambiental, conteos) -> Regresion:
    conteos = _validar_conteos(conteos)
    if np.ptp(variable_ambiental) == 0:
        raise DatosInsuficientesError("La variable ambiental no cambia en estos datos.")
    ajuste = stats.linregress(variable_ambiental, conteos)
    return Regresion(
        float(ajuste.slope),
        float(ajuste.intercept),
        float(ajuste.rvalue**2),
        float(ajuste.pvalue),
    )


@dataclass(frozen=True)
class TasaPorHora:
    eventos: int
    horas_exposicion: float
    tasa: float
    inferior: float
    superior: float


def tasa_por_hora(conteos, duraciones_segundos, confianza: float = 0.95) -> TasaPorHora:
    """λ por hora de exposición efectiva, con IC exacto de Poisson (Garwood).

    Sirve aunque los intervalos no midan exactamente lo mismo: usa el total de eventos
    y el total de horas expuestas.
    """
    total = int(np.sum(conteos))
    horas = float(np.sum(duraciones_segundos)) / 3600
    if horas <= 0:
        raise DatosInsuficientesError("No hay tiempo de exposición registrado.")
    alfa = 1 - confianza
    inferior = stats.chi2.ppf(alfa / 2, 2 * total) / 2 if total > 0 else 0.0
    superior = stats.chi2.ppf(1 - alfa / 2, 2 * total + 2) / 2
    return TasaPorHora(total, horas, total / horas, float(inferior / horas), float(superior / horas))


def regresion_con_datos_validos(variable_ambiental, conteos) -> Regresion:
    """Regresión solo con los intervalos que tienen lectura ambiental (los demás son NaN)."""
    variable = np.asarray(variable_ambiental, dtype=float)
    conteos = np.asarray(conteos)
    validos = ~np.isnan(variable)
    if validos.sum() < MINIMO_INTERVALOS:
        raise DatosInsuficientesError(
            f"Solo {int(validos.sum())} intervalos tienen lecturas del BME280; se necesitan {MINIMO_INTERVALOS}."
        )
    return regresion_lineal(variable[validos], conteos[validos])
