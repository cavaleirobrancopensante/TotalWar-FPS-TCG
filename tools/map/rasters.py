"""Relief of the land and depth of the sea -> Mercator tiles (data/map/relief.pack), and the sea mask (sea.pack)."""
import io, sys
import numpy as np, tifffile
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from common import *
import vectors
Image.MAX_IMAGE_PIXELS = None
W, H = 21600, 10800
LV = {1: 2048, 3: 1024, 5: 672}     # pixels across one tile at each level
GUT = 2

def webp(a, q):
    b = io.BytesIO(); Image.fromarray(a).save(b, "WEBP", quality=q, method=5); return b.getvalue()

def rings(land, sx, sy, im, fill):
    d = ImageDraw.Draw(im)
    for g in land:
        for p in vectors.polys(g):
            a = np.asarray(p.exterior.coords) * (sx, sy)
            d.polygon([tuple(v) for v in a], fill=fill)

def main():
    land, lakes, isles = [vectors.wrap(k) for k in vectors.load_gshhs()]
    # sea mask, 8192 x 8192 Mercator, one bit a cell, 1 = water a ship can use
    N = 8192
    im = Image.new("L", (N, N), 255); rings(land, N, N, im, 0)
    d = ImageDraw.Draw(im)
    straits = [  # narrow waters the grid would otherwise close
        [(26.0, 40.0), (26.4, 40.2), (26.75, 40.45), (27.5, 40.7)], [(28.9, 40.9), (29.0, 41.03), (29.07, 41.1), (29.15, 41.3)],
        [(32.3, 31.5), (32.31, 30.7), (32.45, 30.3), (32.56, 29.9), (32.5, 29.5)], [(-79.95, 9.6), (-79.9, 9.25), (-79.67, 9.08), (-79.5, 8.7)],
        [(12.2, 56.4), (12.65, 56.0), (12.75, 55.7), (12.7, 55.3)], [(10.8, 55.9), (10.95, 55.35), (10.9, 54.7)], [(-6.3, 35.95), (-5.6, 35.95), (-5.0, 36.0)],
        [(15.55, 38.4), (15.65, 38.2), (15.5, 37.8)], [(-68.3, -52.4), (-69.6, -52.5), (-70.6, -52.9), (-70.9, -53.6), (-71.6, -53.9), (-73.2, -53.1), (-75.0, -52.5)],
        [(43.2, 12.9), (43.4, 12.55), (43.8, 12.3)], [(103.3, 1.3), (103.8, 1.18), (104.4, 1.3)], [(130.7, 34.1), (130.95, 33.93), (131.3, 33.95)], [(36.3, 44.9), (36.6, 45.2), (36.7, 45.6)],
        [(120.2, 14.2), (120.55, 14.35), (120.85, 14.52)], [(-122.8, 37.75), (-122.45, 37.81), (-122.35, 37.72)], [(4.2, 52.0), (4.35, 51.9)], [(-43.15, -23.1), (-43.15, -22.85)], [(-9.5, 38.65), (-9.2, 38.68)]]
    for s in straits:
        a = np.array(s); x, y = merc(a[:, 0], a[:, 1]); d.line([(u * N, v * N) for u, v in zip(x, y)], fill=255, width=3)
    sea = np.asarray(im) > 127
    lab, n = nd.label(sea, np.ones((3, 3)))          # only the one connected ocean
    big = np.argmax(np.bincount(lab.ravel())[1:]) + 1
    sea = lab == big
    print("sea share", sea.mean())
    write_pack(OUT + "/sea.pack", {(0, 0, 0): np.packbits(sea, bitorder="little").tobytes()})
    np.save("/tmp/sea.npy", sea)

    if "sea" in sys.argv: return
    m = Image.new("L", (W, H), 0)
    dd = ImageDraw.Draw(m)
    for g in land:
        for p in vectors.polys(g):
            a = np.asarray(p.exterior.coords); lon = a[:, 0] * W
            lat = np.degrees(2 * np.arctan(np.exp((0.5 - a[:, 1]) * 2 * np.pi)) - np.pi / 2)
            dd.polygon([tuple(v) for v in np.stack([lon, (90 - lat) / 180 * H], 1)], fill=255)
    lm = np.asarray(m) > 0
    print("mask"); sys.stdout.flush()
    g = tifffile.imread(NER + "GRAY_HR_SR_OB/GRAY_HR_SR_OB.tif")
    wet = ~nd.binary_dilation(lm, iterations=2) & (g < 116)   # paler than any shelf = an islet, not water
    near = nd.distance_transform_edt(~wet, return_distances=False, return_indices=True)
    depth = g[near[0], near[1]]; del near, g
    print("depth range", np.percentile(depth, [0.5, 50, 99.5]))
    lo, hi = 76.0, 110.0
    depth = np.clip((depth.astype(np.float32) - lo) / (hi - lo) * 255, 0, 255).astype(np.uint8)
    rgb = tifffile.memmap(NER + "NE2_HR_LC_SR/NE2_HR_LC_SR.tif", mode="r")
    print("sources ready"); sys.stdout.flush()
    items, total = {}, 0
    for z, S in LV.items():
        n = 1 << z
        red = max(1, int(W / (S * n)))                 # shrink first, so small levels do not sparkle
        if red > 1:
            hh, ww = H // red, W // red
            D = depth[:hh * red, :ww * red].reshape(hh, red, ww, red).mean((1, 3)).astype(np.uint8)
            C = np.stack([np.asarray(rgb[:hh * red, :ww * red, c]).reshape(hh, red, ww, red).mean((1, 3)).astype(np.uint8) for c in range(3)], 2)
        else: D, C = depth, rgb
        h, w = D.shape
        for ty in range(n):
            v = (ty + (np.arange(-GUT, S + GUT) + 0.5) / S) / n
            lat = np.degrees(2 * np.arctan(np.exp((0.5 - v) * 2 * np.pi)) - np.pi / 2)
            fy = np.clip((90 - lat) / 180 * h - 0.5, 0, h - 1.001)
            y0, y1 = int(fy.min()), min(h, int(fy.max()) + 2)
            for tx in range(n):
                fx = (tx + (np.arange(-GUT, S + GUT) + 0.5) / S) / n * w - 0.5
                xi = np.floor(fx).astype(int); x0 = xi.min(); cols = np.arange(x0, xi.max() + 2) % w
                gy, gx = np.meshgrid(fy - y0, fx - x0, indexing="ij")
                Dd = nd.map_coordinates(D[y0:y1][:, cols], [gy, gx], order=1, mode="nearest")
                items[(z, tx, ty * 2)] = webp(Dd, 72)     # even rows: sea; odd rows: land
                sub = np.asarray(C[y0:y1])[:, cols]
                if (sub.min(2) < 250).any():
                    Cc = np.stack([nd.map_coordinates(sub[:, :, c], [gy, gx], order=1, mode="nearest") for c in range(3)], 2)
                    items[(z, tx, ty * 2 + 1)] = webp(Cc, 78)
        print("relief level", z, round(sum(len(b) for b in items.values()) / 1e6, 1), "MB"); sys.stdout.flush()
    write_pack(OUT + "/relief.pack", items, compress=False)

if __name__ == "__main__": main()
