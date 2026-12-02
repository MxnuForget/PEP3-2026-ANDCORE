"""Fuente de datos REAL: sesiones grabadas por la app CosmoPix en el iPhone 15 Pro Max.

Reemplaza a la cámara simulada. Cada sesión de CosmoPix es una carpeta con:
    session.json  metadatos (inicio en UTC, exposición e ISO reales, resumen del detector)
    frames.csv    una fila por frame: tiempo, exposición, luminancia, si se analizó, candidatos
    events.csv    una fila por evento candidato (posición, tamaño, pico, tipo)
    frames/*.png  frames guardados (PNG de 8 bits sin pérdida)

La importación divide la sesión en intervalos de tiempo completos y cuenta los eventos
candidatos de cada uno (se excluyen los píxeles calientes). La duración de cada intervalo es
la EXPOSICIÓN EFECTIVA: frames analizados × tiempo de exposición. Si hay lecturas del BME280
registradas en esas mismas horas, se promedian y se guardan con el intervalo.
"""

import json
from dataclasses import dataclass
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pandas as pd

from captura.sensores import LecturaAmbiental
from datos.almacenamiento import RepositorioCapturas
from procesamiento.deteccion import Evento

FUENTE_CAMARA = "iphone-cosmopix"
TIPO_PIXEL_CALIENTE = "pixel_caliente"
FRACCION_INTERVALO_COMPLETO = 0.9


class SesionCosmoPixError(Exception):
    pass


@dataclass(frozen=True)
class SesionCosmoPix:
    carpeta: Path
    nombre: str
    inicio: datetime
    exposicion_segundos: float
    iso: float
    dispositivo: str
    frames: pd.DataFrame
    eventos: pd.DataFrame
    resumen_detector: dict


@dataclass(frozen=True)
class ResultadoImportacion:
    sesion_id: int
    intervalos: int
    intervalos_incompletos: int
    eventos: int
    exposicion_segundos: float
    intervalos_con_ambiente: int


def leer_sesion(carpeta: Path) -> SesionCosmoPix:
    carpeta = Path(carpeta)
    try:
        meta = json.loads((carpeta / "session.json").read_text(encoding="utf-8"))
        frames = pd.read_csv(carpeta / "frames.csv")
    except FileNotFoundError as error:
        raise SesionCosmoPixError(f"{carpeta.name}: falta {Path(error.filename).name}.") from error

    if "analyzed" not in frames.columns or meta.get("detection") is None:
        raise SesionCosmoPixError(
            f"{carpeta.name}: la sesión se grabó antes del detector de CosmoPix (no tiene 'analyzed' ni events.csv)."
        )
    if meta.get("endDate") is None:
        raise SesionCosmoPixError(f"{carpeta.name}: la sesión quedó incompleta (sin fecha de fin).")

    ruta_eventos = carpeta / "events.csv"
    eventos = pd.read_csv(ruta_eventos) if ruta_eventos.exists() else pd.DataFrame(columns=["frame_index", "kind"])
    ajustes = meta["settings"]
    return SesionCosmoPix(
        carpeta=carpeta,
        nombre=carpeta.name,
        inicio=datetime.fromisoformat(meta["startDate"].replace("Z", "+00:00")),
        exposicion_segundos=float(ajustes["exposureSeconds"]),
        iso=float(ajustes["iso"]),
        dispositivo=meta.get("deviceModel", "iPhone"),
        frames=frames,
        eventos=eventos,
        resumen_detector=meta["detection"],
    )


def dividir_en_intervalos(sesion: SesionCosmoPix, segundos_intervalo: float) -> tuple[pd.DataFrame, int]:
    """Devuelve una fila por intervalo completo: índice, inicio, fin, exposición y conteo.

    Un intervalo es completo si tiene al menos el 90 % de los frames analizados del intervalo
    más lleno (descarta el último intervalo cortado y los que perdieron frames).
    """
    frames = sesion.frames.copy()
    frames["exposicion"] = frames["exposure_s"].fillna(sesion.exposicion_segundos)
    frames["intervalo"] = (frames["t_seconds"] // segundos_intervalo).astype(int)
    analizados = frames[frames["analyzed"] == 1]

    por_intervalo = analizados.groupby("intervalo").agg(
        frames=("frame_index", "size"), exposicion=("exposicion", "sum")
    )
    if por_intervalo.empty:
        return por_intervalo.assign(conteo=[]), 0
    completos = por_intervalo[por_intervalo["frames"] >= FRACCION_INTERVALO_COMPLETO * por_intervalo["frames"].max()]

    candidatos = sesion.eventos[sesion.eventos["kind"] != TIPO_PIXEL_CALIENTE]
    intervalo_de_frame = frames.set_index("frame_index")["intervalo"]
    conteos = candidatos["frame_index"].map(intervalo_de_frame).value_counts()

    resultado = completos.copy()
    resultado["conteo"] = conteos.reindex(resultado.index, fill_value=0).astype(int)
    resultado["inicio"] = [sesion.inicio + timedelta(seconds=i * segundos_intervalo) for i in resultado.index]
    resultado["fin"] = [sesion.inicio + timedelta(seconds=(i + 1) * segundos_intervalo) for i in resultado.index]
    return resultado, len(por_intervalo) - len(completos)


def promedio_ambiental(lecturas: pd.DataFrame, inicio: datetime, fin: datetime) -> tuple[LecturaAmbiental | None, int]:
    if lecturas.empty:
        return None, 0
    ventana = lecturas[(lecturas["momento"] >= inicio) & (lecturas["momento"] < fin)]
    if ventana.empty:
        return None, 0
    return (
        LecturaAmbiental(
            float(ventana["temperatura_c"].mean()),
            float(ventana["presion_hpa"].mean()),
            float(ventana["humedad_pct"].mean()),
        ),
        len(ventana),
    )


def importar_sesion(
    carpeta: Path,
    repositorio: RepositorioCapturas,
    segundos_intervalo: float = 300,
    reemplazar: bool = False,
) -> ResultadoImportacion:
    sesion = leer_sesion(carpeta)
    existente = repositorio.sesion_importada(sesion.nombre, segundos_intervalo)
    if existente is not None:
        if not reemplazar:
            raise SesionCosmoPixError(
                f"{sesion.nombre} ya está importada con intervalos de {segundos_intervalo:g} s (sesión {existente}). "
                "Usa --reemplazar para importarla de nuevo."
            )
        repositorio.borrar_sesion(existente)

    intervalos, incompletos = dividir_en_intervalos(sesion, segundos_intervalo)
    if intervalos.empty:
        raise SesionCosmoPixError(
            f"{sesion.nombre}: ningún intervalo completo de {segundos_intervalo:g} s. Usa un intervalo más corto."
        )

    fin_sesion = sesion.inicio + timedelta(seconds=float(sesion.frames["t_seconds"].max()) + 60)
    lecturas = repositorio.leer_lecturas_ambientales(
        sesion.inicio.astimezone(timezone.utc).isoformat(timespec="seconds"),
        fin_sesion.astimezone(timezone.utc).isoformat(timespec="seconds"),
    )
    sesion_id = repositorio.crear_sesion(
        FUENTE_CAMARA,
        "bme280" if not lecturas.empty else "sin sensor",
        fotogramas_por_intervalo=int(round(segundos_intervalo / sesion.exposicion_segundos)),
        inicio=sesion.inicio.isoformat(timespec="seconds"),
        origen=sesion.nombre,
        segundos_intervalo=segundos_intervalo,
        exposicion_segundos=sesion.exposicion_segundos,
        iso=sesion.iso,
        dispositivo=sesion.dispositivo,
    )

    candidatos = sesion.eventos[sesion.eventos["kind"] != TIPO_PIXEL_CALIENTE]
    intervalo_de_frame = sesion.frames.set_index("frame_index")["t_seconds"] // segundos_intervalo
    con_ambiente = 0
    total_eventos = 0
    for indice, fila in intervalos.iterrows():
        del_intervalo = candidatos[candidatos["frame_index"].map(intervalo_de_frame) == indice]
        eventos = [
            Evento(
                pixeles=int(e.n_pixels),
                intensidad_maxima=int(e.peak),
                centro_x=float(e.x),
                centro_y=float(e.y),
                ancho=int(e.width),
                alto=int(e.height),
            )
            for e in del_intervalo.itertuples()
        ]
        detalles = [
            (
                (sesion.inicio + timedelta(seconds=float(e.t_seconds))).isoformat(timespec="seconds"),
                str(e.kind),
                float(e.elongation),
            )
            for e in del_intervalo.itertuples()
        ]
        lectura, cantidad = promedio_ambiental(lecturas, fila["inicio"], fila["fin"])
        con_ambiente += lectura is not None
        total_eventos += len(eventos)
        repositorio.guardar_intervalo(
            sesion_id,
            float(fila["exposicion"]),
            eventos,
            lectura,
            inicio=fila["inicio"].isoformat(timespec="seconds"),
            fin=fila["fin"].isoformat(timespec="seconds"),
            lecturas_ambientales=cantidad,
            detalles_eventos=detalles,
        )

    return ResultadoImportacion(
        sesion_id=sesion_id,
        intervalos=len(intervalos),
        intervalos_incompletos=incompletos,
        eventos=total_eventos,
        exposicion_segundos=float(intervalos["exposicion"].sum()),
        intervalos_con_ambiente=con_ambiente,
    )


def buscar_sesiones(carpeta_raiz: Path) -> list[Path]:
    """Carpetas de sesión dentro de una carpeta (p. ej. la carpeta Sessions copiada del iPhone)."""
    carpeta_raiz = Path(carpeta_raiz)
    if (carpeta_raiz / "session.json").exists():
        return [carpeta_raiz]
    return sorted(p.parent for p in carpeta_raiz.glob("*/session.json"))
