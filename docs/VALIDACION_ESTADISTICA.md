# Validación estadística de la solución · SkyShower

**Proyecto ANDCORE · Grupo ORION X · Probabilidad y Estadística · Unifranz · Versión 1.0.0**

Este documento presenta los datos utilizados, las pruebas realizadas, los resultados obtenidos, los
supuestos y las limitaciones del análisis, y muestra por qué los métodos aplicados son pertinentes.
Todos los números se pueden reproducir con
[`datasets/validacion/reproducir_validacion.py`](../datasets/validacion/reproducir_validacion.py),
que usa el mismo código de la estación Raspberry Pi. Sus resultados completos están en
[`resultados.json`](../datasets/validacion/resultados.json).

---

## 1. Pregunta de investigación

¿Los destellos que registra el sensor tapado de un iPhone se comportan como se espera de los rayos
cósmicos, es decir, **llegan al azar, de forma independiente y a una tasa constante y reproducible**?
Y, si es así, ¿cuál es esa tasa y con qué precisión la podemos estimar?

## 2. Datos utilizados

| Sesión | Fecha y hora (Bolivia) | Frames analizados | Exposición efectiva T | Eventos k | Trazas |
|---|---|---|---|---|---|
| `2026-12-03_00-01-27` | 3 dic, 00:01 a 01:03 | 7 377 | 1.025 h | 7 | 2 |
| `2026-12-10_03-10-51` | 10 dic, 03:10 a 08:58 | 41 711 | **5.793 h** | **44** | 6 |
| `2026-12-10_10-13-01` | 10 dic, 10:13 a 11:41 | 10 644 | 1.478 h | 10 | 1 |
| **Total** | | **59 732** | **8.30 h** | **61** | 9 |

- **Instrumento:** iPhone 15 Pro Max, cámara trasera tapada, exposición 0.5 s, ISO 12 320,
  4032 × 3024 px, en Cochabamba (≈ 2 560 m s. n. m.).
- **Variable:** X = número de eventos candidatos en un intervalo de **5 minutos**. Es una variable
  aleatoria discreta.
- **Unidad de tiempo:** la exposición efectiva (frames analizados × 0.5 s).
- **Exclusiones:** se descartan los destellos sobre **píxeles calientes** (28 371 en la noche) y los
  intervalos incompletos (uno al final de cada sesión). En la sesión de la mañana, un evento cayó a
  los 4 s, en un intervalo incompleto: por eso el análisis por intervalos usa **9 eventos en
  1.416 h**.
- **Población de intervalos:** 12 (3 dic) + 69 (noche) + 17 (mañana) = 98 intervalos completos, en
  [`intervalos_5min.csv`](../datasets/validacion/intervalos_5min.csv).

La sesión principal del análisis es la de **toda la noche**: es la más larga y la única con suficientes
eventos para todas las pruebas.

## 3. Pertinencia del método: ¿por qué Poisson?

La distribución de Poisson modela el número de eventos en un intervalo cuando se cumplen tres
condiciones. Las tres son razonables para este fenómeno y, además, **se comprueban con los datos**:

| Condición | Justificación física | Comprobación con los datos |
|---|---|---|
| **Eventos raros** | El sensor mide menos de 1 cm²; en 5 min casi siempre hay 0 o 1 evento | 62 de 69 intervalos tienen 0 o 1 evento |
| **Independencia** | La llegada de un muón no influye en la del siguiente | Prueba de dispersión (sección 5.4): no hay agrupamiento |
| **Tasa constante** | El flujo de rayos cósmicos es estable en horas | Conteos por hora y homogeneidad entre sesiones (secciones 5.5 y 5.6) |

**¿Por qué no otras distribuciones?** La **binomial** necesita un número fijo de intentos *n*, y aquí
no existe: Poisson es su límite cuando *n* es enorme y *p* muy pequeña. La **normal** es continua y
simétrica, mientras que nuestros conteos son enteros pequeños con una distribución asimétrica.

**¿Por qué intervalos de 5 minutos?** Es el equilibrio que permite la prueba χ²: con intervalos de
1 minuto casi todos tendrían 0 y no se podrían formar clases con frecuencia esperada ≥ 5; con
intervalos de 1 hora solo habría 5 intervalos.

## 4. Estadística descriptiva (sesión de toda la noche)

| Medida | Valor |
|---|---|
| Intervalos completos (n) | 69 |
| Eventos en esos intervalos | 44 |
| Media por intervalo (x̄) | 0.638 |
| Varianza muestral (s²) | 0.705 |
| s² / x̄ | 1.106 |

| Eventos en 5 min | 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| Intervalos observados | 36 | 26 | 4 | 2 | 1 |

## 5. Pruebas realizadas y resultados

Nivel de significancia en todas las pruebas: **α = 0.05**.

### 5.1 Estimación de la tasa

```text
λ̂ = k / T = 44 / 5.793 h = 7.60 eventos por hora
σ(λ̂) = √k / T = 6.63 / 5.793 = 1.15 por hora
Error relativo = 1 / √k = 1 / √44 = 15 %
```

### 5.2 Intervalo de confianza del 95 %

| Método | Cálculo | Resultado |
|---|---|---|
| Aproximación normal | 7.60 ± 1.96 × 1.15 | [5.35 ; 9.84] por hora |
| **Exacto de Garwood** | ½·χ²(0.025; 88) / T y ½·χ²(0.975; 90) / T | **[5.52 ; 10.20] por hora** |

Los dos métodos coinciden en lo esencial. Se prefiere el de Garwood porque con pocos eventos Poisson es
asimétrica: el intervalo exacto sube más de lo que baja.

**Interpretación:** si repitiéramos el experimento muchas veces, el 95 % de los intervalos calculados
así contendría la tasa real.

### 5.3 Prueba χ² de bondad de ajuste

- **H₀:** el número de eventos por intervalo sigue una distribución de Poisson.
- **H₁:** no la sigue.

| Clase | Observado O | Esperado E = 69 · P(X = k \| μ = 0.638) | (O − E)² / E |
|---|---|---|---|
| 0 | 36 | 36.47 | 0.006 |
| 1 | 26 | 23.25 | 0.324 |
| 2 o más | 7 | 9.28 | 0.559 |
| **Total** | 69 | 69 | **χ² = 0.889** |

```text
gl = 3 clases − 1 − 1 parámetro estimado = 1        valor crítico χ²(0.05; 1) = 3.84
0.889 < 3.84   →   no se rechaza H₀           p = 0.346
```

Las clases 2, 3 y 4 se agrupan en «2 o más» porque la prueba exige frecuencias esperadas ≥ 5.

### 5.4 Prueba de dispersión (independencia)

En Poisson la varianza es igual a la media. Si los eventos llegaran en grupos (dependencia), la
varianza sería mayor; si llegaran demasiado regulares, sería menor.

```text
D = (n − 1) · s² / x̄ = 68 × 1.106 = 75.18        D ~ χ²(68)
Zona de aceptación (dos colas, 5 %): [47.1 ; 92.7]
75.18 está dentro   →   compatible con Poisson    p = 0.514
```

| Sesión | n | s² / x̄ | D | Zona de aceptación | p |
|---|---|---|---|---|---|
| 3 dic | 12 | 1.273 | 14.00 | [3.8 ; 21.9] | 0.466 |
| 10 dic, noche | 69 | 1.106 | 75.18 | [47.1 ; 92.7] | **0.514** |
| 10 dic, mañana | 17 | 0.736 | 11.78 | [6.9 ; 28.8] | 0.482 |

Las tres sesiones pasan la prueba por separado.

### 5.5 Estabilidad durante la noche

| Hora de la sesión | 1ª | 2ª | 3ª | 4ª | 5ª |
|---|---|---|---|---|---|
| Eventos | 3 | 10 | 9 | 9 | 8 |

La razón varianza / media de estos conteos por hora es 0.99 (p = 0.83): la tasa no cambió de forma
significativa durante la noche. El fondo del sensor tampoco: la luminancia media pasó de 0.208 a
0.215 / 255 entre la primera y la última hora, así que el calentamiento no explica los eventos.

### 5.6 Homogeneidad entre sesiones (reproducibilidad)

- **H₀:** las sesiones tienen la misma tasa.

| Comparación | Observados | Esperados | χ² | gl | p | Tasa combinada (IC 95 %) |
|---|---|---|---|---|---|---|
| 3 dic frente a la noche | 7 · 44 | 7.67 · 43.33 | 0.068 | 1 | **0.794** | 7.48 / h (5.57 – 9.84) |
| Noche frente a la mañana | 44 · 9 | 42.59 · 10.41 | 0.238 | 1 | **0.626** | 7.35 / h (5.51 – 9.62) |
| **Las tres sesiones** | 7 · 44 · 9 | 7.47 · 42.21 · 10.32 | 0.274 | 2 | **0.872** | **7.29 / h (5.56 – 9.38)** |

En ninguna comparación se rechaza H₀: **el resultado se repite** en días y horas distintos, de noche y
de día.

### 5.7 Predicción

Con λ̂ = 7.60 por hora:

```text
P(X ≥ 5 en 1 hora) = 1 − Σ_{i=0}^{4} e^(−7.6) · 7.6^i / i! = 1 − 0.1253 = 87.5 %
P(al menos 1 en 10 min) = 1 − e^(−7.6/6) = 1 − 0.282 = 71.8 %
```

### 5.8 Verificación independiente de los datos

Antes de confiar en la estadística hay que confiar en los datos. Cada evento de la app se volvió a
buscar con un algoritmo distinto (OpenCV, en la Raspberry Pi) sobre los PNG sin pérdida:

| Sesión | Eventos de la app | Confirmados por OpenCV |
|---|---|---|
| 3 dic | 7 | **7** |
| 10 dic, noche | 44 | **44** |
| 10 dic, mañana | 9 | **9** |
| **Total** | **60** | **60 (100 %)** |

Además, el software estadístico de la app se comparó con SciPy (coincidencia hasta ~10⁻¹²) y detectó
30 / 30 eventos sintéticos inyectados en frames reales, sin falsos positivos.

## 6. Resumen de resultados

| Pregunta | Prueba | Resultado | Conclusión |
|---|---|---|---|
| ¿Cuál es la tasa? | λ̂ = k / T | **7.6 / h** | — |
| ¿Con qué precisión? | IC exacto de Garwood | **5.5 – 10.2 / h**, ± 15 % | — |
| ¿Siguen Poisson? | χ² de bondad de ajuste | χ² = 0.889, **p = 0.35** | Sí, son compatibles |
| ¿Son independientes? | Índice de dispersión | D = 75.2, **p = 0.51** | Sí, sin agrupamiento |
| ¿La tasa es constante? | Conteos por hora | s² / x̄ = 0.99, p = 0.83 | Sí |
| ¿Se repite? | Homogeneidad de 3 sesiones | χ² = 0.274, **p = 0.87** | Sí, la misma tasa |
| ¿Los eventos son reales? | Verificación con OpenCV | **60 / 60** | El detector es consistente |

## 7. Supuestos

1. Los eventos de distintos intervalos son independientes. *Respaldado por la prueba de dispersión.*
2. La tasa es constante durante cada sesión. *Respaldado por los conteos por hora.*
3. La eficiencia del detector es la misma en todas las sesiones: se usaron los mismos parámetros, la
   misma posición del teléfono y el mismo umbral.
4. Los píxeles calientes se identifican correctamente y su exclusión no elimina eventos reales.
5. El tiempo que cuenta es la exposición efectiva; los frames no analizados no aportan tiempo ni
   eventos.
6. Los frames con candidatos se guardan siempre, así que la verificación con OpenCV cubre todos los
   eventos de la app.

## 8. Limitaciones

| Limitación | Efecto | Cómo se manejó o se manejará |
|---|---|---|
| **Pocos eventos** (k = 44 en la noche) | Error estadístico de ± 15 % | Baja como 1/√k: con 24 h de datos sería ≈ ± 7.5 % |
| **Radiactividad natural** (radón, potasio-40) | También produce eventos al azar, con distribución de Poisson | Se reportan *candidatos*; pasar Poisson es **necesario, pero no suficiente** para afirmar que son muones. Próximo paso: mediciones con y sin blindaje |
| **Procesamiento de iOS** (ISP) | Puede borrar destellos débiles o crear artefactos | Doble verificación con OpenCV; el RAW queda como mejora futura |
| **Ruido térmico** | Podría crear falsos eventos | Fondo vigilado: casi sin cambio en 6 h; tasa estable |
| **Potencia de las pruebas** | Con pocos datos, una prueba que no rechaza H₀ no *demuestra* H₀ | Se combinan cuatro pruebas distintas y tres sesiones |
| **Eventos cercanos** | En dos frames aparecieron dos candidatos a la vez | Se cuentan por separado; pueden ser una misma partícula o una pequeña lluvia |
| **Sin variables ambientales** | No se pudo hacer la regresión con presión y temperatura | El código del BME280 está listo; falta soldar el sensor |
| **Un solo lugar y un solo teléfono** | No se puede comparar altura ni modelos | Fase 2: red de teléfonos y Chacaltaya (5 270 m) |

## 9. Conclusiones

1. Los destellos que registra el sensor tapado del iPhone **siguen una distribución de Poisson**
   (χ² p = 0.35), **son independientes** (dispersión p = 0.51) y **llegan a una tasa constante**
   durante la noche.
2. La tasa es **7.6 eventos por hora** (IC 95 %: 5.5 – 10.2) en la sesión principal y **7.3 por hora**
   (IC 95 %: 5.6 – 9.4) con las tres sesiones juntas, que son **homogéneas entre sí** (p = 0.87).
3. Dos detectores independientes, el de la app y el de OpenCV, coinciden en **60 de 60** eventos.
4. Este comportamiento es **el esperado para los rayos cósmicos**, pero también es compatible con la
   radiactividad natural. Por eso los resultados se presentan como **eventos candidatos**, y la
   siguiente etapa es separar ambas fuentes con blindaje.
5. Los métodos aplicados son pertinentes: el fenómeno cumple las condiciones de Poisson, las pruebas
   se eligieron para comprobar cada una de ellas y los resultados se pueden reproducir desde los datos
   publicados.

## 10. Evidencias

- Datos: [`datasets/sesiones/`](../datasets/sesiones/)
- Script de reproducción y salida: [`datasets/validacion/`](../datasets/validacion/)
- Imagen de las trazas de la noche: [`resultados_noche_2026-12-10.png`](../CosmoPix/docs/resultados_noche_2026-12-10.png)
- Detalle por evento: [README de CosmoPix](../CosmoPix/README.md)
- Verificación con OpenCV: [README de la Raspberry Pi](../RaspberryPi/README.md)
- Presentación y guion de la defensa: [`CosmoPix/docs/defensa/`](../CosmoPix/docs/defensa/)
