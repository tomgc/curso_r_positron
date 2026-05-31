# Datasets sintéticos del curso

Datos ficticios diseñados para los ejercicios. Estructura inspirada en SLEP Costa Central pero todas las cifras son simuladas con `set.seed(20260517)` y no corresponden a información real de ninguna escuela.

## Archivos

### `escuelas.csv` (73 filas)

Catálogo base. Una fila por escuela.

| columna | tipo | descripción |
|---|---|---|
| rbd | int | Identificador único de escuela (1500-1572) |
| nombre | chr | Nombre ficticio |
| comuna | chr | Viña del Mar / Concón / Quintero / Puchuncaví |
| dependencia | chr | Municipal / Particular subvencionado |
| nivel | chr | Pre-básica / Básica / Básica y Media / Media |
| matricula | int | Cantidad de estudiantes matriculados |
| ive | num | Índice de vulnerabilidad escolar (porcentaje) |

### `asistencia_mensual.csv` (~1.450 filas)

Registros mensuales agregados de asistencia para 2023 y 2024 (marzo a diciembre). Algunas combinaciones rbd-mes están ausentes intencionalmente.

| columna | tipo | descripción |
|---|---|---|
| rbd | int | Llave foránea a escuelas |
| anio | int | 2023 o 2024 |
| mes | int | 3 a 12 |
| fecha | date | Primer día del mes |
| matricula | int | Matrícula del mes |
| dias_habiles | int | Días hábiles del mes (julio = 11, resto = 22) |
| asistencias | int | Total de asistencias registradas |
| ausencias | int | Total de ausencias |
| tasa | num | Tasa de asistencia (proporción 0-1) |

### `asistencia_diaria.csv` (50.000 filas)

Submuestra granular: 10 escuelas con registros diarios para todo 2024. Útil para módulos sobre lubridate, series y operaciones por estudiante.

| columna | tipo | descripción |
|---|---|---|
| rbd | int | Escuela |
| id_estudiante | chr | Identificador del estudiante |
| fecha | date | Día del registro |
| estado | chr | P (presente), A (ausente), F (falta justificada), J (justificado) |

### `simce.csv` (~175 filas)

Resultados SIMCE 2023 por escuela, curso y asignatura. Solo escuelas con 10+ estudiantes evaluados.

| columna | tipo | descripción |
|---|---|---|
| rbd | int | Escuela |
| curso | chr | 4° básico o II medio |
| asignatura | chr | Lectura o Matemática |
| n_evaluados | int | Cantidad de estudiantes evaluados |
| puntaje_promedio | num | Puntaje promedio (180-340) |
| pct_insuficiente | num | Proporción en estándar insuficiente |
| pct_elemental | num | Proporción en estándar elemental |
| pct_adecuado | num | Proporción en estándar adecuado |

## Relaciones entre datasets

```
escuelas.rbd ─┬─→ asistencia_mensual.rbd
              ├─→ asistencia_diaria.rbd
              └─→ simce.rbd
```

## Lectura típica en R

```r
library(here)
library(readr)

escuelas    <- read_csv(here("datos", "escuelas.csv"))
asistencia  <- read_csv(here("datos", "asistencia_mensual.csv"))
simce       <- read_csv(here("datos", "simce.csv"))

# Joinear para análisis
escuelas |>
  left_join(asistencia, by = "rbd") |>
  filter(anio == 2024) |>
  summarise(tasa = mean(tasa, na.rm = TRUE), .by = comuna)
```

## Regenerar

Los CSVs ya están en este directorio. Si necesitas regenerarlos (otra semilla, más años, más escuelas), ejecuta `generar_datos.R` desde la raíz del proyecto.

## Patrones de los datos

Construidos con relaciones realistas para que los análisis tengan sentido pedagógico:

- Tasa de asistencia correlacionada negativamente con IVE.
- Estacionalidad: julio es el mes con menor asistencia (vacaciones de invierno parciales).
- Mejora leve 2023 → 2024.
- Comunas con perfiles distintos: Viña tiene la mayoría de escuelas y mayor variabilidad, Puchuncaví tiene el IVE más alto en promedio.
- SIMCE correlacionado positivamente con dependencia particular subvencionada y negativamente con IVE.
- ~1,5% de meses sin registro (realismo de pérdida de datos).
