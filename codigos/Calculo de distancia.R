# ==============================================================================
# TÍTULO: Estimación de Rangos de Forrajeo en Polinizadores (Paquete pollimetry)
# DESCRIPCIÓN: Este script configura el entorno de compilación C++ (rstan), 
#              construye tablas de entrada con medidas morfométricas de distancia 
#              intertegular (ITD) y grado de socialidad, estima los rangos 
#              máximos de vuelo mediante modelos bayesianos jerárquicos y 
#              explora la base de referencia interna del paquete.
# ==============================================================================

# ------------------------------------------------------------------------------
# 1. CONFIGURACIÓN DEL ENTORNO DE COMPILACIÓN (RTOOLS / RSTAN)
# ------------------------------------------------------------------------------
# Carga variables de entorno locales para que R reconozca el compilador C++ 
# necesario para ejecutar modelos bayesianos en Windows.
if (file.exists("~/.Renviron")) {
  readRenviron("~/.Renviron")
}

# ------------------------------------------------------------------------------
# 2. CARGA DE LIBRERÍAS Y PARALELIZACIÓN
# ------------------------------------------------------------------------------
library(rstan)       # Motor de inferencia bayesiana (MCMC)
library(pollimetry)  # Modelos alométricos para morfometría y vuelo de abejas

# Configurar ejecución en paralelo usando todos los núcleos físicos disponibles
# y guardar modelos compilados en disco para evitar recompilarlos en cada corrida
options(mc.cores = parallel::detectCores())
rstan_options(auto_write = TRUE)

# ------------------------------------------------------------------------------
# 3. CONSTRUCCIÓN DE CONJUNTOS DE DATOS DE ENTRADA (ITD Y SOCIALIDAD)
# ------------------------------------------------------------------------------
# Requisitos estrictos de estructura para pollimetry::foraging.range():
#   - ITD: Distancia intertegular en milímetros (numérico).
#   - species: Nombre taxonómico (idealmente en formato "Genero_especie").
#   - sociality: Categoría exacta ("Highly Eusocial", "Primitively Eusocial" o "Solitary").
#
# ⚠️ NOTA TÉCNICA: En el código actual, cada asignación sobrescribe el objeto 
# 'example.data', por lo que solo se procesa el Bloque 5. Si deseas analizar 
# todos los grupos juntos, guarda cada bloque (ej. grupo1, grupo2...) y únelos 
# con: example.data <- rbind(grupo1, grupo2, grupo3, grupo4, grupo5)

# --- Bloque 1: Apis, Bombus, sírfidos y meliponinos ---
ITD       <- c(2.7, 3.3, 4.3, 3.2, 1.5, 3.3, 2.2)
species   <- c("Apis_mellifera", "Bombus_melaleucus", "Bombus_atratus", "Thygater_sp", "Syrphidae", "Bombini", "Melipona_sp")
sociality <- c("Highly Eusocial", "Primitively Eusocial", "Primitively Eusocial", "Solitary", "Solitary", "Primitively Eusocial", "Highly Eusocial")
example.data <- data.frame(ITD, species, sociality)

# --- Bloque 2: Abejas sin aguijón (Meliponini) y abejas de las calabazas ---
ITD       <- c(3.34, 2.0, 1.5, 1.1, 1.2, 2.7, 3.1)
species   <- c("Bombus rubicundus", "Scaptotrigona_spp", "Trigona_spinipes", "Plebeia_spp.", "Nannotrigona_spp.", "Peponapis_limitaris", "Melipona_eburnea")
sociality <- c("Primitively Eusocial", "Highly Eusocial", "Highly Eusocial", "Highly Eusocial", "Highly Eusocial", "Solitary", "Highly Eusocial")
example.data <- data.frame(ITD, species, sociality)

# --- Bloque 3: Abejas solitarias de talla mediana a grande y Partamona ---
ITD       <- c(1.2, 1.4, 2.9, 4.4, 2.8, 2.7, 4.0)
species   <- c("Partamona_spp.", "Andrena_spp.", "Anthophora_urbana", "Bombus hortulanus", "Centris_atripes", "Colletes_acutus", "Epicharis_spp")
sociality <- c("Highly Eusocial", "Solitary", "Solitary", "Solitary", "Solitary", "Solitary", "Solitary")
example.data <- data.frame(ITD, species, sociality)

# --- Bloque 4: Abejas de las orquídeas (Euglossini) y halíctidos ---
ITD       <- c(3.3, 7.7, 4.1, 4.4, 1.4, 2.8, 3.5)
species   <- c("Euglossa_spp", "Eulaema_nigrita", "Eulaema_cingulata", "Eulaema_polychroma", "Geotrigona_spp.", "Halictus_scabiosae", "Melipona_subnitida")
sociality <- c("Solitary", "Solitary", "Solitary", "Solitary", "Highly Eusocial", "Highly Eusocial", "Solitary")
example.data <- data.frame(ITD, species, sociality)

# --- Bloque 5: Tetragonisca, abejas carpinteras (Xylocopa) y Trigona ---
ITD       <- c(1.07, 7.93, 7.0, 7.5, 2.4, 1.9)
species   <- c("Tetragonisca_angustula", "Xylocopa_frontalis", "Xylocopa_lachnea", "Xylocopa_tranquebarica", "Trigona_silvestriana", "Trigona_williana")
sociality <- c("Highly Eusocial", "Solitary", "Solitary", "Solitary", "Highly Eusocial", "Highly Eusocial")
example.data <- data.frame(ITD, species, sociality)

# ------------------------------------------------------------------------------
# 4. ESTIMACIÓN DEL RANGO DE FORRAJEO (MODELO BAYESIANO JERÁRQUICO)
# ------------------------------------------------------------------------------
# Parámetros empleados:
#   - random.effects = "full": incorpora efectos aleatorios completos por especie y estudio.
#   - measure.type = "realized": estima distancias de forrajeo observadas en campo 
#     (en lugar de distancias máximas teóricas o "maximum").
resultados <- foraging.range(
  x              = example.data,
  random.effects = "full",
  measure.type   = "realized"
)

# ------------------------------------------------------------------------------
# 5. INSPECCIÓN DE RESULTADOS Y BASE DE REFERENCIA INTERNA
# ------------------------------------------------------------------------------

# Imprimir tabla con las estimaciones medias e intervalos de credibilidad (en km)
print(resultados)

# Consultar el listado de especies incluidas en los datos de entrenamiento ('bee_sex') 
# del paquete para verificar qué taxones cuentan con efectos aleatorios preentrenados
a <- unique(bee_sex$data$Species)
print(a)

# Abrir tabla interactiva en el visor de RStudio para buscar nombres exactos
View(data.frame(Especie = a))

a=unique(bee_sex$data$Species)
a

View(data.frame(Especie = a))
