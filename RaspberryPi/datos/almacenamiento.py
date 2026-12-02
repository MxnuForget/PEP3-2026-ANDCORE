"""Base de datos SQLite de ANDCORE.

Guarda tres fuentes de datos:
- sesiones e intervalos de conteo (de la cámara simulada o de las sesiones reales de CosmoPix);
- eventos detectados en cada intervalo;
- lecturas ambientales del BME280, registradas por separado y cruzadas por hora (UTC).
"""

import sqlite3
from dataclasses import astuple
from datetime import datetime, timezone
from pathlib import Path

import pandas as pd

from captura.sensores import LecturaAmbiental
from procesamiento.deteccion import Evento

ESQUEMA = """
CREATE TABLE IF NOT EXISTS sesiones (
    id INTEGER PRIMARY KEY,
    inicio TEXT NOT NULL,
    fuente_camara TEXT NOT NULL,
    fuente_sensor TEXT NOT NULL,
    fotogramas_por_intervalo INTEGER NOT NULL,
    origen TEXT,
    segundos_intervalo REAL,
    exposicion_segundos REAL,
    iso REAL,
    dispositivo TEXT
);
CREATE TABLE IF NOT EXISTS intervalos (
    id INTEGER PRIMARY KEY,
    sesion_id INTEGER NOT NULL REFERENCES sesiones(id),
    fin TEXT NOT NULL,
    duracion_segundos REAL NOT NULL,
    conteo INTEGER NOT NULL,
    temperatura_c REAL,
    presion_hpa REAL,
    humedad_pct REAL,
    inicio TEXT,
    lecturas_ambientales INTEGER
);
CREATE TABLE IF NOT EXISTS eventos (
    id INTEGER PRIMARY KEY,
    intervalo_id INTEGER NOT NULL REFERENCES intervalos(id),
    pixeles INTEGER NOT NULL,
    intensidad_maxima INTEGER NOT NULL,
    centro_x REAL NOT NULL,
    centro_y REAL NOT NULL,
    ancho INTEGER NOT NULL,
    alto INTEGER NOT NULL,
    momento TEXT,
    tipo TEXT,
    alargamiento REAL
);
CREATE TABLE IF NOT EXISTS lecturas_ambientales (
    id INTEGER PRIMARY KEY,
    momento TEXT NOT NULL,
    temperatura_c REAL NOT NULL,
    presion_hpa REAL NOT NULL,
    humedad_pct REAL NOT NULL,
    fuente TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS lecturas_por_momento ON lecturas_ambientales(momento);
"""


def ahora_utc() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


class RepositorioCapturas:
    def __init__(self, ruta: Path):
        ruta.parent.mkdir(parents=True, exist_ok=True)
        self.conexion = sqlite3.connect(ruta)
        self.conexion.executescript(ESQUEMA)

    # --- sesiones ---

    def crear_sesion(
        self,
        fuente_camara: str,
        fuente_sensor: str,
        fotogramas_por_intervalo: int,
        inicio: str | None = None,
        origen: str | None = None,
        segundos_intervalo: float | None = None,
        exposicion_segundos: float | None = None,
        iso: float | None = None,
        dispositivo: str | None = None,
    ) -> int:
        with self.conexion:
            cursor = self.conexion.execute(
                "INSERT INTO sesiones (inicio, fuente_camara, fuente_sensor, fotogramas_por_intervalo, "
                "origen, segundos_intervalo, exposicion_segundos, iso, dispositivo) "
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (
                    inicio or datetime.now().isoformat(timespec="seconds"),
                    fuente_camara,
                    fuente_sensor,
                    fotogramas_por_intervalo,
                    origen,
                    segundos_intervalo,
                    exposicion_segundos,
                    iso,
                    dispositivo,
                ),
            )
        return cursor.lastrowid

    def sesion_importada(self, origen: str, segundos_intervalo: float) -> int | None:
        fila = self.conexion.execute(
            "SELECT id FROM sesiones WHERE origen = ? AND segundos_intervalo = ?",
            (origen, segundos_intervalo),
        ).fetchone()
        return fila[0] if fila else None

    def borrar_sesion(self, sesion_id: int) -> None:
        """Solo para reimportar una sesión de CosmoPix (los archivos originales no se tocan)."""
        with self.conexion:
            self.conexion.execute(
                "DELETE FROM eventos WHERE intervalo_id IN (SELECT id FROM intervalos WHERE sesion_id = ?)",
                (sesion_id,),
            )
            self.conexion.execute("DELETE FROM intervalos WHERE sesion_id = ?", (sesion_id,))
            self.conexion.execute("DELETE FROM sesiones WHERE id = ?", (sesion_id,))

    # --- intervalos y eventos ---

    def guardar_intervalo(
        self,
        sesion_id: int,
        duracion_segundos: float,
        eventos: list[Evento],
        lectura: LecturaAmbiental | None,
        inicio: str | None = None,
        fin: str | None = None,
        lecturas_ambientales: int | None = None,
        detalles_eventos: list[tuple[str, str, float]] | None = None,
    ) -> None:
        """detalles_eventos: (momento, tipo, alargamiento) de cada evento, si se conocen."""
        ambiente = astuple(lectura) if lectura else (None, None, None)
        with self.conexion:
            cursor = self.conexion.execute(
                "INSERT INTO intervalos (sesion_id, fin, duracion_segundos, conteo, temperatura_c, "
                "presion_hpa, humedad_pct, inicio, lecturas_ambientales) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)",
                (
                    sesion_id,
                    fin or datetime.now().isoformat(timespec="seconds"),
                    duracion_segundos,
                    len(eventos),
                    *ambiente,
                    inicio,
                    lecturas_ambientales,
                ),
            )
            detalles = detalles_eventos or [(None, None, None)] * len(eventos)
            self.conexion.executemany(
                "INSERT INTO eventos (intervalo_id, pixeles, intensidad_maxima, centro_x, centro_y, "
                "ancho, alto, momento, tipo, alargamiento) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
                [(cursor.lastrowid, *astuple(e), *d) for e, d in zip(eventos, detalles)],
            )

    def listar_sesiones(self) -> pd.DataFrame:
        """Solo incluye sesiones con al menos un intervalo completo, la más reciente primero."""
        return pd.read_sql_query(
            "SELECT * FROM sesiones WHERE id IN (SELECT sesion_id FROM intervalos) ORDER BY id DESC",
            self.conexion,
        )

    def leer_intervalos(self, sesion_id: int) -> pd.DataFrame:
        return pd.read_sql_query(
            "SELECT * FROM intervalos WHERE sesion_id = ? ORDER BY id",
            self.conexion,
            params=(sesion_id,),
        )

    def leer_eventos(self, sesion_id: int) -> pd.DataFrame:
        return pd.read_sql_query(
            "SELECT e.* FROM eventos e JOIN intervalos i ON e.intervalo_id = i.id "
            "WHERE i.sesion_id = ? ORDER BY e.id",
            self.conexion,
            params=(sesion_id,),
        )

    # --- lecturas ambientales (BME280) ---

    def guardar_lectura_ambiental(
        self, lectura: LecturaAmbiental, fuente: str, momento: str | None = None
    ) -> None:
        with self.conexion:
            self.conexion.execute(
                "INSERT INTO lecturas_ambientales (momento, temperatura_c, presion_hpa, humedad_pct, fuente) "
                "VALUES (?, ?, ?, ?, ?)",
                (momento or ahora_utc(), *astuple(lectura), fuente),
            )

    def leer_lecturas_ambientales(self, desde: str | None = None, hasta: str | None = None) -> pd.DataFrame:
        consulta = "SELECT * FROM lecturas_ambientales"
        parametros: list = []
        if desde and hasta:
            consulta += " WHERE momento >= ? AND momento <= ?"
            parametros = [desde, hasta]
        lecturas = pd.read_sql_query(consulta + " ORDER BY momento", self.conexion, params=parametros)
        lecturas["momento"] = pd.to_datetime(lecturas["momento"], utc=True, format="ISO8601")
        return lecturas

    def cerrar(self) -> None:
        self.conexion.close()
