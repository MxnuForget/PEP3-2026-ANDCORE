<div align="center">

# 🌌 SkyShower

### Catching cosmic-ray showers with a smartphone

**A low-cost cosmic-ray observatory built from a taped-over iPhone camera and a Raspberry Pi, running in Cochabamba, Bolivia, at 2,500 m above sea level.**

![iOS](https://img.shields.io/badge/iOS-Swift%20%7C%20SwiftUI-orange?logo=swift&logoColor=white)
![Raspberry Pi](https://img.shields.io/badge/Raspberry%20Pi%204-Python%203.13-c51a4a?logo=raspberrypi&logoColor=white)
![OpenCV](https://img.shields.io/badge/OpenCV-verified%2044%2F44-5c3ee8?logo=opencv&logoColor=white)
![Statistics](https://img.shields.io/badge/statistics-Poisson%20%C2%B7%20%CF%87%C2%B2-2a9d62)
![Release](https://img.shields.io/badge/release-v1.0.0-6a4fd8)
![License](https://img.shields.io/badge/license-MIT-blue)

[Overview](#-overview) · [How it works](#-how-it-works) · [Results](#-results) · [Statistics](#-statistical-analysis) · [Documentation](#-documentation) · [Data](#-open-data) · [Team](#-team)

</div>

---

## ✨ Overview

Right now, hundreds of particles from outer space are passing through your body every minute. They are **muons**, born when **cosmic rays** (protons and nuclei accelerated by exploding stars, the Sun and distant galaxies) slam into the upper atmosphere and burst into a shower of secondary particles.

**SkyShower turns an everyday smartphone into a particle detector.** With its lens completely covered, an iPhone camera sees only darkness. When a pixel suddenly lights up anyway, something went *through* the sensor. Our app captures those flashes and our statistics tell us whether they behave like cosmic rays.

The project has two parts:

| Component | Role |
|---|---|
| 📱 **[CosmoPix](CosmoPix/)** · iOS app | Captures dark frames, detects particle hits in real time and computes the statistics on the phone. |
| 🍓 **[Raspberry Pi station](RaspberryPi/)** · Python | Receives every session over Wi-Fi, re-verifies each event independently with OpenCV, logs the environment and serves a web dashboard. |

> SkyShower is the public name of **ANDCORE**, a Probability & Statistics project in the Systems Engineering program at Universidad Privada Franz Tamayo (Unifranz), developed by team **ORION X**.

---

## 🔭 How it works

```text
   ☄️  Cosmic ray hits the atmosphere (~15 km up)
    │
    ▼
   🌧️  Shower of secondary particles reaches the ground, mostly muons
    │
    ▼
   📱  iPhone 15 Pro Max with the camera taped over, total darkness
       0.5 s exposures · ISO 12,320 · 4032 × 3024 px · 2 frames per second
    │
    ▼
   🔍  CosmoPix compares all 12 million pixels to their normal noise level
       bright dot = particle arrived head-on · bright line = it crossed sideways
    │
    ▼
   📡  Session sent over Wi-Fi to the Raspberry Pi
    │
    ▼
   ✅  OpenCV re-checks every event · Poisson statistics · live dashboard
```

**Filtering the noise.** A bright pixel is not always a particle. SkyShower keeps a map of *hot pixels* (sensor defects that are always bright), monitors the phone's temperature to control thermal noise, and reports every detection as a **candidate event** rather than a confirmed muon.

---

## 📊 Results

Three real capture sessions in Cochabamba, December 2026:

| Session | Duration | Candidate events | Rate | OpenCV verification |
|---|---|---|---|---|
| December 3 | 1.03 h | 7 (2 tracks) | 6.0 / h | ✅ 7 / 7 |
| December 10, overnight | **5 h 48 min** | **44 (6 tracks)** | **7.6 / h** | ✅ **44 / 44** |
| December 10, morning, sent live over Wi-Fi | 1.42 h | 9 | 6.3 / h | ✅ 9 / 9 |
| **All three combined** | **8.24 h** | **60** | **7.3 / h** (95 % CI: 5.6 – 9.4) | ✅ **60 / 60** |

**The overnight run:** 41,711 frames analyzed with none dropped, a stable thermal state the whole night, and 44 candidate events, of which 38 were point-like and 6 were elongated tracks.

![Tracks and flashes recorded during the overnight session](CosmoPix/docs/resultados_noche_2026-12-10.png)

---

## 📐 Statistical analysis

Particle arrivals are rare, independent and happen at a constant average rate, which makes them a textbook case for the **Poisson distribution**. We counted the flashes in 69 five-minute intervals of the overnight session and tested that model step by step.

| Step | Method | Result |
|---|---|---|
| Rate estimate | λ = k / T = 44 / 5.79 h | **7.60 events per hour**, ± 15 % (1/√k) |
| Confidence interval | Exact Garwood interval, χ² based | **95 % CI: 5.52 – 10.20 per hour** |
| Prediction | P(X ≥ 5) in the next hour | **87.5 %** · at least one in 10 min: **72 %** |
| Goodness of fit | χ² test, 3 classes, 1 df | χ² = 0.889, **p = 0.35**: consistent with Poisson |
| Dispersion | D = (n − 1)·s²/m, 68 df | D = 75.2, **p = 0.51**: variance ≈ mean |
| Reproducibility | Homogeneity test across sessions | χ² = 0.068, **p = 0.79**: same rate |

**Conclusion:** the flashes arrive at random and at a steady rate, exactly what is expected from cosmic-ray muons. The full analysis, with data, tests, assumptions and limitations, is in the **[Statistical validation report](docs/VALIDACION_ESTADISTICA.md)**, and every number can be reproduced from the [open data](#-open-data) with one command.

### Sources of error

| Type | Source | How we handle it |
|---|---|---|
| Statistical | Counting a small number of events | ± 15 %; it shrinks as 1/√k with longer runs |
| Systematic | Natural radioactivity: radon, potassium-40 | Events are reported as *candidates*; shielded vs. unshielded runs are planned |
| Systematic | Thermal noise | Background monitored all night: 0.208 → 0.215 out of 255 |
| Systematic | Hot pixels | 35,705 pixels mapped, 28,371 false flashes discarded |
| Systematic | Light leaks | Lens sealed with electrical tape inside a closed box |

---

## 🏗️ System architecture

```text
iPhone 15 Pro Max · CosmoPix                 Raspberry Pi 4 · Python
  covered camera, 0.5 s dark frames            BME280: temperature, pressure, humidity
  real-time event detector           ──►       session import → counting intervals
  frames.csv, events.csv, lossless PNG         independent verification with OpenCV
  on-device Poisson statistics                 Kp geomagnetic index (GFZ Potsdam + NOAA SWPC)
                                               Poisson, 95 % CI, χ², regression
                                               web dashboard (Streamlit)
```

| Layer | Technologies |
|---|---|
| Mobile app | Swift · SwiftUI · AVFoundation · Accelerate · Core Image · Xcode 26.6 |
| Station | Raspberry Pi 4 Model B, 4 GB · Raspberry Pi OS · Python 3.13 |
| Analysis | OpenCV · NumPy · pandas · SciPy · SQLite · Streamlit |
| Open data | Kp index from GFZ Potsdam and NOAA SWPC |

| Status | Component |
|---|---|
| ✅ | Capture, detection, statistics and event detail with zoom on the iPhone |
| ✅ | Automatic session transfer to the Raspberry Pi over Wi-Fi, tested with a 9.5 GB session |
| ✅ | OpenCV verification on real PNG data: 60 / 60 real events, plus 6 / 6 injected test events |
| ✅ | Kp index, statistics and dashboard running on the Pi with real data |
| 🟡 | BME280 environmental logging: code tested with simulated readings; the sensor still has to be wired |

---

## 📁 Repository structure

```text
PEP3-2026-ANDCORE/
├── CosmoPix/         iOS app (Xcode project, docs, defense presentation and script)
├── RaspberryPi/      Python station: verification, statistics, Kp index and dashboard
├── datasets/         Real capture sessions and the reproducible validation script
├── docs/             User manual, technical manual, statistical validation, setup notes, evidence
├── ANDCORE/          Project document, presentation and Gantt planning
├── LICENSE
└── README.md
```

### Getting started

- **Using SkyShower:** step-by-step instructions in the [User manual](docs/MANUAL_USUARIO.md).
- **iOS app:** open `CosmoPix/CosmoPix.xcodeproj` in Xcode and run it on an iPhone. Full guide in the [CosmoPix README](CosmoPix/README.md) and its [architecture notes](CosmoPix/docs/ARQUITECTURA.md).
- **Raspberry Pi station:** installation and usage in the [Raspberry Pi README](RaspberryPi/README.md).
- **Hardware setup:** [Raspberry Pi configuration](docs/configuracion-raspberry-pi.md), [hardware progress](docs/avance-hardware.md) and [photo evidence](docs/evidencias/).

---

## 📖 Documentation

The project documentation is written in Spanish, the language of the course. Each document is available in Markdown and as a PDF.

| Document | Content | Read | PDF |
|---|---|---|---|
| **User manual** | Installing the app, running an observation, reading the results, sending data to the Raspberry Pi, troubleshooting | [Markdown](docs/MANUAL_USUARIO.md) | [PDF](docs/pdf/Manual_de_usuario_SkyShower.pdf) |
| **Technical manual** | Architecture, technologies, data sources, methodology, mathematical models, algorithms, deployment | [Markdown](docs/MANUAL_TECNICO.md) | [PDF](docs/pdf/Manual_tecnico_SkyShower.pdf) |
| **Statistical validation** | Data used, tests, results, assumptions, limitations and conclusions | [Markdown](docs/VALIDACION_ESTADISTICA.md) | [PDF](docs/pdf/Validacion_estadistica_SkyShower.pdf) |

---

## 🗂️ Open data

Every real capture session used in the analysis is published in **[`datasets/`](datasets/)**: frame-by-frame logs, every detected event with a lossless crop, and the session metadata. The README in that folder documents each column.

| Session | Duration | Events |
|---|---|---|
| December 3 | 1 h 01 min | 7 |
| December 10, overnight | 5 h 48 min | 44 |
| December 10, morning | 1 h 29 min | 10 |

Reproduce every statistical result with the same code that runs on the station:

```bash
pip install -r RaspberryPi/requirements.txt
python datasets/validacion/reproducir_validacion.py
```

---

## 🎤 Project defense

| Material | File |
|---|---|
| Slides | [CosmoPix: a cosmic-ray detector in your pocket](<CosmoPix/docs/defensa/CosmoPix Un detector de rayos cosmicos en tu bolsillo.pdf>) |
| Presentation script | [Defense script](<CosmoPix/docs/defensa/Guion de la defensa de CosmoPix.pdf>) |

| Part | Content | Presented by |
|---|---|---|
| 1 | Introduction: what a cosmic ray is, our project, LAGO, our story, how it works and what we found | Emanuel Flores Torrico |
| 2 | Statistics: variable, rate, confidence interval, prediction, χ² test, dispersion and homogeneity | Jhenny Puma Velásquez |
| 3 | Error analysis, the system, future vision and closing | Marcelo Andrés Gantier Rodríguez |

---

## 🚀 Roadmap

- [ ] Wire the BME280 sensor and correlate the event rate with atmospheric pressure and temperature.
- [ ] Shielded vs. unshielded runs to separate cosmic rays from natural radioactivity.
- [ ] Longer captures to shrink the statistical error, from ± 15 % to about ± 7.5 % with 24 h of data.
- [ ] **Phase 2:** predict astronomical events, such as the Forbush decrease during solar storms, using the Kp index.
- [ ] A network of student phones acting as stations, comparing Cochabamba with Chacaltaya at 5,270 m.
- [ ] Contribute data to **[LAGO](https://lagoproject.net)**, the Latin American Giant Observatory.

---

## 👥 Team

**ORION X** · Systems Engineering · Universidad Privada Franz Tamayo (Unifranz), Cochabamba · 2026

| Member | Role |
|---|---|
| **Emanuel Flores Torrico** | Hardware and capture · CosmoPix iOS app development |
| **Jhenny Puma Velásquez** | Research and development |
| **Marcelo Andrés Gantier Rodríguez** | Dashboard |

Course: **Probability and Statistics**

---

## 📚 Data sources and references

- Kp geomagnetic index, GFZ Potsdam: <https://kp.gfz.de> (Matzka et al., 2021, doi:10.5880/Kp.0001)
- NOAA Space Weather Prediction Center: <https://www.swpc.noaa.gov>
- NASA Open APIs, planned for phase 2: <https://api.nasa.gov>
- Inspired by smartphone particle-detection projects such as **CREDO** and by the **LAGO** observatory network.

---

## 📄 License

Released under the [MIT License](LICENSE).

<div align="center">

**🌌 SkyShower · Team ORION X · Unifranz · 2026**

*While you were reading this, thousands of particles from space passed through you. Now you know how to see them.*

</div>
