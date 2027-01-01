"""Shared helpers for the map tools. Set MAP_SRC to the folder holding the source data (see README.md here)."""
import os, struct, math
import numpy as np, zstandard
SRC = os.environ.get("MAP_SRC", "/home/claude/src")
OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../data/map"))
GSHHS = SRC + "/bm/x/mpl_toolkits/basemap_data/"
NEV = SRC + "/natural-earth-vector/"
NER = SRC + "/natural-earth-raster/10m_rasters/"
MAXLAT = 85.05112878

def merc(lon, lat):
    """Longitude, latitude -> Mercator world square, 0..1 (y down)."""
    lat = np.clip(lat, -MAXLAT, MAXLAT)
    x = np.asarray(lon) / 360.0 + 0.5
    y = 0.5 - np.log(np.tan(np.pi / 4 + np.radians(lat) / 2)) / (2 * np.pi)
    return x, y

def write_pack(path, items, compress=True):
    """items: {(z,x,y): bytes}. File: 'MPK1', count, then count*(key, offset, size, rawsize), then blobs."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    c = zstandard.ZstdCompressor(level=19)
    keys = sorted(items)
    off = 8 + 16 * len(keys)
    head, blobs = [], []
    for (z, x, y) in keys:
        raw = items[(z, x, y)]
        b = c.compress(raw) if compress else raw
        head.append(struct.pack("<IIII", (z << 24) | (x << 12) | y, off, len(b), len(raw)))
        blobs.append(b)
        off += len(b)
    with open(path, "wb") as f:
        f.write(b"MPK1" + struct.pack("<I", len(keys)) + b"".join(head) + b"".join(blobs))
    print(path, len(keys), "tiles", round(off / 1e6, 1), "MB")
