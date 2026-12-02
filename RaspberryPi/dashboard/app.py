"""Panel de ANDCORE (Streamlit).

Ejecutar en la Raspberry Pi:  streamlit run dashboard/app.py --server.address 0.0.0.0
y abrir desde otro equipo de la misma red:  http://<ip-de-la-raspberry>:8501
"""

import sys
from pathlib import Path

import altair as alt
import numpy as np
import pandas as pd
import streamlit as st

sys.path.append(str(Path(__file__).resolve().parents[1]))

from configuracion import CARPETA_KP, RUTA_BASE_DATOS
from datos import kp as indice_kp
from datos.almacenamiento import RepositorioCapturas
from estadistica import analisis


def etiqueta_sesion(fila) -> str:
    if fila.fuente_camara == "iphone-cosmopix":
        return f"iPhone · {fila.origen} · intervalos de {fila.segundos_intervalo:g} s · sensor {fila.fuente_sensor}"
    return f"Sesión {fila.id} · cámara {fila.fuente_camara} · sensor {fila.fuente_sensor}"


def mostrar_prediccion(intervalos: pd.DataFrame) -> None:
    conteos = intervalos["conteo"].to_numpy()
    por_hora = analisis.tasa_por_hora(conteos, intervalos["duracion_segundos"])
    st.subheader("Predicción para la próxima hora")
    maximo = max(int(np.ceil(por_hora.tasa * 2)) + 1, 3)
    k = st.slider("Eventos mínimos (k)", 1, maximo, min(5, maximo))
    probabilidad = analisis.probabilidad_al_menos(k, por_hora.tasa)
    st.metric(f"Probabilidad de detectar al menos {k} eventos en la próxima hora", f"{probabilidad:.1%}")
    st.caption(f"P(N ≥ k) = 1 − Σ e^(−λ) λ^i / i!, con λ = {por_hora.tasa:.2f} eventos por hora de exposición.")

    columnas = st.columns(4)
    columnas[0].metric("Eventos", por_hora.eventos)
    columnas[1].metric("Horas de exposición", f"{por_hora.horas_exposicion:.2f}")
    columnas[2].metric("Tasa λ (por hora)", f"{por_hora.tasa:.2f}")
    columnas[3].metric("IC 95 % de λ", f"{por_hora.inferior:.2f} – {por_hora.superior:.2f}")


def mostrar_poisson(conteos: np.ndarray) -> None:
    st.subheader("¿Los conteos siguen una distribución de Poisson?")
    resumen = analisis.resumir(conteos)
    columnas = st.columns(3)
    columnas[0].metric("Media por intervalo", f"{resumen.media:.3f}")
    columnas[1].metric("Varianza", f"{resumen.varianza:.3f}")
    columnas[2].metric("Varianza / media", f"{resumen.indice_dispersion:.2f}")
    try:
        prueba = analisis.prueba_chi_cuadrado(conteos)
    except analisis.DatosInsuficientesError as error:
        st.info(f"Chi-cuadrado no aplicable: {error} Hacen falta más eventos o más intervalos.")
        return
    tabla = pd.DataFrame(
        {"Observadas": prueba.observadas, "Esperadas (Poisson)": prueba.esperadas},
        index=pd.CategoricalIndex(prueba.categorias, categories=prueba.categorias, ordered=True),
    )
    st.bar_chart(tabla, stack=False, x_label="Eventos por intervalo", y_label="Intervalos")
    veredicto = "no se rechaza" if prueba.valor_p >= 0.05 else "se rechaza"
    st.write(
        f"χ² = {prueba.estadistico:.2f} · gl = {prueba.grados_libertad} · p = {prueba.valor_p:.3f} → "
        f"**{veredicto}** el modelo de Poisson (α = 0.05)."
    )


def mostrar_validacion(conteos: np.ndarray) -> None:
    st.subheader("Validación 70 / 30")
    validacion = analisis.validar_modelo(conteos, k=1)
    st.write(
        f"Tasa con el primer 70 % ({validacion.intervalos_entrenamiento} intervalos): "
        f"**{validacion.tasa_entrenamiento:.3f}** · con el 30 % final ({validacion.intervalos_prueba}): "
        f"**{validacion.tasa_prueba:.3f}**"
    )
    st.write(
        f"P(al menos 1 evento por intervalo): predicha **{validacion.probabilidad_predicha:.1%}**, "
        f"observada **{validacion.proporcion_observada:.1%}**"
    )


def mostrar_ambiente(intervalos: pd.DataFrame) -> None:
    st.subheader("Ambiente (BME280) y regresión")
    if intervalos["presion_hpa"].isna().all():
        st.info("Esta sesión no tiene lecturas del BME280 en su horario.")
        return
    datos = intervalos.assign(hora=pd.to_datetime(intervalos["inicio"])).dropna(subset=["presion_hpa"])
    columnas = st.columns(3)
    for columna, (campo, titulo) in zip(
        columnas, [("temperatura_c", "Temperatura (°C)"), ("presion_hpa", "Presión (hPa)"), ("humedad_pct", "Humedad (%)")]
    ):
        columna.altair_chart(
            alt.Chart(datos).mark_line(point=True).encode(
                x=alt.X("hora:T", title="hora"), y=alt.Y(f"{campo}:Q", title=titulo, scale=alt.Scale(zero=False))
            ),
            use_container_width=True,
        )
    conteos = intervalos["conteo"].to_numpy()
    for columna, nombre in [("presion_hpa", "presión (hPa)"), ("temperatura_c", "temperatura (°C)")]:
        try:
            ajuste = analisis.regresion_con_datos_validos(intervalos[columna], conteos)
        except analisis.DatosInsuficientesError as error:
            st.write(f"Regresión con {nombre}: {error}")
            continue
        st.write(
            f"Eventos por intervalo = {ajuste.intercepto:.3f} + {ajuste.pendiente:.4f} × {nombre} · "
            f"R² = {ajuste.r_cuadrado:.3f} · p = {ajuste.valor_p:.3f}"
        )
        st.altair_chart(
            alt.Chart(intervalos[[columna, "conteo"]].dropna()).mark_circle(size=60).encode(
                x=alt.X(f"{columna}:Q", title=nombre, scale=alt.Scale(zero=False)), y=alt.Y("conteo:Q", title="eventos")
            )
            + alt.Chart(intervalos[[columna, "conteo"]].dropna()).transform_regression(columna, "conteo").mark_line(),
            use_container_width=True,
        )


def mostrar_kp(intervalos: pd.DataFrame) -> None:
    kp = indice_kp.leer_kp(CARPETA_KP)
    st.subheader("Índice geomagnético Kp (contexto)")
    if kp.empty:
        st.info("Sin datos de Kp. Ejecuta: python main.py kp")
        return
    st.line_chart(kp.set_index("momento")[["kp"]], y_label="Kp")
    inicio = pd.to_datetime(intervalos["inicio"]).min()
    valor = indice_kp.kp_en(kp, inicio) if pd.notna(inicio) else None
    st.caption(
        f"{len(kp)} valores cada 3 h (GFZ Potsdam + NOAA SWPC). "
        + (f"Kp al inicio de la sesión: {valor:.2f}. " if valor is not None else "")
        + "Variable exploratoria: no se usa para predecir."
    )


def main() -> None:
    st.set_page_config(page_title="ANDCORE", page_icon="🌌", layout="wide")
    st.title("ANDCORE · Eventos en el sensor desde Cochabamba")
    st.caption("Estación: Raspberry Pi 4 + BME280 · Cámara: iPhone 15 Pro Max con CosmoPix (lente cubierto)")

    repositorio = RepositorioCapturas(RUTA_BASE_DATOS)
    try:
        sesiones = repositorio.listar_sesiones()
        if sesiones.empty:
            st.info("No hay datos. Ejecuta: python main.py importar <carpeta de sesiones de CosmoPix>")
            return
        etiquetas = {int(f.id): etiqueta_sesion(f) for f in sesiones.itertuples()}
        sesion_id = st.selectbox("Sesión", list(etiquetas), format_func=etiquetas.get)
        sesion = sesiones[sesiones["id"] == sesion_id].iloc[0]
        intervalos = repositorio.leer_intervalos(sesion_id)
        eventos = repositorio.leer_eventos(sesion_id)
    finally:
        repositorio.cerrar()

    if sesion.fuente_camara == "simulada":
        st.warning("DATOS SIMULADOS: demuestran el funcionamiento del sistema, no son mediciones.")
    else:
        st.success(
            f"Datos reales · exposición {sesion.exposicion_segundos:g} s por frame · ISO {sesion.iso:.0f} · "
            f"{len(intervalos)} intervalos completos"
        )

    conteos = intervalos["conteo"].to_numpy()
    mostrar_prediccion(intervalos)
    st.subheader("Eventos por intervalo")
    st.bar_chart(intervalos.set_index(pd.to_datetime(intervalos["inicio"]))[["conteo"]], y_label="eventos")
    try:
        mostrar_poisson(conteos)
        mostrar_validacion(conteos)
    except analisis.DatosInsuficientesError as error:
        st.info(str(error))
    mostrar_ambiente(intervalos)
    if not eventos.empty:
        st.subheader("Eventos candidatos")
        st.dataframe(eventos.drop(columns=["id", "intervalo_id"]), hide_index=True)
    mostrar_kp(intervalos)
    st.caption(
        "Un evento candidato es un grupo de píxeles brillantes en un dark frame. Puede ser una partícula "
        "secundaria (muón), pero también ruido o radiactividad natural: no es una detección confirmada."
    )


main()
