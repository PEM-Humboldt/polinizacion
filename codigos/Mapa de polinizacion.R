# ==============================================================================
# TÍTULO: Alineación, Recorte Nacional y Panel Cartográfico de Modelos (SDM)
# DESCRIPCIÓN: Este script carga múltiples modelos de distribución de especies 
#              (.asc o .tif), alinea sus extensiones y resoluciones usando el 
#              primer ráster como plantilla, los apila en un objeto multicapa 
#              (SpatRaster), los recorta al límite oficial de Colombia (GADM) y 
#              exporta un panel comparativo de 2x2 en alta resolución (.png).
# ==============================================================================

# ------------------------------------------------------------------------------
# 0. CARGA DE LIBRERÍAS
# ------------------------------------------------------------------------------
library(terra)    # Procesamiento espacial de datos ráster y apilamiento multicapa
library(geodata)  # Descarga directa de límites administrativos globales (GADM)

# ------------------------------------------------------------------------------
# 1. CONFIGURACIÓN DE RUTAS DE ENTRADA Y SALIDA
# ------------------------------------------------------------------------------
dir_modelos   <- "ruta/a/carpeta/Modelos_Polinizadores"
ruta_guardado <- "ruta/a/carpeta/salida/Mapa_Eulaema_Colombia.png"

# ------------------------------------------------------------------------------
# 2. CARGA Y ALINEACIÓN ESPACIAL DE LOS RÁSTERS
# ------------------------------------------------------------------------------

# Listar todos los archivos de modelos en formato ASCII (.asc) o GeoTIFF (.tif)
archivos <- list.files(
  path       = dir_modelos, 
  pattern    = "\\.(asc|tif)$", 
  full.names = TRUE
)

if (length(archivos) == 0) {
  stop("❌ No se encontraron archivos .asc o .tif en la carpeta especificada.")
}

# Cargar cada modelo individualmente como objeto SpatRaster dentro de una lista
lista_rasters <- lapply(archivos, rast)

# Usar el primer ráster como plantilla de referencia para extensión y resolución
raster_ref <- lista_rasters[[1]]

# Verificar y alinear cada modelo a la cuadrícula exacta de 'raster_ref'
# Nota: Se usa method = "near" (vecino más cercano) para preservar valores binarios (0/1)
lista_alineada <- lapply(lista_rasters, function(r) {
  if (!ext(r) == ext(raster_ref) || !all(res(r) == res(raster_ref))) {
    return(resample(r, raster_ref, method = "near"))
  } else {
    return(r)
  }
})

# ------------------------------------------------------------------------------
# 3. APILAMIENTO MULTICAPA (STACK) Y ETIQUETADO DE ESPECIES
# ------------------------------------------------------------------------------

# Consolidar los modelos alineados en un único objeto SpatRaster multicapa
rasters_stack <- rast(lista_alineada)

# Extraer nombres científicos limpios eliminando rutas, sufijos de algoritmo y extensiones
nombres_especies     <- gsub("_10_MAXENT.*|\\.asc|\\.tif", "", basename(archivos))
names(rasters_stack) <- nombres_especies

# ------------------------------------------------------------------------------
# 4. DESCARGA DEL LÍMITE NACIONAL Y RECORTE ESPACIAL
# ------------------------------------------------------------------------------

# Descargar el contorno nacional de Colombia (nivel 0) en carpeta temporal
colombia <- gadm(country = "COL", level = 0, path = tempdir())

# Reproyectar el polígono vectorial si su Sistema de Coordenadas (CRS) difiere del stack
if (crs(rasters_stack) != crs(colombia)) {
  colombia <- project(colombia, crs(rasters_stack))
}

# Recortar todas las capas simultáneamente (ajuste de extensión + máscara poligonal)
stack_colombia_crop  <- crop(rasters_stack, colombia)
stack_colombia_final <- mask(stack_colombia_crop, colombia)

# ------------------------------------------------------------------------------
# 5. VISUALIZACIÓN EN PANTALLA Y EXPORTACIÓN DEL PANEL 2x2 (300 DPI)
# ------------------------------------------------------------------------------

# Vista previa rápida en el visor de RStudio (0 = gris claro, 1 = azul intenso)
plot(
  stack_colombia_final, 
  nc  = 2, 
  nr  = 2, 
  col = c("#E0E0E0", "#2B83BA")
)

# Cerrar cualquier dispositivo gráfico previo que haya quedado abierto en memoria
while (!is.null(dev.list())) dev.off()

# Inicializar dispositivo de salida PNG en alta resolución (10x8 pulgadas a 300 DPI)
png(
  filename = ruta_guardado, 
  width    = 10, 
  height   = 8, 
  units    = "in", 
  res      = 300
)

# Dibujar panel comparativo de 2 filas x 2 columnas (0 = gris claro, 1 = verde bosque)
plot(
  stack_colombia_final, 
  nc  = 2, 
  nr  = 2, 
  col = c("gray90", "forestgreen")
)

# Cerrar el dispositivo gráfico para volcar y guardar el archivo en disco
dev.off()
