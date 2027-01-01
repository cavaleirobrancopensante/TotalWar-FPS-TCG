class_name Geo
## The world is a Mercator square: 0..1 across, y downwards. Everything on the map uses these units.

const EARTH_KM := 40075.0

static func from_lonlat(lon: float, lat: float) -> Vector2:
	return Vector2(lon / 360.0 + 0.5, 0.5 - log(tan(PI / 4.0 + deg_to_rad(lat) / 2.0)) / TAU)

static func lat(y: float) -> float:
	return rad_to_deg(2.0 * atan(exp((0.5 - y) * TAU)) - PI / 2.0)

static func lon(x: float) -> float:
	return (fposmod(x, 1.0) - 0.5) * 360.0

## Kilometres in one world unit at this height on the map (Mercator stretches towards the poles).
static func km_per_unit(y: float) -> float:
	return EARTH_KM * cos(deg_to_rad(lat(y)))

static func km(a: Vector2, b: Vector2) -> float:
	var dx := absf(a.x - b.x)
	dx = minf(dx, absf(1.0 - dx))
	var p1 := deg_to_rad(lat(a.y))
	var p2 := deg_to_rad(lat(b.y))
	var h := pow(sin((p2 - p1) / 2.0), 2) + cos(p1) * cos(p2) * pow(sin(dx * PI), 2)
	return 2.0 * 6371.0 * asin(minf(1.0, sqrt(h)))

static func coords(p: Vector2) -> String:
	var la := lat(p.y)
	var lo := lon(p.x)
	return "%d°%02d′%s  %d°%02d′%s" % [int(absf(la)), int(fmod(absf(la), 1.0) * 60), "N" if la >= 0 else "S",
		int(absf(lo)), int(fmod(absf(lo), 1.0) * 60), "E" if lo >= 0 else "W"]

## The copy of x nearest to ref, so things near the date line draw and sail the short way round.
static func near_x(x: float, ref: float) -> float:
	return x + roundf(ref - x)
