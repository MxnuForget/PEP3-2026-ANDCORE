import cv2
import numpy as np


class CamaraError(Exception):
    pass


class CamaraSimulada:
    """Genera fotogramas oscuros con ruido, píxeles calientes y trazas de tasa conocida."""

    nombre = "simulada"

    def __init__(
        self,
        eventos_por_fotograma: float = 0.08,
        ancho: int = 320,
        alto: int = 240,
        pixeles_calientes: int = 15,
        semilla: int = 2026,
    ):
        self.eventos_por_fotograma = eventos_por_fotograma
        self.forma = (alto, ancho)
        self.generador = np.random.default_rng(semilla)
        self.filas_calientes = self.generador.integers(0, alto, pixeles_calientes)
        self.columnas_calientes = self.generador.integers(0, ancho, pixeles_calientes)
        self.eventos_inyectados = 0

    def leer(self, con_particulas: bool = True) -> np.ndarray:
        ruido = self.generador.normal(8, 3, self.forma)
        fotograma = np.clip(ruido, 0, 255).astype(np.uint8)
        fotograma[self.filas_calientes, self.columnas_calientes] = 180
        if con_particulas:
            for _ in range(self.generador.poisson(self.eventos_por_fotograma)):
                self._dibujar_traza(fotograma)
        return fotograma

    def _dibujar_traza(self, fotograma: np.ndarray) -> None:
        alto, ancho = self.forma
        inicio_x = int(self.generador.integers(5, ancho - 10))
        inicio_y = int(self.generador.integers(5, alto - 10))
        desplazamiento_x, desplazamiento_y = self.generador.integers(1, 5, 2)
        fin = (inicio_x + int(desplazamiento_x), inicio_y + int(desplazamiento_y))
        cv2.line(fotograma, (inicio_x, inicio_y), fin, color=200, thickness=1)
        self.eventos_inyectados += 1

    def cerrar(self) -> None:
        pass


class CamaraOpenCV:
    """Webcam USB. Un módulo CSI requiere una fuente distinta basada en picamera2."""

    nombre = "webcam"

    def __init__(self, indice: int = 0):
        self.captura = cv2.VideoCapture(indice)
        if not self.captura.isOpened():
            raise CamaraError(f"No se pudo abrir la cámara con índice {indice}.")

    def leer(self, con_particulas: bool = True) -> np.ndarray:
        lectura_correcta, fotograma = self.captura.read()
        if not lectura_correcta:
            raise CamaraError("La cámara dejó de entregar fotogramas.")
        return cv2.cvtColor(fotograma, cv2.COLOR_BGR2GRAY)

    def cerrar(self) -> None:
        self.captura.release()
