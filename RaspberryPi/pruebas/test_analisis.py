import math
import unittest

import numpy as np

from estadistica import analisis


class PruebasAnalisis(unittest.TestCase):
    def setUp(self):
        self.conteos_poisson = np.random.default_rng(7).poisson(4.8, 500)

    def test_probabilidad_coincide_con_la_formula(self):
        tasa = 3.0
        esperada = 1 - sum(math.exp(-tasa) * tasa**i / math.factorial(i) for i in range(5))
        self.assertAlmostEqual(analisis.probabilidad_al_menos(5, tasa), esperada)

    def test_probabilidad_de_al_menos_cero_es_uno(self):
        self.assertEqual(analisis.probabilidad_al_menos(0, 3.0), 1.0)

    def test_intervalo_contiene_la_media(self):
        inferior, superior = analisis.intervalo_confianza_tasa(self.conteos_poisson)
        self.assertLess(inferior, self.conteos_poisson.mean())
        self.assertGreater(superior, self.conteos_poisson.mean())

    def test_chi_cuadrado_conserva_los_totales(self):
        prueba = analisis.prueba_chi_cuadrado(self.conteos_poisson)
        self.assertAlmostEqual(prueba.observadas.sum(), 500)
        self.assertAlmostEqual(prueba.esperadas.sum(), 500)
        self.assertTrue((prueba.esperadas >= 5).all())

    def test_chi_cuadrado_rechaza_datos_que_no_son_poisson(self):
        conteos_bimodales = np.array([0] * 250 + [10] * 250)
        self.assertLess(analisis.prueba_chi_cuadrado(conteos_bimodales).valor_p, 0.001)

    def test_validacion_divide_setenta_treinta(self):
        validacion = analisis.validar_modelo(self.conteos_poisson, k=5)
        self.assertEqual(validacion.intervalos_entrenamiento, 350)
        self.assertEqual(validacion.intervalos_prueba, 150)

    def test_exige_datos_suficientes(self):
        with self.assertRaises(analisis.DatosInsuficientesError):
            analisis.resumir([1, 2, 3])


if __name__ == "__main__":
    unittest.main()
