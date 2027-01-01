# Map tools

These scripts turn free map data into the tiles the game reads (`data/map/`). The game does not need them to run.

1. Get the sources into one folder and point `MAP_SRC` at it:
   - `pip download basemap-data-hires==2.0.0` and unzip it to `bm/x` (GSHHG full-resolution shorelines)
   - `git clone https://github.com/nvkelso/natural-earth-vector` and `https://github.com/nvkelso/natural-earth-raster`
2. `pip install numpy scipy pillow shapely mapbox_earcut pyshp tifffile imagecodecs zstandard`
3. Run `vectors.py`, then `rasters.py`, then `places.py`.

Everything is in the Mercator projection, the one sea charts use: 0..1 across the world, y downwards.
See `CREDITS.md` for licences.
