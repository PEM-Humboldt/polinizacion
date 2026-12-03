# ==============================================================================
# TÍTULO: Redes Bipartitas de Interacción Planta–Polinizador (Simple y Ponderada)
# DESCRIPCIÓN: Este script construye y exporta dos visualizaciones de redes 
#              ecológicas bipartitas a partir de registros de visitas florales:
#              - GRAFO A (Topología base): Muestra la estructura de conexiones 
#                entre cultivos/plantas y especies polinizadoras, escalando el 
#                tamaño de los nodos según su grado (número de interacciones).
#              - GRAFO B (Ponderado por distancia de forrajeo): Incorpora la 
#                distancia estimada de vuelo en los enlaces (aristas), variando 
#                simultáneamente el grosor y la intensidad de color de cada unión.
# ==============================================================================

# ------------------------------------------------------------------------------
# 0. CARGA DE LIBRERÍAS
# ------------------------------------------------------------------------------
library(dplyr)    # Limpieza, transformación y deduplicación de tablas
library(stringr)  # Estandarización de cadenas de texto y espacios
library(igraph)   # Construcción de objetos de red y cálculo de métricas (grado)
library(ggraph)   # Motor gráfico basado en ggplot2 para redes y grafos
library(ggplot2)  # Personalización de temas, escalas y exportación de figuras
library(ggrepel)  # Posicionamiento automático de etiquetas sin solapamiento

# ------------------------------------------------------------------------------
# 1. CONFIGURACIÓN DE RUTAS DE ENTRADA Y SALIDA
# ------------------------------------------------------------------------------
ruta_csv_entrada   <- "ruta/a/archivo/Abejas_cultivos.csv"
ruta_png_simple    <- "ruta/a/carpeta/salida/grafo_polinizadores_simple.png"
ruta_png_distancia <- "ruta/a/carpeta/salida/grafo_polinizadores_distancia.png"

# ------------------------------------------------------------------------------
# 2. IMPORTACIÓN Y LIMPIEZA DE INTERACCIONES
# ------------------------------------------------------------------------------
datos <- read.csv(ruta_csv_entrada, sep = ";", stringsAsFactors = FALSE)

# Estandarizar nombres, convertir la distancia decimal con coma a formato numérico 
# y eliminar registros incompletos o pares planta-polinizador duplicados
interacciones <- datos %>%
  transmute(
    planta      = str_squish(as.character(Nombre_Comun)),
    polinizador = str_squish(as.character(`Especies_polinizadoras`)),
    grupo       = str_squish(as.character(`Grupo_de_Polinizador`)),
    distancia   = as.numeric(gsub(",", ".", as.character(Distancia)))
  ) %>%
  filter(
    !is.na(planta),
    !is.na(polinizador),
    planta != "",
    polinizador != ""
  ) %>%
  distinct(planta, polinizador, .keep_all = TRUE)

# ------------------------------------------------------------------------------
# 3. CONSTRUCCIÓN DE TABLAS DE NODOS, ARISTAS Y OBJETO GRAFO (IGRAPH)
# ------------------------------------------------------------------------------

# Tabla de vértices (nodos): clasifica cada entidad única como Planta o Polinizador
nodos <- bind_rows(
  interacciones %>% distinct(name = planta)      %>% mutate(tipo = "Planta"),
  interacciones %>% distinct(name = polinizador) %>% mutate(tipo = "Polinizador")
) %>%
  distinct(name, .keep_all = TRUE)

# Tabla de enlaces (aristas): conecta cada planta con su polinizador e incluye peso
aristas <- interacciones %>%
  select(
    from = planta,
    to   = polinizador,
    distancia
  )

# Ensamblar objeto grafo no dirigido y marcar atributo bipartito ('type')
g <- graph_from_data_frame(d = aristas, vertices = nodos, directed = FALSE)
V(g)$type <- V(g)$tipo == "Polinizador"

# ==============================================================================
# GRAFO A: RED TOPOLÓGICA SIMPLE (ENLACES UNIFORMES)
# ==============================================================================

# Fijar semilla aleatoria para que el algoritmo de distribución espacial (Fruchterman-Reingold)
# genere exactamente la misma disposición de nodos en cada ejecución
set.seed(123)

p_simple <- ggraph(g, layout = "fr") +
  
  # Aristas uniformes en gris suave
  geom_edge_link(
    color     = "gray70",
    alpha     = 0.4,
    linewidth = 0.4
  ) +
  
  # Nodos coloreados por grupo funcional y escalados por número de conexiones (grado)
  geom_node_point(
    aes(fill = tipo, size = degree(g)),
    shape = 21,
    color = "black",
    alpha = 0.9
  ) +
  
  # Etiquetas repelentes para evitar superposición de texto
  geom_node_text(
    aes(label = name),
    repel = TRUE,
    size  = 3,
    color = "black",
    alpha = 0.9
  ) +
  
  # Paleta semántica (verde = flora, naranja = polinizadores)
  scale_fill_manual(
    values = c("Planta" = "#2E7D32", "Polinizador" = "#E67E22"),
    name   = "Tipo: "
  ) +
  
  scale_size_continuous(
    range = c(3, 8),
    name  = "Conexiones: "
  ) +
  
  theme_void() + 
  theme(
    plot.background   = element_rect(fill = "white", color = "white"),
    panel.background  = element_rect(fill = "white", color = NA),
    legend.background = element_rect(fill = "white", color = NA),
    legend.text       = element_text(color = "black"),
    legend.title      = element_text(color = "black", face = "bold"),
    legend.position   = "bottom",
    legend.box        = "horizontal",
    plot.margin       = unit(c(1, 1, 1, 1), "cm")
  )

# Exportar grafo topológico en alta resolución (300 DPI)
ggsave(
  filename = ruta_png_simple,
  plot     = p_simple,
  width    = 11,
  height   = 10,
  dpi      = 300,
  bg       = "white"
)

# ==============================================================================
# GRAFO B: RED PONDERADA POR DISTANCIA DE FORRAJEO (GROSOR Y COLOR)
# ==============================================================================

# Reutilizar la misma semilla para mantener exactamente la misma geometría de nodos
# y facilitar la comparación visual directa con el Grafo A
set.seed(123)

p_distancia <- ggraph(g, layout = "fr") +
  
  # Enlaces dinámicos: el grosor y el tono azul aumentan con la distancia de vuelo
  geom_edge_link(
    aes(
      edge_width = distancia, 
      edge_color = distancia
    ),
    alpha = 0.8
  ) +
  
  scale_edge_width_continuous(
    range = c(0.4, 2.5),
    name  = "Distancia de forrajeo"
  ) +
  
  scale_edge_color_gradient(
    low  = "gray80", 
    high = "#1F618D",
    name = "Distancia de forrajeo"
  ) +
  
  # Unificar las leyendas de grosor y color en un solo bloque visual
  guides(
    edge_width = "legend",
    edge_color = "legend"
  ) +
  
  # Nodos y etiquetas idénticos al Grafo A
  geom_node_point(
    aes(fill = tipo, size = degree(g)),
    shape = 21,
    color = "black",
    alpha = 0.9
  ) +
  
  geom_node_text(
    aes(label = name),
    repel = TRUE,
    size  = 3,
    color = "black",
    alpha = 0.9
  ) +
  
  scale_fill_manual(
    values = c("Planta" = "#2E7D32", "Polinizador" = "#E67E22"),
    name   = "Tipo: "
  ) +
  
  scale_size_continuous(
    range = c(3, 8),
    name  = "Conexiones: "
  ) +
  
  theme_void() + 
  theme(
    plot.background   = element_rect(fill = "white", color = "white"),
    panel.background  = element_rect(fill = "white", color = NA),
    legend.background = element_rect(fill = "white", color = NA),
    legend.text       = element_text(color = "black"),
    legend.title      = element_text(color = "black", face = "bold"),
    legend.position   = "bottom",
    legend.box        = "horizontal",
    plot.margin       = unit(c(1, 1, 1, 1), "cm")
  )

# Exportar grafo ponderado en alta resolución (300 DPI)
ggsave(
  filename = ruta_png_distancia,
  plot     = p_distancia,
  width    = 11,
  height   = 10,
  dpi      = 300,
  bg       = "white"
)

