# Earth global elevation import — coarse development dataset

NOAA ETOPO 2022 v1, 60 arc-second ice surface GeoTIFF, supplies globally gridded land elevation and bathymetry. This is a coarse bare-earth relief source, not a land-cover mask or walkable 30 m terrain. EGM2008 heights are not yet converted to SunRacer's reference sphere.

Sources: https://www.ncei.noaa.gov/products/etopo-global-relief-model ; https://essd.copernicus.org/articles/17/1835/2025/ ; https://doi.org/10.25921/fd45-gt74. Review NOAA and contributing-source terms and attribution before redistributing derived game assets. Do not commit the source raster or packs.

From the repository root, reuse the existing numpy/rasterio venv:

    ~/.venvs/sunracer-terrain/bin/python scripts/import_global_earth.py --self-test
    mkdir -p ~/.cache/sunracer/etopo
    curl --fail --location --continue-at - --output ~/.cache/sunracer/etopo/ETOPO_2022_v1_60s_N90W180_surface.tif https://www.ngdc.noaa.gov/mgg/global/relief/ETOPO2022/data/60s/60s_surface_elev_gtif/ETOPO_2022_v1_60s_N90W180_surface.tif
    ~/.venvs/sunracer-terrain/bin/python scripts/import_global_earth.py --source ~/.cache/sunracer/etopo/ETOPO_2022_v1_60s_N90W180_surface.tif --max-level 5

The download is about 444 MiB; source float32 array is about 0.94 GB plus transient mask/overhead. Levels 0–5 produce 8,190 tiles, 35,675,640 bytes of uncompressed packs (~34 MiB), plus manifest. Level 5 is deliberately coarse; even its highest detail is only appropriate for distant terrain, not walking. To experiment with more detail choose a new --output directory; allowed levels 0–7. No credentials or TLS bypass required. If downloading fails, acquire the exact NOAA file elsewhere and use --source. An existing output is not overwritten.

Format: 6 packed files per level, filename L00_px.bin etc. At level L, each face has 2^L tiles per axis. Tile (i,j) begins at byte offset (j * 2^L + i) * 4356; samples are 33x33 row-major signed little-endian int32 decimetres, including both edges, no-data -2147483648. The face projection matches SurfaceCoordinates. Same-face neighbors, shared cube-edge directions and aligned parent/child vertices use the same source sample. Longitude wraps periodically, poles use longitude zero and nearest available source row. Bilinear source resampling is independent of the runtime triangle interpolator. Missing corners are explicitly encoded, not substituted with sea level.

Manifest lists format, body, revision, datum, source SHA256, pack sizes and hashes, missing sample counts and attribution. The revision identifies the supplied file and resampling algorithm, not a verified NOAA checksum. The importer validates shape, geographic CRS and affine transform; it does not independently authenticate the source file. Output is staged outside the checkout and published on successful conversion. These packs are not yet loaded by the server or client. The original arrival DEM and generated assets remain unchanged. No new deployment, data downloads, terrain collision, land/water inference or global movement is introduced. Future reader must validate manifest, bound cache and I/O outside simulation ticks; provider/client seam and datum conversion remain pending.

## 2026-12-03 — ETOPO compound CRS compatibility

- Owner downloaded the 444 MiB NOAA source but the metadata gate rejected it before conversion. NOAA documents horizontal EPSG:4326 and vertical EPSG:3855; the importer now accepts their compound EPSG:9518 in addition to plain EPSG:4326. The exact local metadata has not yet been inspected, so the suspected CRS mismatch is not confirmed. Raster band count, dimensions and affine geometry checks remain strict; errors now report actual CRS, dimensions, transform and bounds. Added metadata self-test for both valid CRSs and invalid CRS/shape/transform. No changes to tile format, datum, existing assets or runtime. Real import and repository tests remain pending.
