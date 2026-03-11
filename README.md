# What is this project?

This project automates the creation of maps to visualize French legislative election results since 1848. Those maps cover the average result of an area in hexbinned form.
Already generated maps can be found in `/out`.
If you want to run the code yourself, you have to download the geodata. For more infos view below.

# Source of data

- The election data comes from Julia Cagé and Thomas Piketty (2023), Une histoire du conflit politique. Élections et inégalités sociales en France, 1789-2022, Paris, Le Seuil: https://www.unehistoireduconflitpolitique.fr/download.html

- The geo data of french communes comes from: https://data.geopf.fr/telechargement/download/ADMIN-EXPRESS/ADMIN-EXPRESS_4-0__GPKG_WGS84G_FRA_2026-02-16/ADMIN-EXPRESS_4-0__GPKG_WGS84G_FRA_2026-02-16.7z . The necessary file can be found under `/ADMIN-EXPRESS_4-0__GPKG_WGS84G_FRA_2026-02-16/ADMIN-EXPRESS/1_DONNEES_LIVRAISON_2026-02-00112/ADE_4-0_GPKG_WGS84G_FRA-ED2026-02-16/ADE_4-0_GPKG_WGS84G_FRA-ED2026-02-16.gpkg`. To use it in the project save it in `/data/geo` as `france.gpkg`.
