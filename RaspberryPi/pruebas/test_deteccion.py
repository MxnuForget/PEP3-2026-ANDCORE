import unittest

import numpy as np

from captura.fuentes import CamaraSimulada
from configuracion import ParametrosDeteccion
from procesamiento.deteccion import (
    LenteDestapadoError,
    construir_referencia_oscura,
    detectar_eventos,
)


class PruebasDeteccion(unittest.TestCase):
    def setUp(self):
        self.parametros = ParametrosDeteccion()
        self.camara = CamaraSimulada()
        self.referencia = construir_referencia_oscura(
            [self.camara.leer(con_particulas=False) for _ in range(50)], self.parametros
        )

    def test_ignora_ruido_y_pixeles_calientes(self):
        for _ in range(100):
            fotograma = self.camara.leer(con_particulas=False)
            self.assertEqual(detectar_eventos(fotograma, self.referencia, self.parametros), [])

    def test_detecta_una_traza(self):
        fotograma = self.camara.leer(con_particulas=False)
        fotograma[100, 100:104] = 200
        eventos = detectar_eventos(fotograma, self.referencia, self.parametros)
        self.assertEqual(len(eventos), 1)
        self.assertEqual(eventos[0].pixeles, 4)

    def test_rechaza_fotograma_con_fuga_de_luz(self):
        saturado = np.full((240, 320), 255, dtype=np.uint8)
        self.assertIsNone(detectar_eventos(saturado, self.referencia, self.parametros))

    def test_rechaza_calibracion_con_lente_destapado(self):
        iluminados = [np.full((240, 320), 120, dtype=np.uint8)] * 10
        with self.assertRaises(LenteDestapadoError):
            construir_referencia_oscura(iluminados, self.parametros)

    def test_conteo_cercano_a_trazas_inyectadas(self):
        detectados = sum(
            len(detectar_eventos(self.camara.leer(), self.referencia, self.parametros))
            for _ in range(2000)
        )
        self.assertAlmostEqual(detectados / self.camara.eventos_inyectados, 1.0, delta=0.05)


if __name__ == "__main__":
    unittest.main()
