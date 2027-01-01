"""Sea lanes (nav.pack), and the places and names written on the map (data/map/places.json)."""
import json, sys, struct
import numpy as np, shapefile
from scipy import ndimage as nd
from shapely.geometry import shape
from common import *
N = 8192

def rd(name):
    r = shapefile.Reader(NEV + name + ".shp", encoding="utf-8", encodingErrors="replace")
    f = [x[0].lower() for x in r.fields[1:]]
    for s in r.iterShapeRecords(): yield dict(zip(f, s.record)), s.shape

def line_free(sea, a, b):
    n = int(max(abs(a[0] - b[0]), abs(a[1] - b[1]))) * 2 + 1
    xs = np.round(np.linspace(a[0], b[0], n)).astype(int) % N; ys = np.round(np.linspace(a[1], b[1], n)).astype(int)
    return sea[ys, xs].all()

def nav(sea):
    """Open water in big squares, coasts in small ones; one node each, joined where a straight line is all water."""
    dist = nd.distance_transform_cdt(np.pad(sea, 1, constant_values=False), "chessboard")[1:-1, 1:-1]
    y_top, y_bot = int(merc(0, 80.0)[1] * N), int(merc(0, -70.0)[1] * N)
    nodes, owner = [], np.full((N // 4, N), -1, np.int32)
    owner = np.full((N // 4, N // 4), -1, np.int32)
    def add(x, y, s):
        if y + s <= y_top or y >= y_bot: return
        blk = sea[y:y + s, x:x + s]
        if not blk.any(): return
        if s > 4 and (s > 128 or not blk.all()):
            h = s // 2
            for dx in (0, h):
                for dy in (0, h): add(x + dx, y + dy, h)
            return
        if blk.all(): cx, cy = x + s // 2, y + s // 2
        else:
            d = np.where(blk, dist[y:y + s, x:x + s], -1); k = int(d.argmax()); cx, cy = x + k % s, y + k // s
        owner[y // 4:(y + s) // 4, x // 4:(x + s) // 4] = len(nodes)
        nodes.append((cx, cy))
    add(0, 0, N)
    a = []
    for o, sh in ((owner[:, :], np.roll(owner, -1, 1)), (owner[:-1], owner[1:]), (owner[:-1], np.roll(owner, -1, 1)[1:]), (owner[:-1], np.roll(owner, 1, 1)[1:])):
        m = (o != sh) & (o >= 0) & (sh >= 0)
        a.append(np.stack([o[m], sh[m]], 1))
    e = np.concatenate(a); e.sort(1); e = np.unique(e, axis=0)
    nodes = np.array(nodes); ok = []
    for i, j in e:
        p, q = nodes[i].astype(float), nodes[j].astype(float)
        if q[0] - p[0] > N / 2: q[0] -= N
        elif p[0] - q[0] > N / 2: q[0] += N
        ok.append(line_free(sea, p, q))
    e = e[np.array(ok)]
    # keep only the one connected ocean
    import scipy.sparse as sp
    g = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(nodes),) * 2)
    nc, lab = sp.csgraph.connected_components(g, directed=False)
    main_ = np.bincount(lab).argmax(); keep = lab == main_
    new = np.cumsum(keep) - 1
    e = e[keep[e[:, 0]]]; e = new[e]; nodes = nodes[keep]
    print("nav", len(nodes), "nodes", len(e), "links; dropped", int((~keep).sum()))
    write_pack(OUT + "/nav.pack", {(0, 0, 0): struct.pack("<II", len(nodes), len(e)) + nodes.astype("<f4").tobytes() + e.astype("<i4").tobytes()})
    return nodes

class Water:
    """Real water close to a place, at about 200 m a cell, from the same shorelines the map draws."""
    def __init__(self):
        import shapely, vectors
        land = [p for g in vectors.wrap(vectors.load_gshhs()[0]) for p in vectors.polys(g)]
        self.arr = np.array(land, dtype=object); self.tree = shapely.STRtree(self.arr)

    def point(self, site, node, k):
        import shapely, vectors
        from PIL import Image, ImageDraw
        n, r = 600, 0.0016 * k
        cx, cy = node
        bx = shapely.box(cx - r, cy - r, cx + r, cy + r)
        im = Image.new("L", (n, n), 1); d = ImageDraw.Draw(im)
        for i in self.tree.query(bx, "intersects"):
            for p in vectors.polys(shapely.clip_by_rect(self.arr[i], *bx.bounds)):
                a = (np.asarray(p.exterior.coords) - (cx - r, cy - r)) / (2 * r) * n
                d.polygon([tuple(v) for v in a], fill=0)
        wet = nd.binary_erosion(np.asarray(im) > 0, iterations=4, border_value=1)
        lab, c = nd.label(wet)
        if c == 0: return node
        ok = lab == np.argmax(np.bincount(lab.ravel())[1:]) + 1
        yy, xx = np.nonzero(ok)
        px, py = cx - r + (xx + 0.5) / n * 2 * r, cy - r + (yy + 0.5) / n * 2 * r
        far = np.hypot(px - cx, py - cy)
        cost = np.hypot(px - site[0], py - site[1]) + 1e3 * np.maximum(0, far - 0.00045 * k)
        j = int(cost.argmin())
        return px[j], py[j]

def main():
    water = Water()
    sea = np.load("/tmp/sea.npy")
    nodes = nav(sea)
    from scipy.spatial import cKDTree
    tree = cKDTree(nodes)
    def harbour(x, y, reach):
        """The nearest sea node, if a ship could lie off this place."""
        d, i = tree.query([x * N, y * N]); return nodes[i] if d <= reach else None
    sites, used = [], []
    def add(name, lon, lat, rank, cap, why):
        name = " ".join(name.split())
        if not (-62 < lat < 76) or not name: return
        x, y = [float(v) for v in merc(lon, lat)]
        k = 1 / np.cos(np.radians(lat))
        for ux, uy, un in used:
            if abs(ux - x) < 0.0011 * k and abs(uy - y) < 0.0011 * k or un == name: return
        h = harbour(x, y, (8.0 if rank <= 3 else 3.2) * k + 3)
        if h is None and not (rank <= 2): return
        used.append((x, y, name))
        sites.append([name, round(x, 7), round(y, 7), rank, cap, *([round(float(v), 7) for v in water.point((x, y), (h[0] / N, h[1] / N), k)] if h is not None else [-1, -1])])
    ren = {"København": "Copenhagen"}
    pl = sorted(rd("10m_cultural/ne_10m_populated_places_simple"), key=lambda t: (t[0]["scalerank"], -t[0]["pop_max"]))
    for r, s in pl:
        must = r["name"] in ("Cork", "Dublin", "Lisbon", "Venice", "Reykjavík", "København", "Copenhagen", "Valletta", "Salvador", "St. John's", "Nagasaki", "Manila", "Kochi", "Zanzibar")
        if r["scalerank"] <= 6 or must: add(ren.get(r["name"], r["name"]), s.points[0][0], s.points[0][1], int(r["scalerank"]), int(r["adm0cap"]), "")
    a = len(sites)
    for r, s in sorted(rd("10m_cultural/ne_10m_ports"), key=lambda t: t[0]["scalerank"]):
        if r["scalerank"] <= 7: add(r["name"], s.points[0][0], s.points[0][1], min(9, int(r["scalerank"]) + 2), 0, "")
    print("sites", a, len(sites), "with harbour", sum(t[5] >= 0 for t in sites))
    labels = []
    for f, kinds in (("10m_physical/ne_10m_geography_marine_polys", None), ("10m_physical/ne_10m_geography_regions_polys", ("Range/mtn", "Desert", "Island", "Island group", "Peninsula/cape", "Plateau", "Pen/cape", "Continent", "Geoarea", "Basin", "Plain"))):
        for r, s in rd(f):
            if kinds and r["featurecla"] not in kinds: continue
            if r["scalerank"] > 6: continue
            g = shape(s.__geo_interface__)
            p = g.representative_point() if not g.centroid.within(g) else g.centroid
            if r["name"] in ("Arctic Ocean",) or not -66 < p.y < 80: continue
            x, y = merc(p.x, p.y); x0, _, x1, _ = g.bounds
            nm = r["name_en"] or r["name"]
            if nm in ("Atlantic Ocean", "Pacific Ocean"): nm = ("North " if p.y > 0 else "South ") + nm
            labels.append([nm, round(float(x), 6), round(float(y), 6), int(r["scalerank"]), 0 if kinds is None else (2 if r["featurecla"] == "Continent" else 1), round(min(0.16, (x1 - x0) / 360), 5)])
    print("labels", len(labels))
    json.dump({"sites": sites, "labels": labels}, open(OUT + "/places.json", "w"), ensure_ascii=False, separators=(",", ":"))

if __name__ == "__main__": main()
