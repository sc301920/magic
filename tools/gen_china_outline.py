import json
from pathlib import Path

from shapely.geometry import MultiPolygon, Polygon, shape
from shapely.ops import unary_union
from shapely.validation import make_valid

root = Path(r"g:\github\magic")
with open(root / "assets" / "china.geojson", "r", encoding="utf-8") as f:
    g = json.load(f)

special = {"11", "12", "31", "50", "81", "82"}
geoms = []
for feat in g.get("features", []):
    props = feat.get("properties") or {}
    level = props.get("level")
    adcode = str(props.get("adcode") or "")
    if level == "city":
        ok = True
    elif level == "district" and len(adcode) >= 2 and adcode[:2] in special:
        ok = True
    else:
        ok = False
    if not ok:
        continue
    try:
        geom = shape(feat["geometry"])
        if geom.is_empty:
            continue
        if not geom.is_valid:
            geom = make_valid(geom)
        geoms.append(geom)
    except Exception:
        continue

print("geoms", len(geoms))
u = unary_union(geoms)
if not u.is_valid:
    u = make_valid(u)

polys = []
if isinstance(u, Polygon):
    polys = [u]
elif isinstance(u, MultiPolygon):
    polys = list(u.geoms)
else:
    for g2 in getattr(u, "geoms", []):
        if isinstance(g2, Polygon):
            polys.append(g2)
        elif isinstance(g2, MultiPolygon):
            polys.extend(list(g2.geoms))

polys = sorted(polys, key=lambda p: p.area, reverse=True)
print("poly count", len(polys), "top areas", [round(p.area, 3) for p in polys[:8]])


def simplify_ring(poly, tol=0.18, max_pts=180):
    t = tol
    coords = []
    while True:
        s = poly.simplify(t, preserve_topology=True)
        coords = list(s.exterior.coords)
        if coords and coords[0] == coords[-1]:
            coords = coords[:-1]
        if len(coords) <= max_pts or t >= 1.2:
            break
        t *= 1.2
    return coords


mainland = simplify_ring(polys[0], tol=0.15, max_pts=200)

hainan = None
for p in polys[1:30]:
    c = p.centroid
    if 108 < c.x < 112 and 17.5 < c.y < 21:
        hainan = simplify_ring(p, tol=0.05, max_pts=48)
        break

taiwan = None
for p in polys[1:40]:
    c = p.centroid
    if 119.5 < c.x < 122.5 and 21.5 < c.y < 25.8:
        taiwan = simplify_ring(p, tol=0.05, max_pts=48)
        break

print("mainland pts", len(mainland), "bounds", polys[0].bounds)
print("hainan", None if hainan is None else len(hainan))
print("taiwan", None if taiwan is None else len(taiwan))


def fmt(ring, name):
    lines = [f"  static const List<List<double>> {name} = <List<double>>["]
    for lng, lat in ring:
        lines.append(f"    <double>[{lng:.4f}, {lat:.4f}],")
    lng, lat = ring[0]
    lines.append(f"    <double>[{lng:.4f}, {lat:.4f}],")
    lines.append("  ];")
    return "\n".join(lines)


parts = [fmt(mainland, "mainland")]
if hainan:
    parts.append(fmt(hainan, "hainan"))
if taiwan:
    parts.append(fmt(taiwan, "taiwan"))

out = root / "tools" / "_china_outline_snippet.txt"
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text("\n\n".join(parts), encoding="utf-8")
print("wrote", out)
