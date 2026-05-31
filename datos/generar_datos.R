# =============================================================
# Generador de datasets sintéticos del curso
# Reproducible con seed. Resultados equivalentes a los CSVs
# precomputados en datos/.
# =============================================================

library(dplyr)
library(tidyr)
library(lubridate)
library(readr)
library(purrr)
library(here)

set.seed(20260517)

# Directorio de salida
ruta_datos <- here::here("datos")
dir.create(ruta_datos, recursive = TRUE, showWarnings = FALSE)

# =============================================================
# 1. CATÁLOGO DE ESCUELAS
# =============================================================

comunas <- tibble::tribble(
  ~comuna,         ~n_escuelas, ~ive_mu, ~ive_sigma,
  "Viña del Mar",  38,          75,      10,
  "Concón",        14,          65,      12,
  "Quintero",      12,          82,       8,
  "Puchuncaví",     9,          85,       7
)

niveles_prob <- c(
  "Pre-básica"      = 0.10,
  "Básica"          = 0.55,
  "Básica y Media"  = 0.25,
  "Media"           = 0.10
)

prefijos <- c("Escuela", "Liceo", "Colegio", "Centro Educacional")
nombres_pool <- c(
  "Pacífico", "Costa Azul", "Los Andes", "Bellavista", "San Martín",
  "Mirador", "El Bosque", "Las Dunas", "Borde Costero", "Las Salinas",
  "La Marina", "Cerro Castillo", "Quebrada Verde", "El Litoral",
  "Vista al Mar", "Los Aromos", "Caleta Higuerillas", "El Tabo",
  "Las Petras", "San Sebastián", "Los Maitenes", "Sotomayor",
  "Reñaca Alto", "Forestal", "Achupallas", "Glorias Navales",
  "Tranque Sur", "Recreo", "Miraflores", "Cinco Pinos", "El Olivar",
  "Loma Larga", "Santa Inés", "El Membrillo", "Las Camelias",
  "Los Robles", "Cordillera", "Salinas del Mar", "Manantiales",
  "El Sauce", "Los Pinos", "Cumbres", "Volcán Aconcagua",
  "Río Aconcagua", "Punta Concón", "Las Gaviotas", "Bahía Quintero",
  "Loncura", "Ventanas", "La Greda", "El Rincón", "Los Maquis",
  "Maitencillo", "Horcón", "Pucalán", "Campiche", "Punta de Piedra",
  "Las Ventanas Norte", "Los Boldos", "Las Vegas", "Estación",
  "El Encanto", "Los Quillayes", "Brisas del Mar", "Centinela",
  "Cordillera Andes", "Frontera Norte", "Sol del Pacífico",
  "Estrella del Mar", "Costanera", "Las Achiras", "Pucalán Bajo",
  "Las Ventanas"
)

generar_matricula <- function(nivel) {
  base <- switch(nivel,
    "Pre-básica"      = c(60, 30),
    "Básica"          = c(220, 120),
    "Básica y Media"  = c(480, 200),
    "Media"           = c(350, 150)
  )
  x <- abs(rnorm(1, base[1], base[2]))
  pmax(25, round(x / 5) * 5)
}

escuelas <- comunas |>
  pmap_dfr(\(comuna, n_escuelas, ive_mu, ive_sigma) {
    tibble(
      comuna = comuna,
      nivel  = sample(names(niveles_prob), n_escuelas,
                      replace = TRUE, prob = niveles_prob),
      ive    = pmax(40, pmin(98, round(rnorm(n_escuelas, ive_mu, ive_sigma), 1)))
    )
  }) |>
  mutate(
    rbd = 1500 + row_number() - 1,
    nombre = paste(sample(prefijos, n(), replace = TRUE),
                   sample(nombres_pool, n())),
    dependencia = sample(c("Municipal", "Particular subvencionado"),
                         n(), replace = TRUE, prob = c(0.75, 0.25)),
    matricula = map_int(nivel, generar_matricula)
  ) |>
  select(rbd, nombre, comuna, dependencia, nivel, matricula, ive)

write_csv(escuelas, file.path(ruta_datos, "escuelas.csv"))

# =============================================================
# 2. ASISTENCIA MENSUAL
# =============================================================

estacionalidad <- tibble(
  mes = 3:12,
  ajuste = c(0, -0.01, -0.015, -0.025, -0.040,
             -0.025, -0.020, -0.015, -0.020, -0.030)
)

asistencia_mensual <- escuelas |>
  mutate(tasa_base = 0.94 - (ive - 70) * 0.003 + rnorm(n(), 0, 0.025)) |>
  select(rbd, matricula, tasa_base) |>
  crossing(anio = c(2023, 2024), mes = 3:12) |>
  left_join(estacionalidad, by = "mes") |>
  mutate(
    tasa = tasa_base + ajuste + if_else(anio == 2024, 0.005, 0) + rnorm(n(), 0, 0.018),
    tasa = pmax(0.45, pmin(0.99, tasa)),
    fecha = ymd(paste(anio, mes, "01", sep = "-")),
    dias_habiles = if_else(mes == 7L, 11L, 22L),
    n_registros = matricula * dias_habiles,
    ausencias = round(n_registros * (1 - tasa)),
    asistencias = n_registros - ausencias,
    tasa = round(tasa, 4)
  ) |>
  # Algunas escuelas pierden registros en algunos meses
  filter(runif(n()) >= 0.015) |>
  select(rbd, anio, mes, fecha, matricula, dias_habiles,
         asistencias, ausencias, tasa)

write_csv(asistencia_mensual, file.path(ruta_datos, "asistencia_mensual.csv"))

# =============================================================
# 3. SIMCE 2023
# =============================================================

cortes_estandar <- tibble::tribble(
  ~curso,       ~asignatura,    ~corte_ele, ~corte_ade,
  "4° básico",  "Lectura",      241,        281,
  "4° básico",  "Matemática",   243,        286,
  "II medio",   "Lectura",      244,        284,
  "II medio",   "Matemática",   252,        318
)

simce <- escuelas |>
  filter(nivel != "Pre-básica") |>
  mutate(tiene_basica = nivel %in% c("Básica", "Básica y Media"),
         tiene_media  = nivel %in% c("Media", "Básica y Media")) |>
  rowwise() |>
  do({
    e <- .
    bind_rows(
      if (e$tiene_basica) expand.grid(curso = "4° básico",
                                       asignatura = c("Lectura", "Matemática"),
                                       stringsAsFactors = FALSE),
      if (e$tiene_media) expand.grid(curso = "II medio",
                                      asignatura = c("Lectura", "Matemática"),
                                      stringsAsFactors = FALSE)
    ) |>
      mutate(rbd = e$rbd, ive = e$ive, matricula = e$matricula,
             dependencia = e$dependencia)
  }) |>
  ungroup() |>
  left_join(cortes_estandar, by = c("curso", "asignatura")) |>
  mutate(
    base = if_else(curso == "4° básico", 268, 248),
    ajuste_asig = if_else(asignatura == "Lectura", 5, -5),
    bonus_dep = if_else(dependencia == "Particular subvencionado", 12, 0),
    puntaje_promedio = base + ajuste_asig - (ive - 70) * 0.6 + bonus_dep + rnorm(n(), 0, 15),
    puntaje_promedio = round(pmax(180, pmin(340, puntaje_promedio)), 1),
    pct_adecuado = case_when(
      puntaje_promedio >= corte_ade ~ runif(n(), 0.45, 0.75),
      puntaje_promedio >= corte_ele ~ runif(n(), 0.20, 0.40),
      TRUE                          ~ runif(n(), 0.05, 0.20)
    ),
    pct_elemental = case_when(
      puntaje_promedio >= corte_ade ~ runif(n(), 0.20, 0.35),
      puntaje_promedio >= corte_ele ~ runif(n(), 0.35, 0.50),
      TRUE                          ~ runif(n(), 0.25, 0.40)
    ),
    pct_insuficiente = round(1 - pct_adecuado - pct_elemental, 3),
    pct_adecuado     = round(pct_adecuado, 3),
    pct_elemental    = round(pct_elemental, 3),
    n_evaluados = if_else(
      nivel %in% c("Básica", "Básica y Media", "Pre-básica"),
      as.integer(matricula * 0.7 / 2),
      as.integer(matricula * 0.5)
    )
  ) |>
  filter(n_evaluados >= 10) |>
  select(rbd, curso, asignatura, n_evaluados, puntaje_promedio,
         pct_insuficiente, pct_elemental, pct_adecuado)

write_csv(simce, file.path(ruta_datos, "simce.csv"))

# =============================================================
# Resumen
# =============================================================

message("Datasets generados en: ", ruta_datos)
list.files(ruta_datos, full.names = FALSE)
