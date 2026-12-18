# Manual de usuario · SkyShower

**Proyecto ANDCORE · Grupo ORION X · Probabilidad y Estadística · Unifranz · Versión 1.0.0**

Esta guía explica cómo usar SkyShower para detectar partículas del espacio con un iPhone, cómo enviar
los datos a la Raspberry Pi y cómo interpretar los resultados. No hace falta saber física ni
programación para seguirla.

---

## Contenido

1. [¿Qué hace SkyShower?](#1-qué-hace-skyshower)
2. [Lo que necesitas](#2-lo-que-necesitas)
3. [Instalar la app CosmoPix](#3-instalar-la-app-cosmopix)
4. [Las pantallas de la app](#4-las-pantallas-de-la-app)
5. [Hacer una observación paso a paso](#5-hacer-una-observación-paso-a-paso)
6. [Ver los eventos detectados](#6-ver-los-eventos-detectados)
7. [Interpretar los números](#7-interpretar-los-números)
8. [Enviar los datos a la Raspberry Pi](#8-enviar-los-datos-a-la-raspberry-pi)
9. [Usar el dashboard de la estación](#9-usar-el-dashboard-de-la-estación)
10. [Exportar y revisar los datos](#10-exportar-y-revisar-los-datos)
11. [Ajustes](#11-ajustes)
12. [Problemas frecuentes](#12-problemas-frecuentes)
13. [Buenas prácticas](#13-buenas-prácticas)

---

## 1. ¿Qué hace SkyShower?

Los **rayos cósmicos** son partículas que llegan del espacio casi a la velocidad de la luz. Al chocar
con la atmósfera producen una lluvia de partículas, sobre todo **muones**, que llegan al suelo y
atraviesan todo, incluidos los celulares.

SkyShower aprovecha el sensor de la cámara del iPhone. Con la cámara **tapada** no entra luz, así que
si un píxel se enciende es porque algo lo atravesó. La app:

1. toma fotos oscuras continuamente;
2. busca destellos en cada foto;
3. los guarda como **eventos candidatos**;
4. calcula cuántos llegan por hora y si se comportan como rayos cósmicos.

> Un destello no siempre es un rayo cósmico: también puede ser ruido del sensor o radiactividad
> natural. Por eso la app habla de **candidatos** y usa estadística para analizarlos.

## 2. Lo que necesitas

| Elemento | Para qué sirve | ¿Obligatorio? |
|---|---|---|
| iPhone con iOS 26.5 o superior (probado en iPhone 15 Pro Max) | Es el detector | Sí |
| Cinta aislante negra | Tapar la cámara trasera | Sí |
| Cargador | Las sesiones largas gastan batería | Recomendado |
| Caja o lugar oscuro y estable | Evitar luz y movimiento | Recomendado |
| Raspberry Pi 4 en la misma red Wi-Fi | Recibir, verificar y analizar los datos | Opcional |
| Mac con Xcode | Instalar la app | Sí, para instalarla |

## 3. Instalar la app CosmoPix

CosmoPix no está en la App Store; se instala desde el código del repositorio:

1. Descarga o clona el repositorio en una Mac.
2. Abre `CosmoPix/CosmoPix.xcodeproj` con **Xcode**.
3. Conecta el iPhone por cable y elígelo como destino.
4. En **Signing & Capabilities**, elige tu equipo de desarrollo (tu Apple ID).
5. Presiona **Run** (▶). La primera vez, en el iPhone ve a **Ajustes → General → VPN y gestión de
   dispositivos** y confía en tu certificado de desarrollador.
6. Abre CosmoPix y **permite el acceso a la cámara** cuando lo pida.

## 4. Las pantallas de la app

La app tiene cinco pestañas abajo y una pantalla de **Ajustes** (botón ⚙️ en Inicio).

| Pestaña | Qué muestra |
|---|---|
| ✨ **Inicio** | Animación de una lluvia de partículas, los números principales, el mejor evento detectado, qué es un rayo cósmico, cómo funciona el experimento y las redes científicas LAGO y CREDO |
| 📡 **Observar** | El botón para empezar, la duración de la sesión, el sensor en vivo y el estado del envío a la Raspberry Pi |
| ⚡ **Eventos** | La galería de destellos detectados, con filtros por tipo |
| 📊 **Números** | La tasa por hora, la predicción, las pruebas estadísticas y la comparación entre sesiones |
| 🕐 **Historial** | Todas las sesiones guardadas, con su detalle y la opción de exportar los datos |

La app tiene dos modos (se cambia en Ajustes):

- **Modo sencillo** (por defecto): muestra solo lo esencial, pensado para el público general.
- **Modo científico**: muestra además los parámetros de la cámara, las pruebas estadísticas completas
  y los valores de cada frame.

## 5. Hacer una observación paso a paso

1. **Tapa la cámara trasera** con dos o tres capas de cinta aislante negra. No debe pasar nada de luz.
2. **Conecta el iPhone al cargador.**
3. Abre CosmoPix y ve a la pestaña **Observar**.
4. Elige la **duración**: 15 min, 1 hora, 3 horas o **Sin límite**. Para obtener buenos resultados,
   deja el teléfono **toda la noche** con *Sin límite*.
5. Toca **Empezar a observar**.
6. **Pon el iPhone boca abajo** sobre una superficie estable, lejos de la luz y del calor.
7. **No salgas de la app.** iOS apaga la cámara si la app pasa a segundo plano. La pantalla se queda
   encendida sola mientras observa.
8. Mientras observa verás el mensaje *Observando: N destello(s) hasta ahora* y una vista en vivo del
   sensor.
9. Para terminar, toca **Detener**. Si elegiste una duración, la sesión se detiene sola.

> **Señal de alerta:** si aparece *«Parece que entra luz: revisa que la cámara esté bien tapada»*,
> refuerza la cinta. Los frames con luz no se analizan.

## 6. Ver los eventos detectados

En la pestaña **Eventos**:

- Cada destello aparece como una miniatura con colores de calor: los píxeles más brillantes se ven
  amarillos y blancos.
- Puedes filtrar entre **trazas** (destellos alargados) y **destellos** (puntos).
- Al tocar un evento se abre el **detalle**: el recorte ampliado píxel a píxel, su explicación y el
  frame completo con zoom para ver dónde cayó en el sensor.

| Tipo | Cómo se ve | Qué significa |
|---|---|---|
| **Puntual** | Un punto pequeño | La partícula atravesó el sensor casi de frente |
| **Traza** | Una línea alargada | La partícula cruzó el sensor en ángulo; es el tipo de evento más convincente |

En modo científico se pueden mostrar también los **píxeles calientes descartados**, que son defectos
del sensor que brillan siempre en el mismo lugar y no se cuentan.

## 7. Interpretar los números

La pestaña **Números** muestra los resultados de la sesión. Esto es lo que significa cada uno, con
los valores reales de la sesión de toda la noche del 10 de diciembre:

| Dato | Ejemplo | Cómo leerlo |
|---|---|---|
| **Tasa** | 7.6 por hora | En promedio, el sensor registra unas 7.6 partículas por hora |
| **IC 95 %** | 5.5 – 10.2 por hora | Con 95 % de confianza, la tasa real está en ese rango. Entre más horas observes, más estrecho será |
| **Error** | ± 15 % | Cuánto puede variar la tasa por azar. Baja si observas más tiempo |
| **Predicción** | 87.5 % | Probabilidad de ver 5 o más destellos en la próxima hora |
| **¿Es Poisson?** | p = 0.35 | Si p es mayor que 0.05, los destellos llegan **al azar y a ritmo constante**, como se espera de los rayos cósmicos |
| **Comparación entre sesiones** | p = 0.79 | Si p es mayor que 0.05, las sesiones tienen **la misma tasa**: el resultado se repite |

La **calculadora de proyecciones** permite elegir un tiempo y un número de destellos, y la app
calcula la probabilidad con la distribución de Poisson.

> **Regla práctica:** necesitas al menos **1 hora** de observación para tener una tasa con sentido, y
> unas **5 horas** para que las pruebas estadísticas sean confiables.

## 8. Enviar los datos a la Raspberry Pi

La app puede enviar cada sesión por Wi-Fi a la Raspberry Pi, que la guarda y la verifica con otro
método (OpenCV).

**En la Raspberry Pi** (una sola vez por sesión de trabajo):

```bash
cd ~/ANDCORE/repo/CosmoPix/raspberry
python3 cosmopix_receiver.py          # escucha en el puerto 8000
hostname -I                           # muestra la IP que hay que escribir en la app
```

**En el iPhone:**

1. Inicio → ⚙️ **Ajustes** → activa **Enviar datos a la Raspberry Pi**.
2. Escribe la **IP de la Pi** (por ejemplo, `192.168.1.50`).
3. Toca **Probar conexión**: debe aparecer un ✅ verde.
4. Toca **Listo**.

Desde ese momento, la app envía **cada minuto** los archivos nuevos, también mientras observa. En la
pestaña Observar verás *Enviando datos: N de M archivos* o *Al día*. Los datos **siguen guardados en
el iPhone** aunque se envíen.

## 9. Usar el dashboard de la estación

En la Raspberry Pi, con los datos ya recibidos:

```bash
cd ~/ANDCORE/repo/RaspberryPi
source .venv/bin/activate
python main.py importar ~/cosmopix_data --intervalo 300     # divide en intervalos de 5 min
python main.py verificar-opencv ~/cosmopix_data/<sesión>     # segunda verificación
python main.py kp                                            # índice geomagnético
python main.py analizar -k 5                                 # resumen en la terminal
streamlit run dashboard/app.py --server.address 0.0.0.0      # panel web
```

Abre el panel desde cualquier equipo de la misma red en `http://<IP de la Pi>:8501`. Muestra:

- los eventos por intervalo y la lista de candidatos;
- la predicción para la próxima hora;
- la prueba de Poisson (observado frente a esperado);
- la validación 70/30 del modelo;
- el ambiente (BME280) y la regresión, cuando el sensor está conectado;
- el índice geomagnético Kp como contexto.

## 10. Exportar y revisar los datos

Cada sesión se guarda en el iPhone en **Archivos → En mi iPhone → CosmoPix → Sessions**, en una
carpeta con la fecha y la hora, por ejemplo `2026-12-10_03-10-51`. También se puede copiar desde
Finder con el iPhone conectado.

| Archivo | Contenido |
|---|---|
| `session.json` | Datos generales de la sesión |
| `frames.csv` | Una fila por foto: tiempo, exposición, brillo |
| `events.csv` | Una fila por destello: posición, tamaño, brillo, tipo |
| `events/*.png` | Recorte de cada destello |
| `frames/*.png` | Algunas fotos completas, sin pérdida |

Desde **Historial → una sesión → Exportar frames.csv** se puede compartir el archivo directamente.
El significado de cada columna está en el [README de los datos](../datasets/README.md).

## 11. Ajustes

| Ajuste | Qué hace | Recomendación |
|---|---|---|
| Modo científico | Muestra todos los datos técnicos | Desactivado para el público, activado para analizar |
| Enviar datos a la Raspberry Pi | Activa el envío automático por Wi-Fi | Activado si tienes la Pi |
| Umbral absoluto *(modo científico)* | Brillo mínimo de un destello (de 15 a 120) | **30**, calibrado con datos reales |
| Umbral k·σ *(modo científico)* | Cuántas desviaciones estándar sobre el fondo | **5 σ** |
| Agrupación mínima *(modo científico)* | Píxeles mínimos por destello | **1** |
| Guardar frame de cada candidato | Guarda la foto completa de cada destello | Activado |

> Cambiar los umbrales cambia lo que se cuenta como destello. Para comparar sesiones entre sí,
> usa siempre los mismos valores.

## 12. Problemas frecuentes

| Problema | Causa probable | Solución |
|---|---|---|
| «Parece que entra luz» | La cinta deja pasar luz | Agrega capas de cinta o pon el teléfono en una caja |
| La sesión se detuvo sola | Saliste de la app, entró una llamada con pantalla completa o iOS interrumpió la cámara | Vuelve a empezar y no salgas de la app |
| Muchos píxeles calientes | El teléfono está caliente | Retira la funda y aléjalo de fuentes de calor |
| 0 destellos en pocos minutos | Es normal: llegan unos 7 por hora | Observa al menos 1 hora |
| «Probar conexión» falla | La Pi está apagada, el receptor no corre o la IP es otra | Revisa `cosmopix_receiver.py` y la IP con `hostname -I`; ambos deben estar en la misma red Wi-Fi |
| «Necesitamos la cámara» | Se negó el permiso | Toca **Abrir Ajustes para permitir la cámara** |
| «La exposición real no coincide» | La cámara no aplicó el modo manual | Detén y vuelve a empezar la sesión |

## 13. Buenas prácticas

- Observa **de noche** y **toda la noche**: más horas significan menos error.
- Mantén siempre la **misma posición** del teléfono (boca abajo) y los **mismos ajustes**.
- Anota dónde y cómo observaste: lugar, altura, si había blindaje.
- No borres las sesiones del iPhone hasta confirmar que llegaron a la Raspberry Pi.
- Recuerda que los resultados son **candidatos**: la radiactividad natural también produce destellos.

---

*Manual técnico:* [MANUAL_TECNICO.md](MANUAL_TECNICO.md) · *Validación estadística:*
[VALIDACION_ESTADISTICA.md](VALIDACION_ESTADISTICA.md)
