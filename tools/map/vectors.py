"""Coasts, lakes and rivers -> triangulated vector tiles (data/map/vector.pack) and the old charts (old.pack)."""
import sys, struct, time
import numpy as np, shapely, mapbox_earcut as earcut
from shapely.geometry import Polygon, LineString, box
import shapefile
from common import *

LEVELS = (1, 3, 5, 7)
MARGIN = 0.02            # tiles overlap a little, so lines never stop at an edge
Q = 60000.0              # steps across a tile with its margins
TOL = {1: 0.5 / 4096, 3: 0.5 / 16384, 5: 0.5 / 65536, 7: 1.9e-6}
MINAREA = {1: 6e-7, 3: 4e-8, 5: 2.5e-9, 7: 1e-10}

def load_gshhs():
    data = np.memmap(GSHHS + "gshhs_f.dat", dtype="<f4", mode="r")
    land, lakes, isles = [], [], []
    for ln in open(GSHHS + "gshhsmeta_f.dat"):
        p = ln.split()
        typ, area, n, start, nb = int(p[0]), float(p[1]), int(p[2]), int(p[5]), int(p[6])
        a = np.array(data[start // 4:(start + nb) // 4], dtype=np.float64).reshape(-1, 2)
        if len(a) < 4: continue
        x, y = merc(a[:, 0], a[:, 1])
        pts = np.stack([x, y], 1)
        g = Polygon(pts)
        if not g.is_valid: g = shapely.make_valid(g)
        (land if typ in (1, 5) else lakes if typ == 2 else isles if typ == 3 else []).append(g)
    return land, lakes, isles

def polys(g):
    if g.is_empty: return []
    if g.geom_type == "Polygon": return [g]
    if hasattr(g, "geoms"): return [q for h in g.geoms for q in polys(h)]
    return []

def lines(g):
    if g.is_empty: return []
    if g.geom_type == "LineString": return [g]
    if hasattr(g, "geoms"): return [q for h in g.geoms for q in lines(h)]
    return []

def wrap(gs):
    """Bring every shape into 0..1, cutting those that cross the edge of the world."""
    out = []
    for g in gs:
        x0, _, x1, _ = g.bounds
        for s in (-1, 0, 1):
            if x1 + s <= 0 or x0 + s >= 1: continue
            h = shapely.affinity.translate(g, s) if s else g
            if x0 + s < 0 or x1 + s > 1: h = shapely.intersection(h, box(0, 0, 1, 1))
            out.append(h)
    return out

def tiles(gs, z, pick):
    """Cut shapes into the tiles of level z, going down one level at a time."""
    cells = {(0, 0): [q for g in gs for q in pick(g)]}
    for lv in range(1, z + 1):
        n, nxt = 1 << lv, {}
        for (cx, cy), items in cells.items():
            arr = np.array(items, dtype=object)
            b = shapely.bounds(arr)
            for dx in (0, 1):
                for dy in (0, 1):
                    tx, ty = cx * 2 + dx, cy * 2 + dy
                    x0, y0, x1, y1 = (tx - MARGIN) / n, (ty - MARGIN) / n, (tx + 1 + MARGIN) / n, (ty + 1 + MARGIN) / n
                    hit = (b[:, 2] > x0) & (b[:, 0] < x1) & (b[:, 3] > y0) & (b[:, 1] < y1)
                    if not hit.any(): continue
                    inside = hit & (b[:, 0] >= x0) & (b[:, 2] <= x1) & (b[:, 1] >= y0) & (b[:, 3] <= y1)
                    res = list(arr[inside])
                    cut = arr[hit & ~inside]
                    if len(cut):
                        bx = box(x0, y0, x1, y1)
                        try: c = shapely.intersection(cut, bx)
                        except Exception: c = shapely.intersection(shapely.make_valid(cut), bx)
                        res += [q for g in c for q in pick(g)]
                    if res: nxt[(tx, ty)] = res
        cells = nxt
    return cells

def quant(a, z, tx, ty):
    n = 1 << z
    u = (a - np.array([tx, ty]) / n) * n
    return np.clip(np.round((u + MARGIN) / (1 + 2 * MARGIN) * Q), 0, Q).astype(np.int64)

def planes(a):
    """16-bit differences, low bytes then high bytes: compresses well, quick to read back."""
    d = np.diff(a, prepend=0) & 0xFFFF
    return (d & 255).astype(np.uint8).tobytes() + (d >> 8).astype(np.uint8).tobytes()

def planes3(a):
    d = np.diff(a, prepend=0) & 0xFFFFFF
    return b"".join(((d >> s) & 255).astype(np.uint8).tobytes() for s in (0, 8, 16))

def fill_block(ps, z, tx, ty):
    """Rings and triangles: nrings, npoints, nindices, ring lengths, x, y, indices."""
    rings, verts, idx, base = [], [], [], 0
    for p in ps:
        rs = []
        for r in [p.exterior, *p.interiors]:
            q = quant(np.asarray(r.coords)[:-1, :2], z, tx, ty)
            keep = np.ones(len(q), bool); keep[1:] = (np.diff(q, axis=0) != 0).any(1)
            q = q[keep]
            if len(q) > 1 and (q[0] == q[-1]).all(): q = q[:-1]
            if len(q) >= 3: rs.append(q)
            elif r is p.exterior: break
        if not rs: continue
        v = np.concatenate(rs)
        t = earcut.triangulate_float64(v.astype(np.float64), np.cumsum([len(r) for r in rs]).astype(np.uint32))
        idx.append(t.astype(np.int64) + base); verts.append(v); base += len(v)
        rings += [len(r) for r in rs]
    if not verts: return struct.pack("<III", 0, 0, 0)
    v, t = np.concatenate(verts), np.concatenate(idx)
    return struct.pack("<III", len(rings), len(v), len(t)) + np.array(rings, "<u4").tobytes() + planes(v[:, 0]) + planes(v[:, 1]) + planes3(t)

def line_block(ls, z, tx, ty):
    """Rivers: nlines, npoints, lengths, widths, x, y."""
    ns, ws, ps = [], [], []
    for g, w in ls:
        q = quant(np.asarray(g.coords)[:, :2], z, tx, ty)
        if len(q) >= 2: ns.append(len(q)); ws.append(w); ps.append(q)
    if not ns: return struct.pack("<II", 0, 0)
    v = np.concatenate(ps)
    return struct.pack("<II", len(ns), len(v)) + np.array(ns, "<u4").tobytes() + np.array(ws, "<u4").tobytes() + planes(v[:, 0]) + planes(v[:, 1])

def rivers():
    out = []
    for name, base in (("rivers_lake_centerlines_scale_rank", 0), ("rivers_europe", 1), ("rivers_north_america", 1)):
        r = shapefile.Reader(NEV + f"10m_physical/ne_10m_{name}.shp", encoding="utf-8", encodingErrors="replace")
        f = [x[0].lower() for x in r.fields[1:]]
        for s in r.iterShapeRecords():
            rec = dict(zip(f, s.record))
            if "lake" in str(rec.get("featurecla", "")).lower(): continue
            rank = int(rec.get("scalerank") or 9)
            a = np.array(s.shape.points); parts = list(s.shape.parts) + [len(a)]
            for i, j in zip(parts, parts[1:]):
                if j - i < 2: continue
                x, y = merc(a[i:j, 0], a[i:j, 1])
                out.append((LineString(np.stack([x, y], 1)), rank))
    # the two great canals, still worth fighting over
    for pts in ([(32.31, 31.27), (32.31, 30.7), (32.34, 30.56), (32.45, 30.3), (32.57, 30.0), (32.56, 29.92)],
                [(-79.92, 9.38), (-79.9, 9.25), (-79.8, 9.15), (-79.67, 9.08), (-79.55, 8.95), (-79.5, 8.88)]):
        a = np.array(pts); x, y = merc(a[:, 0], a[:, 1]); out.append((LineString(np.stack([x, y], 1)), 1))
    return out

def round_ring(r):
    a = np.asarray(r.coords)[:-1, :2]
    edge = (np.abs(a[:, 0]) < 1e-9) | (np.abs(a[:, 0] - 1) < 1e-9)
    return np.asarray(r.coords) if edge.any() else chaikin(a, 1)

def simplify(gs, z):
    arr = np.array(gs, dtype=object)
    arr = arr[shapely.area(arr) >= MINAREA[z]]
    s = shapely.simplify(arr, TOL[z], preserve_topology=True)
    bad = ~shapely.is_valid(s)
    s[bad] = shapely.make_valid(s[bad])
    if z == 7:                     # the source steps in small squares; round its corners for the closest views
        out = []
        for g in s:
            for p in polys(g):
                q = Polygon(round_ring(p.exterior), [round_ring(r) for r in p.interiors])
                out.append(q if q.is_valid else shapely.make_valid(q))
        return out
    return list(s)

def chaikin(a, n=2):
    for _ in range(n):
        b = np.roll(a, -1, 0)
        a = np.stack([a * 0.75 + b * 0.25, a * 0.25 + b * 0.75], 1).reshape(-1, 2)
    return a

def main():
    t = time.time()
    land, lakes, isles = [wrap(k) for k in load_gshhs()]
    print("read", len(land), len(lakes), len(isles), round(time.time() - t)); sys.stdout.flush()
    riv = rivers()
    items = {}
    for z in LEVELS:
        cl, ck, ci = [tiles(simplify(k, z), z, polys) for k in (land, lakes, isles)]
        rk = {1: 3, 3: 5, 5: 8, 7: 99}[z]
        cr = {}
        for rank in range(0, 13):
            g = [shapely.simplify(a, TOL[z] * (1 if z < 7 else 0.3)) for a, r in riv if r == rank and r <= rk]
            if g:
                for k, v in tiles(g, z, lines).items(): cr.setdefault(k, []).extend((q, rank) for q in v)
        npt = 0
        for k in set(cl) | set(ck) | set(ci) | set(cr):
            b = fill_block(cl.get(k, []), z, *k) + fill_block(ck.get(k, []), z, *k) + fill_block(ci.get(k, []), z, *k) + line_block(cr.get(k, []), z, *k)
            items[(z, *k)] = b
        print("level", z, len(cl), "land tiles", round(time.time() - t), "s", round(sum(len(v) for k, v in items.items() if k[0] == z) / 1e6, 1), "MB raw"); sys.stdout.flush()
    write_pack(OUT + "/vector.pack", items)
    # the old imperial charts: only big land, drawn smoothly by someone who was never there
    rng = np.random.default_rng(7)
    old = []
    for g in land:
        for p in polys(g):
            if p.area < 2.2e-6: continue
            s = shapely.simplify(p, 5e-4, preserve_topology=True)
            a = np.asarray(s.exterior.coords)[:-1]
            if len(a) < 4: a = np.asarray(shapely.simplify(p, 2e-4).exterior.coords)[:-1]
            inner = (a[:, 0] > 1e-6) & (a[:, 0] < 1 - 1e-6) & (np.abs(a[:, 0] - 0.5) > 1e-6)
            a = a + rng.normal(0, 1.1e-4, a.shape) * inner[:, None]
            q = Polygon(chaikin(a)).buffer(0)
            old += polys(q)
    write_pack(OUT + "/old.pack", {(0, 0, 0): fill_block(old, 0, 0, 0)})

if __name__ == "__main__": main()
