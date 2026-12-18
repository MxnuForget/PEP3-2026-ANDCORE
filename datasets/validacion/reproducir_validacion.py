"""Reproduce la validación estadística de SkyShower / ANDCORE a partir de los datos del repositorio.

Uso (desde la raíz del repositorio, con las dependencias de RaspberryPi/requirements.txt):

    python datasets/validacion/reproducir_validacion.py

Lee las sesiones de datasets/sesiones/, usa el mismo código de la estación (RaspberryPi/) para
dividirlas en intervalos de 5 minutos y escribe en datasets/validacion/:

    intervalos_5min.csv     conteo de eventos por intervalo de cada sesión
    resultados.json         todos los resultados numéricos
"""

import json
import sys
from pathlib import Path

import numpy as np
from scipy import stats

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "RaspberryPi"))

from captura.cosmopix import TIPO_PIXEL_CALIENTE, dividir_en_intervalos, leer_sesion  # noqa: E402
from estadistica.analisis import prueba_chi_cuadrado, resumir  # noqa: E402

SESIONES = RAIZ / "datasets" / "sesiones"
SALIDA = RAIZ / "datasets" / "validacion"
INTERVALO_S = 300
CONFIANZA = 0.95

NOMBRES = {
    "2026-12-03_00-01-27": "Sesión de 1 hora (3 dic)",
    "2026-12-10_03-10-51": "Sesión de toda la noche (10 dic)",
    "2026-12-10_10-13-01": "Sesión de la mañana (10 dic)",
}


def garwood(k: int, horas: float, confianza: float = CONFIANZA) -> tuple[float, float]:
    alfa = 1 - confianza
    inferior = stats.chi2.ppf(alfa / 2, 2 * k) / 2 if k > 0 else 0.0
    superior = stats.chi2.ppf(1 - alfa / 2, 2 * k + 2) / 2
    return inferior / horas, superior / horas


def homogeneidad(conteos: list[int], horas: list[float]) -> dict:
    conteos, horas = np.array(conteos, float), np.array(horas, float)
    tasa = conteos.sum() / horas.sum()
    esperados = tasa * horas
    chi2 = float(((conteos - esperados) ** 2 / esperados).sum())
    gl = len(conteos) - 1
    return {
        "observados": conteos.astype(int).tolist(),
        "esperados": [round(e, 2) for e in esperados],
        "tasa_combinada_h": round(tasa, 3),
        "chi2": round(chi2, 3),
        "gl": gl,
        "p": round(float(stats.chi2.sf(chi2, gl)), 3),
        "ic95_combinada_h": [round(v, 2) for v in garwood(int(conteos.sum()), horas.sum())],
    }


def analizar_sesion(carpeta: Path, filas_csv: list[str]) -> dict:
    sesion = leer_sesion(carpeta)
    det = sesion.resumen_detector
    eventos = sesion.eventos[sesion.eventos["kind"] != TIPO_PIXEL_CALIENTE]
    horas = det["exposedSeconds"] / 3600
    k = len(eventos)
    ic = garwood(k, horas)

    intervalos, incompletos = dividir_en_intervalos(sesion, INTERVALO_S)
    conteos = intervalos["conteo"].to_numpy()
    for indice, fila in intervalos.iterrows():
        filas_csv.append(
            f"{carpeta.name},{indice},{fila['inicio'].isoformat()},{fila['frames']},{fila['exposicion']:.1f},{fila['conteo']}"
        )
    horas_intervalos = intervalos["exposicion"].sum() / 3600
    k_intervalos = int(conteos.sum())

    resultado = {
        "nombre": NOMBRES.get(carpeta.name, carpeta.name),
        "inicio_utc": sesion.inicio.isoformat(),
        "frames_analizados": det["framesAnalyzed"],
        "exposicion_h": round(horas, 3),
        "eventos": k,
        "trazas": int((eventos["kind"] == "traza").sum()),
        "pixeles_calientes_mapeados": det["hotPixelCount"],
        "destellos_de_pixeles_calientes_descartados": det["hotPixelEventCount"],
        "tasa_h": round(k / horas, 3),
        "ic95_garwood_h": [round(v, 2) for v in ic],
        "error_relativo": round(1 / np.sqrt(k), 3),
        "intervalos_5min": {
            "completos": len(conteos),
            "incompletos_descartados": incompletos,
            "eventos": k_intervalos,
            "exposicion_h": round(horas_intervalos, 3),
        },
    }

    if len(conteos) >= 10:
        resumen = resumir(conteos)
        d = (resumen.intervalos - 1) * resumen.varianza / resumen.media
        gl = resumen.intervalos - 1
        p_dispersion = 2 * min(stats.chi2.sf(d, gl), stats.chi2.cdf(d, gl))
        resultado["dispersion"] = {
            "media": round(resumen.media, 3),
            "varianza": round(resumen.varianza, 3),
            "varianza_sobre_media": round(resumen.indice_dispersion, 3),
            "D": round(d, 2),
            "gl": gl,
            "zona_aceptacion_95": [round(stats.chi2.ppf(0.025, gl), 1), round(stats.chi2.ppf(0.975, gl), 1)],
            "p_dos_colas": round(float(p_dispersion), 3),
        }
        try:
            prueba = prueba_chi_cuadrado(conteos)
            resultado["chi2_bondad_ajuste"] = {
                "clases": prueba.categorias,
                "observadas": prueba.observadas.astype(int).tolist(),
                "esperadas": [round(e, 2) for e in prueba.esperadas],
                "chi2": round(prueba.estadistico, 3),
                "gl": prueba.grados_libertad,
                "critico_0_05": round(float(stats.chi2.ppf(0.95, prueba.grados_libertad)), 2),
                "p": round(prueba.valor_p, 3),
            }
        except Exception as error:  # pocas clases con frecuencia esperada >= 5
            resultado["chi2_bondad_ajuste"] = f"No aplicable: {error}"
    return resultado


def main() -> None:
    filas_csv = ["sesion,intervalo,inicio_utc,frames_analizados,exposicion_s,eventos"]
    resultados = {"intervalo_s": INTERVALO_S, "sesiones": {}}
    for nombre in NOMBRES:
        resultados["sesiones"][nombre] = analizar_sesion(SESIONES / nombre, filas_csv)

    s = resultados["sesiones"]
    noche = s["2026-12-10_03-10-51"]
    tasa = noche["tasa_h"]
    resultados["prediccion_noche"] = {
        "P_al_menos_5_en_1h": round(float(stats.poisson.sf(4, tasa)), 4),
        "P_al_menos_1_en_10min": round(float(1 - np.exp(-tasa / 6)), 4),
    }
    resultados["homogeneidad_3dic_vs_noche"] = homogeneidad(
        [s["2026-12-03_00-01-27"]["eventos"], noche["eventos"]],
        [s["2026-12-03_00-01-27"]["exposicion_h"], noche["exposicion_h"]],
    )
    manana = s["2026-12-10_10-13-01"]["intervalos_5min"]
    resultados["homogeneidad_noche_vs_manana"] = homogeneidad(
        [noche["eventos"], manana["eventos"]], [noche["exposicion_h"], manana["exposicion_h"]]
    )
    resultados["homogeneidad_tres_sesiones"] = homogeneidad(
        [s["2026-12-03_00-01-27"]["eventos"], noche["eventos"], manana["eventos"]],
        [s["2026-12-03_00-01-27"]["exposicion_h"], noche["exposicion_h"], manana["exposicion_h"]],
    )

    (SALIDA / "intervalos_5min.csv").write_text("\n".join(filas_csv) + "\n", encoding="utf-8")
    (SALIDA / "resultados.json").write_text(json.dumps(resultados, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(json.dumps(resultados, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
