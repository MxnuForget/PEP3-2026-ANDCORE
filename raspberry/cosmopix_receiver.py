#!/usr/bin/env python3
"""
cosmopix_receiver.py — Receptor de datos de CosmoPix en la Raspberry Pi (proyecto ANDCORE).

La app CosmoPix del iPhone envía cada minuto, por Wi-Fi, los archivos nuevos de
cada sesión:

    GET  /status                         -> responde "ok" (la app lo usa para saber si la Pi está)
    PUT  /upload/<sesión>/<archivo>      -> guarda el archivo en DATA_DIR/<sesión>/<archivo>

Los archivos quedan con la misma estructura que en el iPhone:

    ~/cosmopix_data/2026-12-10_00-30-00/
        session.json  frames.csv  events.csv  frames/*.png  events/*.png

Uso (solo Python 3, sin instalar nada):

    python3 cosmopix_receiver.py                 # puerto 8000, carpeta ~/cosmopix_data
    python3 cosmopix_receiver.py --port 8000 --dir /media/usb/cosmopix

Para saber la IP que hay que escribir en la app:  hostname -I
"""

import argparse
import datetime
import os
import sys
import tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import unquote

MAX_FILE_BYTES = 200 * 1024 * 1024  # 200 MB por archivo, de sobra para un CSV o PNG
ALLOWED_SUFFIXES = {".json", ".csv", ".png"}


def log(message: str) -> None:
    now = datetime.datetime.now().strftime("%H:%M:%S")
    print(f"[{now}] {message}", flush=True)


class Receiver(BaseHTTPRequestHandler):
    data_dir: Path = Path.home() / "cosmopix_data"
    files_received = 0

    def log_message(self, fmt, *args):  # silencia el log por petición de http.server
        pass

    def _reply(self, code: int, text: str) -> None:
        body = (text + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _target(self) -> Path | None:
        """Ruta destino segura: solo dentro de data_dir y con extensiones permitidas."""
        if not self.path.startswith("/upload/"):
            return None
        relative = unquote(self.path[len("/upload/"):].split("?", 1)[0])
        parts = [p for p in relative.split("/") if p]
        if len(parts) < 2 or any(p in (".", "..") or p.startswith(".") for p in parts):
            return None
        target = (self.data_dir / Path(*parts)).resolve()
        if self.data_dir.resolve() not in target.parents:
            return None
        if target.suffix.lower() not in ALLOWED_SUFFIXES:
            return None
        return target

    def do_GET(self):
        if self.path.rstrip("/") == "/status":
            self._reply(200, "ok")
        else:
            self._reply(404, "no encontrado")

    def do_PUT(self):
        target = self._target()
        if target is None:
            self._reply(400, "ruta no permitida")
            return
        try:
            length = int(self.headers.get("Content-Length", "-1"))
        except ValueError:
            length = -1
        if length < 0 or length > MAX_FILE_BYTES:
            self._reply(411, "falta Content-Length o el archivo es demasiado grande")
            return

        target.parent.mkdir(parents=True, exist_ok=True)
        # Se escribe en un temporal y se renombra: nunca queda un archivo a medias.
        fd, tmp = tempfile.mkstemp(dir=target.parent, prefix=".part-")
        try:
            remaining = length
            with os.fdopen(fd, "wb") as out:
                while remaining > 0:
                    chunk = self.rfile.read(min(1 << 20, remaining))
                    if not chunk:
                        raise ConnectionError("conexión cortada")
                    out.write(chunk)
                    remaining -= len(chunk)
            os.replace(tmp, target)
        except Exception as error:  # noqa: BLE001
            if os.path.exists(tmp):
                os.remove(tmp)
            log(f"error al recibir {target.name}: {error}")
            self._reply(500, "error al guardar")
            return

        Receiver.files_received += 1
        rel = target.relative_to(self.data_dir.resolve())
        if target.suffix != ".png" or Receiver.files_received % 50 == 0:
            log(f"recibido {rel} ({length / 1024:.1f} KB) · total {Receiver.files_received} archivos")
        self._reply(200, "ok")


def main() -> int:
    parser = argparse.ArgumentParser(description="Receptor de datos de CosmoPix")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--dir", default=str(Path.home() / "cosmopix_data"))
    args = parser.parse_args()

    Receiver.data_dir = Path(args.dir).expanduser()
    Receiver.data_dir.mkdir(parents=True, exist_ok=True)
    server = ThreadingHTTPServer(("0.0.0.0", args.port), Receiver)
    log(f"CosmoPix receptor escuchando en el puerto {args.port}")
    log(f"guardando en {Receiver.data_dir}")
    log("en la app: Ajustes → Raspberry Pi → escribe la IP que muestra `hostname -I`")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        log("detenido")
    return 0


if __name__ == "__main__":
    sys.exit(main())
