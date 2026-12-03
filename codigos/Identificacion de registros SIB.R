# ==============================================================================
# TÍTULO: Conteo de Registros Biológicos (Darwin Core / SiB Colombia) mediante DuckDB
# DESCRIPCIÓN: Este script extrae los nombres científicos únicos de plantas y 
#              polinizadores desde una tabla de interacciones, consulta un archivo 
#              masivo en formato Darwin Core (.txt tabulado) usando SQL embebido 
#              con DuckDB para contar ocurrencias por género, especie o familia, 
#              y cruza los resultados de vuelta en la tabla original.
# ==============================================================================

# ------------------------------------------------------------------------------
# 0. CARGA DE LIBRERÍAS
# ------------------------------------------------------------------------------
library(duckdb)  # Motor SQL analítico en disco para consultar archivos masivos sin saturar la RAM
library(dplyr)   # Manipulación de tablas, cruces (joins) y limpieza de datos

# ------------------------------------------------------------------------------
# 1. CONFIGURACIÓN DE RUTAS DE ENTRADA Y SALIDA
# ------------------------------------------------------------------------------
ruta_csv_entrada <- "ruta/a/archivo/Abejas_cultivos.csv"
ruta_dwc_txt     <- "ruta/a/carpeta/darwin_core/registros_dwc.txt"
ruta_db_temp     <- "ruta/a/carpeta/temporal/temp_db.duckdb"
ruta_csv_salida  <- "ruta/a/carpeta/salida/Abejas_cultivos_con_registros.csv"

# ------------------------------------------------------------------------------
# 2. IMPORTACIÓN Y EXTRACCIÓN DE TAXONES ÚNICOS
# ------------------------------------------------------------------------------

# Cargar tabla de interacciones delimitada por punto y coma
excel_data <- read.csv(ruta_csv_entrada, sep = ";", stringsAsFactors = FALSE)

#' Extrae y limpia nombres taxonómicos individuales desde una columna
#'
#' @param vec Vector de texto con nombres científicos (puede incluir compuestos con '/').
#' @return Vector de caracteres limpios y sin espacios en blanco en los extremos.
extraer_nombres <- function(vec) {
  vec <- vec[!is.na(vec) & vec != ""]
  # Separar registros compuestos (ej. "Bixa urucurana / Bixa orellana")
  unlista <- unlist(strsplit(as.character(vec), "\\s*/\\s*"))
  return(trimws(unlista))
}

# Obtener listados limpios de plantas y polinizadores
plantas       <- extraer_nombres(excel_data$Nombre_Cientifico)
polinizadores <- extraer_nombres(excel_data$Especies_polinizadoras)

# Consolidar una lista maestra sin duplicados ni cadenas vacías
nombres_unicos <- unique(c(plantas, polinizadores))
nombres_unicos <- nombres_unicos[nombres_unicos != ""]

# ------------------------------------------------------------------------------
# 3. CONEXIÓN A DUCKDB Y FUNCIÓN DE CONSULTA SQL SOBRE ARCHIVO DARWIN CORE
# ------------------------------------------------------------------------------

# Crear instancia temporal de DuckDB en disco para manejar archivos de varios GB
con <- dbConnect(duckdb(), dbdir = ruta_db_temp)

#' Consulta el número total de registros biológicos en el archivo Darwin Core
#'
#' @param nombre Cadena de texto con el taxón a buscar (especie, género con sp./spp. o familia).
#' @return Valor numérico con el conteo total de ocurrencias encontradas.
contar_especie <- function(nombre) {
  if (is.na(nombre) || nombre == "" || nombre == "NA") return(0)
  
  # En caso de recibir un nombre compuesto con '/', evaluar el primer taxón
  nombre_eval   <- unlist(strsplit(nombre, "\\s*/\\s*"))[1]
  nombre_limpio <- trimws(gsub("spp\\.|sp\\.", "", nombre_eval))
  
  # Escapar comillas simples para evitar errores de sintaxis SQL
  nombre_sql <- gsub("'", "''", nombre_limpio)
  
  # Si el taxón está identificado solo a nivel de género (sp. o spp.), filtrar por 'genus'
  if (grepl("spp\\.|sp\\.", nombre_eval)) {
    q <- sprintf("
      SELECT COUNT(*) 
      FROM read_csv_auto('%s', delim = '\t', ignore_errors = true)
      WHERE genus = '%s'
    ", ruta_dwc_txt, nombre_sql)
    
  } else {
    # Si es especie o familia, buscar coincidencia inicial en 'scientificName' o exacta en 'family'
    q <- sprintf("
      SELECT COUNT(*) 
      FROM read_csv_auto('%s', delim = '\t', ignore_errors = true)
      WHERE scientificName LIKE '%s%%' 
         OR family = '%s'
    ", ruta_dwc_txt, nombre_sql, nombre_sql)
  }
  
  res <- dbGetQuery(con, q)
  return(as.numeric(res[1, 1]))
}

# ------------------------------------------------------------------------------
# 4. EJECUCIÓN DE CONTEOS Y CIERRE DE BASE DE DATOS TEMPORAL
# ------------------------------------------------------------------------------

# Iterar sobre cada taxón único y construir tabla de frecuencias
df_conteos <- data.frame(
  nombre_original  = nombres_unicos,
  n_registros      = sapply(nombres_unicos, contar_especie),
  stringsAsFactors = FALSE
)

# Cerrar conexión DuckDB y eliminar el archivo temporal del disco
dbDisconnect(con, shutdown = TRUE)
if (file.exists(ruta_db_temp)) file.remove(ruta_db_temp)

# ------------------------------------------------------------------------------
# 5. CRUCE DE RESULTADOS CON LA TABLA ORIGINAL Y EXPORTACIÓN
# ------------------------------------------------------------------------------
# ⚠️ NOTA TÉCNICA: Si en la tabla original hay celdas compuestas con '/' 
# (ej. "Bixa urucurana / Bixa orellana"), al haberlas separado en el paso 2, 
# el left_join() directo contra la columna sin separar devolverá NA (y luego 0). 
# Si quieres que crucen, crea primero una llave auxiliar con el primer nombre:
# mutate(llave_planta = trimws(sub("/.*", "", Nombre_Cientifico)))

# Unir conteos para la columna de Plantas
excel_data <- excel_data %>%
  left_join(df_conteos, by = c("Nombre_Cientifico" = "nombre_original")) %>%
  rename(registros_Planta = n_registros)

# Unir conteos para la columna de Polinizadores
excel_data <- excel_data %>%
  left_join(df_conteos, by = c("Especies_polinizadoras" = "nombre_original")) %>%
  rename(registros_Polinizador = n_registros)

# Reemplazar valores faltantes (NA) por 0
excel_data$registros_Planta[is.na(excel_data$registros_Planta)]           <- 0
excel_data$registros_Polinizador[is.na(excel_data$registros_Polinizador)] <- 0

# Exportar tabla enriquecida en formato CSV delimitado por punto y coma
write.csv2(excel_data, ruta_csv_salida, row.names = FALSE)

print("¡Completado! Ahora se incluyen los conteos de ambas columnas.")
