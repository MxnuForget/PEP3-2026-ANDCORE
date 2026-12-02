"""Índice geomagnético Kp (variable de contexto exploratoria, sección 4.3 del documento).

Fuentes:
- GFZ Potsdam, productor oficial del índice Kp (histórico cada 3 h desde 1932):
  https://kp.gfz.de/app/files/Kp_ap_since_1932.txt
  Matzka, J. et al. (2021). Geomagnetic Kp index. GFZ Data Services. doi:10.5880/Kp.0001 (CC BY 4.0)
- NOAA SWPC, últimos 7 días (incluye el día actual, valores preliminares):
  https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json

Kp va de 0 (calma) a 9 (tormenta geomagnética extrema); Kp ≥ 5 se considera tormenta.
"""

import io
import json
import ssl
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

import pandas as pd

URL_GFZ = "https://kp.gfz.de/app/files/Kp_ap_since_1932.txt"
URL_NOAA = "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json"
AGENTE = "ANDCORE-estacion-educativa/1.0"


def _contexto_ssl() -> ssl.SSLContext:
    # El Python de python.org en macOS no trae certificados; certifi viene con requests/streamlit.
    try:
        import certifi

        return ssl.create_default_context(cafile=certifi.where())
    except ImportError:
        return ssl.create_default_context()


def _descargar(url: str, tiempo_limite: int = 120) -> bytes:
    solicitud = urllib.request.Request(url, headers={"User-Agent": AGENTE})
    with urllib.request.urlopen(solicitud, timeout=tiempo_limite, context=_contexto_ssl()) as respuesta:
        return respuesta.read()


def leer_gfz(texto: str) -> pd.DataFrame:
    columnas = ["anio", "mes", "dia", "hora", "hora_media", "dias", "dias_m", "kp", "ap", "definitivo"]
    tabla = pd.read_csv(io.StringIO(texto), comment="#", sep=r"\s+", names=columnas)
    tabla = tabla[tabla["kp"] >= 0]
    momento = pd.to_datetime(
        dict(year=tabla["anio"], month=tabla["mes"], day=tabla["dia"]), utc=True
    ) + pd.to_timedelta(tabla["hora"], unit="h")
    return pd.DataFrame(
        {"momento": momento, "kp": tabla["kp"].astype(float), "ap": tabla["ap"].astype(float),
         "definitivo": tabla["definitivo"].astype(int), "fuente": "GFZ"}
    )


def leer_noaa(datos: bytes) -> pd.DataFrame:
    registros = json.loads(datos)
    # Formato actual: lista de objetos. Formato antiguo: lista de listas con encabezado.
    if registros and isinstance(registros[0], list):
        encabezado, *filas = registros
        registros = [dict(zip(encabezado, fila)) for fila in filas]
    tabla = pd.DataFrame(registros)
    return pd.DataFrame(
        {"momento": pd.to_datetime(tabla["time_tag"], utc=True), "kp": tabla["Kp"].astype(float),
         "ap": tabla.get("a_running", pd.Series([None] * len(tabla))).astype(float),
         "definitivo": 0, "fuente": "NOAA SWPC"}
    )


def actualizar_kp(carpeta: Path, meses: int = 12) -> pd.DataFrame:
    """Descarga los últimos `meses` meses de Kp (cada 3 h) y los guarda en carpeta/kp_3h.csv."""
    desde = datetime.now(timezone.utc) - timedelta(days=round(meses * 30.44))
    gfz = leer_gfz(_descargar(URL_GFZ).decode("utf-8"))
    gfz = gfz[gfz["momento"] >= desde]
    try:
        noaa = leer_noaa(_descargar(URL_NOAA, 30))
        noaa = noaa[noaa["momento"] > gfz["momento"].max()]
    except OSError:
        noaa = gfz.iloc[0:0]
    kp = pd.concat([gfz, noaa], ignore_index=True).sort_values("momento")
    carpeta.mkdir(parents=True, exist_ok=True)
    kp.to_csv(carpeta / "kp_3h.csv", index=False)
    return kp


def leer_kp(carpeta: Path) -> pd.DataFrame:
    ruta = carpeta / "kp_3h.csv"
    if not ruta.exists():
        return pd.DataFrame(columns=["momento", "kp", "ap", "definitivo", "fuente"])
    kp = pd.read_csv(ruta)
    kp["momento"] = pd.to_datetime(kp["momento"], utc=True, format="ISO8601")
    return kp


def kp_en(kp: pd.DataFrame, momento: pd.Timestamp) -> float | None:
    """Valor de Kp del bloque de 3 h que contiene `momento`."""
    anteriores = kp[kp["momento"] <= momento]
    if anteriores.empty or momento - anteriores["momento"].iloc[-1] > pd.Timedelta(hours=3):
        return None
    return float(anteriores["kp"].iloc[-1])
