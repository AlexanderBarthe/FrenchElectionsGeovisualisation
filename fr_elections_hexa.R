library(tidyverse)
library(sf)
library(giscoR)

# Constants
hex_bin_amount <- 70
col_right <- "#2166ac"
col_center <- "#f7f7f7"
col_left <- "#b2182b"

# Define dirs
csv_dir <- "data/leg_elections"
out_dir <- "out/maps-hexa_jpg"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

# Load static rsc
commune_points <- st_read("data/geo/france.gpkg", layer = "chef_lieu_de_commune", quiet = TRUE)
france_map <- gisco_get_nuts(country = "FR", year = "2021", nuts_level = 1, epsg = 4326)

# Vectors of relevant rows and their weight
vote_cols_req <- c("pvoteG", "pvoteCG", "pvoteC", "pvoteCD", "pvoteD")
party_pos <- c(pvoteG = 1, pvoteCG = 0.5, pvoteC = 0, pvoteCD = -0.5, pvoteD = -1)

# Load all elections
files <- list.files(csv_dir, pattern = "\\.csv$", full.names = TRUE)
if (length(files) == 0) stop("No CSV-Files found in folder '", csv_dir)

# Transform commune points
commune_points <- commune_points %>%
  mutate(code_insee_de_la_commune = as.character(code_insee_de_la_commune)) %>%
  st_transform(st_crs(france_map))

# Define 10 biggest cities of france with their coordinates
big_cities <- data.frame(
  name = c("Paris", "Marseille", "Lyon", "Toulouse", "Nice", "Nantes", "Montpellier", "Strasbourg", "Bordeaux", "Lille"),
  lat = c(48.8566, 43.2965, 45.7640, 43.6047, 43.7102, 47.2184, 43.6108, 48.5734, 44.8378, 50.6292),
  lon = c(2.3522, 5.3698, 4.8357, 1.4442, 7.2620, -1.5536, 3.8767, 7.7521, -0.5792, 3.0573),
  v_pos = c(-0.7, -0.7, -0.7, 1.7, -0.7, 1.7, -0.7, -0.7, 1.7, 1.7)
)
cities_sf <- st_as_sf(big_cities, coords = c("lon", "lat"), crs = 4326)

# For each election file
for (f in files) {
  cat("Rendering:", f, "\n")
  tryCatch({
    election <- read.csv(f, stringsAsFactors = FALSE)
    
    # Check for valid format
    missing_cols <- setdiff(vote_cols_req, names(election))
    if (length(missing_cols) > 0) {
      warning("File ", basename(f), " skipped (missing cols): ", paste(missing_cols, collapse = ", "))
      next
    }
    
    # Calculate scores
    vote_matrix <- as.matrix(election[, vote_cols_req])
    election$score <- vote_matrix %*% party_pos[vote_cols_req]
    
    scores_df <- election %>%
      mutate(codecommune = str_pad(as.character(codecommune), width = 5, side = "left", pad = "0")) %>%
      select(codecommune, score)
    
    # Join over commune_points
    cp2 <- commune_points %>% 
      left_join(scores_df, by = c("code_insee_de_la_commune" = "codecommune"))
    
    prop_matched <- sum(!is.na(cp2$score)) / nrow(cp2)
    
    if (prop_matched < 0.9) {
      # Fallback: Match over last 5 chars
      cp2 <- commune_points %>%
        mutate(insee_suffix = str_sub(code_insee_de_la_commune, -5)) %>%
        left_join(scores_df, by = c("insee_suffix" = "codecommune"))
    }
    
    # Prepare data, remove NAs
    cp2_clean <- cp2 %>% 
      filter(!is.na(score)) %>%
      mutate(
        x = st_coordinates(.)[,1],
        y = st_coordinates(.)[,2]
      ) %>%
      st_drop_geometry()
    
    if(nrow(cp2_clean) == 0) {
      warning("No available data for file ", basename(f))
      next
    }
    
    # Create plot
    p <- ggplot() +
      # Background
      geom_sf(data = france_map, fill = "grey85", color = NA) +
      
      # Draw hexagons based on avg score
      stat_summary_hex(
        data = cp2_clean, 
        aes(x = x, y = y, z = score),
        fun = mean,
        bins = hex_bin_amount,
        color = "grey90",
        size = 0.05
      ) +
      
      # Draw color scale
      scale_fill_gradient2(
        low = col_right,
        mid = col_center,
        high = col_left, 
        midpoint = 0, 
        na.value = NA,
        name = "Politische Ausrichtung",
        limits = c(-1, 1),
        breaks = c(-1, 0, 1),
        labels = c("rechts", "ausgeglichen", "links"),
        oob = scales::squish,
        guide = guide_colorbar( # Hide break points
          ticks = FALSE,
          barwidth = unit(0.5, "cm"),
          barheight = unit(5, "cm"),
          draw.ulim = FALSE, 
          draw.llim = FALSE,
          nbin = 300,
        )
      ) +
      
      # Draw region borders
      geom_sf(data = france_map, fill = NA, color = "grey40", size = 0.2) + 
      geom_sf_text(
        data = france_map, 
        aes(label = NAME_LATN),
        size = 2.5,
        fontface = "bold",
        color = "grey20",
        check_overlap = TRUE
      ) +
      
      # Draw cities
      geom_sf(data = cities_sf, color = "grey40", size = 1.2) +
      
      geom_text(
        data = big_cities,
        aes(x = lon, y = lat, label = name, vjust = v_pos),
        size = 2.2,
        fontface = "bold",
        color = "grey40",
        check_overlap = TRUE
      ) +
      
      # Focus on french main land
      coord_sf(xlim = c(-5, 10.5), ylim = c(41, 51.5), expand = FALSE) +
      
      # Define theme
      theme_void() +
      theme(
        panel.background = element_rect(fill = "grey85", color = NA),
        plot.background  = element_rect(fill = "grey85", color = NA),
        legend.position = "right",
        legend.margin = margin(0, 20, 0, 0),
        legend.ticks = element_blank(),
        legend.ticks.length = unit(0, "pt")
      )
    
    # Save file
    outname <- file.path(out_dir, paste0(tools::file_path_sans_ext(basename(f)), ".jpg"))
    ggsave(outname, plot = p, width = 10, height = 7, dpi = 200, device = "jpeg")
    cat(" -> Saved:", outname, "\n\n")
    
  }, error = function(e) {
    message("Error while savinf file ", basename(f), ": ", e$message, "\n")
  })
}

cat("Done. Directory:", normalizePath(out_dir), "\n")
