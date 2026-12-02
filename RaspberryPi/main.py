"""ANDCORE: estación de detección y análisis estadístico de eventos (Raspberry Pi + iPhone).

Fuentes de imagen:
- iPhone 15 Pro Max con la app CosmoPix (datos REALES): `importar`.
- Cámara simulada (solo demostración): `capturar --camara simulada`.
- Webcam USB (no probada con hardware): `capturar --camara webcam`.

Ambiente: sensor BME280 en la Raspberry Pi (`sensor`, `registrar-ambiente`).
"""

import argparse
import sys
import time
from pathlib import Path

from captura import cosmopix
from captura.fuentes import CamaraError, CamaraOpenCV, CamaraSimulada
from captura.sensores import SensorBME280, SensorError, SensorSimulado
from captura.sesion import CapturaInvalidaError, ejecutar_captura
from configuracion import CARPETA_KP, RUTA_BASE_DATOS, ParametrosDeteccion
from datos import kp as indice_kp
from datos.almacenamiento import RepositorioCapturas
from estadistica import analisis
from procesamiento.deteccion import LenteDestapadoError

SEGUNDOS_SIMULADOS_POR_FOTOGRAMA = 1.0


def direccion_i2c(texto: str) -> int:
    return int(texto, 16)


def crear_argumentos() -> argparse.Namespace:
    analizador = argparse.ArgumentParser(description="ANDCORE: detección y análisis de eventos")
    comandos = analizador.add_subparsers(dest="comando", required=True)

    importar = comandos.add_parser("importar", help="importa sesiones reales de CosmoPix (iPhone)")
    importar.add_argument("carpeta", type=Path, help="carpeta de una sesión o carpeta Sessions completa")
    importar.add_argument("--intervalo", type=float, default=300, help="segundos por intervalo de conteo")
    importar.add_argument("--reemplazar", action="store_true", help="vuelve a importar si ya existe")

    verificar = comandos.add_parser("verificar-opencv", help="reprocesa los PNG reales con OpenCV")
    verificar.add_argument("carpeta", type=Path)
    verificar.add_argument("--umbral", type=int, default=30)

    registrar = comandos.add_parser("registrar-ambiente", help="registra el BME280 de forma continua")
    registrar.add_argument("--cada", type=float, default=30, help="segundos entre lecturas")
    registrar.add_argument("--sensor", choices=["bme280", "simulado"], default="bme280")
    registrar.add_argument("--direccion-bme280", type=direccion_i2c, default=0x76)
    registrar.add_argument("--lecturas", type=int, default=0, help="0 = sin límite (Ctrl+C para parar)")

    comandos.add_parser("kp", help="descarga 12 meses del índice Kp (GFZ + NOAA SWPC)").add_argument(
        "--meses", type=int, default=12
    )

    capturar = comandos.add_parser("capturar", help="captura con cámara simulada o webcam")
    capturar.add_argument("--camara", choices=["simulada", "webcam"], default="simulada")
    capturar.add_argument("--sensor", choices=["simulado", "bme280"], default="simulado")
    capturar.add_argument("--indice-camara", type=int, default=0)
    capturar.add_argument("--direccion-bme280", type=direccion_i2c, default=0x76)
    capturar.add_argument("--intervalos", type=int, default=200)
    capturar.add_argument("--fotogramas", type=int, default=60, help="por intervalo")

    analizar = comandos.add_parser("analizar")
    analizar.add_argument("--sesion", type=int, help="por defecto, la más reciente")
    analizar.add_argument("-k", type=int, default=5)

    comandos.add_parser("sensor", help="muestra una lectura real del BME280").add_argument(
        "--direccion-bme280", type=direccion_i2c, default=0x76
    )
    return analizador.parse_args()


def importar(argumentos: argparse.Namespace, repositorio: RepositorioCapturas) -> None:
    carpetas = cosmopix.buscar_sesiones(argumentos.carpeta)
    if not carpetas:
        raise cosmopix.SesionCosmoPixError(f"No hay sesiones de CosmoPix en {argumentos.carpeta}.")
    for carpeta in carpetas:
        try:
            r = cosmopix.importar_sesion(carpeta, repositorio, argumentos.intervalo, argumentos.reemplazar)
        except cosmopix.SesionCosmoPixError as error:
            print(f"· omitida: {error}")
            continue
        print(
            f"✓ {carpeta.name} → sesión {r.sesion_id}: {r.intervalos} intervalos de {argumentos.intervalo:g} s "
            f"({r.intervalos_incompletos} incompletos descartados), {r.eventos} eventos, "
            f"{r.exposicion_segundos / 3600:.2f} h de exposición, "
            f"{r.intervalos_con_ambiente}/{r.intervalos} intervalos con BME280"
        )


def verificar_opencv(argumentos: argparse.Namespace) -> None:
    from procesamiento.verificacion import parametros_para_iphone, verificar_sesion

    r = verificar_sesion(argumentos.carpeta, parametros_para_iphone(argumentos.umbral))
    print(f"Frames PNG procesados: {r.frames_procesados} (rechazados por luz: {r.frames_rechazados})")
    print(f"Referencia oscura: mediana de {r.frames_referencia} frames · píxeles calientes: {r.pixeles_calientes}")
    print(f"Eventos OpenCV: {len(r.eventos_opencv)} · eventos de la app en esos frames: {len(r.eventos_app)}")
    print(f"Coinciden: {r.coincidencias} · solo la app: {r.solo_app} · solo OpenCV: {r.solo_opencv}")
    for indice, e in r.eventos_opencv:
        print(f"  frame {indice}: ({e.centro_x:.0f}, {e.centro_y:.0f}) {e.pixeles} px, pico {e.intensidad_maxima}")


def registrar_ambiente(argumentos: argparse.Namespace, repositorio: RepositorioCapturas) -> None:
    sensor = SensorBME280(argumentos.direccion_bme280) if argumentos.sensor == "bme280" else SensorSimulado()
    if argumentos.sensor == "simulado":
        print("AVISO: lecturas SIMULADAS (solo para probar el programa).")
    print(f"Registrando cada {argumentos.cada:g} s en {RUTA_BASE_DATOS} (Ctrl+C para detener)")
    contador = 0
    while argumentos.lecturas == 0 or contador < argumentos.lecturas:
        inicio = time.monotonic()
        lectura = sensor.leer()
        repositorio.guardar_lectura_ambiental(lectura, sensor.nombre)
        contador += 1
        print(
            f"\r{contador:6d} lecturas · {lectura.temperatura_c:5.2f} °C · {lectura.presion_hpa:7.2f} hPa · "
            f"{lectura.humedad_pct:5.1f} %",
            end="",
            flush=True,
        )
        if argumentos.lecturas == 0 or contador < argumentos.lecturas:
            time.sleep(max(0.0, argumentos.cada - (time.monotonic() - inicio)))
    print()


def descargar_kp(argumentos: argparse.Namespace) -> None:
    kp = indice_kp.actualizar_kp(CARPETA_KP, argumentos.meses)
    tormentas = (kp["kp"] >= 5).sum()
    print(
        f"Kp: {len(kp)} valores cada 3 h, del {kp['momento'].min():%Y-%m-%d} al {kp['momento'].max():%Y-%m-%d %H:%M} UTC"
    )
    print(f"Media {kp['kp'].mean():.2f} · máximo {kp['kp'].max():.2f} · bloques con tormenta (Kp ≥ 5): {tormentas}")
    print(f"Guardado en {CARPETA_KP / 'kp_3h.csv'}")


def capturar(argumentos: argparse.Namespace, repositorio: RepositorioCapturas) -> None:
    es_simulada = argumentos.camara == "simulada"
    sensor = (
        SensorBME280(argumentos.direccion_bme280)
        if argumentos.sensor == "bme280"
        else SensorSimulado()
    )
    camara = CamaraSimulada() if es_simulada else CamaraOpenCV(argumentos.indice_camara)
    try:
        for numero, conteo in ejecutar_captura(
            camara,
            sensor,
            repositorio,
            ParametrosDeteccion(),
            argumentos.intervalos,
            argumentos.fotogramas,
            SEGUNDOS_SIMULADOS_POR_FOTOGRAMA if es_simulada else None,
        ):
            print(f"\rIntervalo {numero}/{argumentos.intervalos} · eventos: {conteo:3d}", end="", flush=True)
        print()
        if es_simulada:
            print(f"DATOS SIMULADOS · trazas inyectadas: {camara.eventos_inyectados}")
    finally:
        camara.cerrar()


def analizar(argumentos: argparse.Namespace, repositorio: RepositorioCapturas) -> None:
    sesiones = repositorio.listar_sesiones()
    if sesiones.empty:
        raise analisis.DatosInsuficientesError("No hay datos. Ejecuta primero: python main.py importar <carpeta>")
    sesion_id = argumentos.sesion if argumentos.sesion is not None else int(sesiones.iloc[0]["id"])
    intervalos = repositorio.leer_intervalos(sesion_id)
    conteos = intervalos["conteo"].to_numpy()
    sesion = sesiones[sesiones["id"] == sesion_id].iloc[0]

    print(f"Sesión {sesion_id} · cámara: {sesion.fuente_camara} · sensor: {sesion.fuente_sensor}")
    if sesion.fuente_camara == "simulada":
        print("AVISO: DATOS SIMULADOS")
    por_hora = analisis.tasa_por_hora(conteos, intervalos["duracion_segundos"])
    print(f"Eventos: {por_hora.eventos} en {por_hora.horas_exposicion:.2f} h de exposición efectiva")
    print(f"Tasa: {por_hora.tasa:.2f} eventos/h · IC 95 %: [{por_hora.inferior:.2f}, {por_hora.superior:.2f}]")
    print(f"P(N >= {argumentos.k}) en la próxima hora: {analisis.probabilidad_al_menos(argumentos.k, por_hora.tasa):.1%}")

    resumen = analisis.resumir(conteos)
    inferior, superior = analisis.intervalo_confianza_tasa(conteos)
    print(f"Intervalos: {resumen.intervalos} de {intervalos['duracion_segundos'].mean():.0f} s de exposición")
    print(f"Media: {resumen.media:.3f} · varianza: {resumen.varianza:.3f} · varianza/media: {resumen.indice_dispersion:.3f}")
    print(f"IC 95 % de la tasa por intervalo: [{inferior:.3f}, {superior:.3f}]")

    try:
        prueba = analisis.prueba_chi_cuadrado(conteos)
        veredicto = "no se rechaza Poisson" if prueba.valor_p >= 0.05 else "se rechaza Poisson"
        print(f"Chi-cuadrado: {prueba.estadistico:.3f} · gl: {prueba.grados_libertad} · p: {prueba.valor_p:.3f} ({veredicto}, α = 0.05)")
    except analisis.DatosInsuficientesError as error:
        print(f"Chi-cuadrado: {error}")

    validacion = analisis.validar_modelo(conteos, argumentos.k)
    print(
        f"Validación 70/30 · tasa {validacion.tasa_entrenamiento:.3f} vs {validacion.tasa_prueba:.3f} · "
        f"P(N >= {validacion.k}) predicha {validacion.probabilidad_predicha:.1%}, "
        f"observada {validacion.proporcion_observada:.1%}"
    )
    for columna, nombre in [("presion_hpa", "presión"), ("temperatura_c", "temperatura")]:
        try:
            ajuste = analisis.regresion_con_datos_validos(intervalos[columna], conteos)
            print(f"Regresión con {nombre}: pendiente {ajuste.pendiente:.4f} · R² {ajuste.r_cuadrado:.4f} · p {ajuste.valor_p:.3f}")
        except analisis.DatosInsuficientesError as error:
            print(f"Regresión con {nombre}: {error}")


def mostrar_sensor(argumentos: argparse.Namespace) -> None:
    lectura = SensorBME280(argumentos.direccion_bme280).leer()
    print(
        f"Temperatura: {lectura.temperatura_c:.2f} °C · Presión: {lectura.presion_hpa:.2f} hPa · "
        f"Humedad: {lectura.humedad_pct:.2f} %"
    )


def main() -> int:
    argumentos = crear_argumentos()
    try:
        if argumentos.comando == "sensor":
            mostrar_sensor(argumentos)
            return 0
        if argumentos.comando == "kp":
            descargar_kp(argumentos)
            return 0
        if argumentos.comando == "verificar-opencv":
            verificar_opencv(argumentos)
            return 0
        repositorio = RepositorioCapturas(RUTA_BASE_DATOS)
        try:
            acciones = {
                "importar": importar,
                "registrar-ambiente": registrar_ambiente,
                "capturar": capturar,
                "analizar": analizar,
            }
            acciones[argumentos.comando](argumentos, repositorio)
        finally:
            repositorio.cerrar()
    except (
        CamaraError,
        SensorError,
        LenteDestapadoError,
        CapturaInvalidaError,
        analisis.DatosInsuficientesError,
        cosmopix.SesionCosmoPixError,
        FileNotFoundError,
        OSError,
    ) as error:
        print(f"\nError: {error}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\nDetenido. Lo registrado hasta ahora quedó guardado.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
