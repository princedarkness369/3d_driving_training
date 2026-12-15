"""Compile Aqaba OSM data into the metric world used by the 3D simulator.

Usage:
    python osm_to_3d_world.py             # try Overpass, else built-in data
    python osm_to_3d_world.py --offline   # built-in deterministic data

Writes output/aqaba_ayla_world.json and copies it to
../simulator_3d/public/worlds/.
"""
import argparse
import json
import math
import shutil
from pathlib import Path

from fetch_aqaba_osm import LAT0, LON0, fetch_aqaba_osm

R_EARTH = 6378137.0
LANE_WIDTH = 3.6
HERE = Path(__file__).resolve().parent
OUTPUT = HERE / "output" / "aqaba_ayla_world.json"
SIMULATOR_COPY = HERE.parent / "simulator_3d" / "public" / "worlds" / OUTPUT.name


def latlon_to_xz(lat: float, lon: float) -> tuple[float, float]:
    """East-North-Up tangent plane. Three.js: +X is east, -Z is north."""
    x = math.radians(lon - LON0) * R_EARTH * math.cos(math.radians(LAT0))
    z = -math.radians(lat - LAT0) * R_EARTH
    return round(x, 2), round(z, 2)


def _points(pairs) -> list[dict]:
    return [{"x": round(x, 2), "z": round(z, 2)} for x, z in pairs]


def _int_tag(tags: dict, key: str, default: int) -> int:
    value = str(tags.get(key, ""))
    return int(value) if value.isdigit() else default


def build_3d_world_json(osm_data: dict) -> dict:
    nodes = {
        el["id"]: latlon_to_xz(el["lat"], el["lon"])
        for el in osm_data["elements"] if el["type"] == "node"
    }
    roads, buildings, coastline = [], [], []
    for el in osm_data["elements"]:
        if el["type"] != "way" or "tags" not in el:
            continue
        tags = el["tags"]
        pts = [nodes[nid] for nid in el.get("nodes", []) if nid in nodes]
        if len(pts) < 2:
            continue
        if "highway" in tags:
            roundabout = tags.get("junction") == "roundabout"
            oneway_tag = tags.get("oneway")
            if oneway_tag == "-1":
                pts = pts[::-1]
            lanes = _int_tag(tags, "lanes", 2)
            roads.append({
                "id": el["id"],
                "name": tags.get("name:en") or tags.get("name") or "Aqaba Urban Road",
                "name_ar": tags.get("name:ar") or "شارع في العقبة",
                "highway": tags["highway"],
                "oneway": roundabout or oneway_tag in ("yes", "-1"),
                "roundabout": roundabout,
                "width": max(7.2, lanes * LANE_WIDTH),
                "points": _points(pts),
            })
        elif "building" in tags and len(pts) >= 3:
            levels = _int_tag(tags, "building:levels", 2)
            buildings.append({"id": el["id"], "height": round(levels * 3.4, 1), "footprint": _points(pts)})
        elif tags.get("natural") == "coastline":
            coastline.append(_points(pts))
    if not roads:
        raise ValueError("Overpass returned no roads")
    return _world(roads, buildings, coastline or [_points(FALLBACK_COASTLINE)], "openstreetmap")


def _world(roads, buildings, coastline, source: str) -> dict:
    return {
        "meta": {"city": "Aqaba, Jordan", "origin": {"lat": LAT0, "lon": LON0}, "source": source},
        "roads": roads,
        "buildings": buildings,
        "coastline": coastline,
    }


# ---------------------------------------------------------------- offline data
# Approximate, hand-laid geometry for demonstrations without a network. It is
# not survey data; run without --offline to use real OpenStreetMap geometry.
RING_RADIUS = 15.0
RING_WIDTH = 9.0
FALLBACK_COASTLINE = [(-430, 20), (-300, 130), (-190, 220), (-60, 300), (90, 420), (230, 520)]

# id, name, Arabic name, class, one-way, width, centreline (in driving order)
FALLBACK_ROADS = [
    (2, "Tunisian Hammamat Street", "شارع الحمامات التونسية", "secondary", True, 7.2,
     [(210, -12.9), (150, -12.9), (90, -12.9), (40, -12.9), (22, -12.4), (12, -10)]),
    (3, "Tunisian Hammamat Street", "شارع الحمامات التونسية", "secondary", True, 7.2,
     [(12, 10), (22, 12.4), (40, 12.9), (90, 12.9), (150, 12.9), (210, 12.9)]),
    (4, "King Hussein Street", "شارع الملك حسين", "primary", False, 14.4,
     [(0, -14), (0, -60), (0, -130), (-6, -200), (-14, -280)]),
    (5, "Aqaba Corniche", "كورنيش العقبة", "primary", False, 10.8,
     [(-14, 0), (-55, 4), (-100, 22), (-150, 52), (-200, 90), (-260, 140)]),
    (6, "Ayla South Avenue", "جادة أيلة الجنوبية", "tertiary", False, 7.2,
     [(0, 14), (0, 70), (8, 140), (20, 210)]),
]


def _distance_to_segment(px, pz, ax, az, bx, bz) -> float:
    dx, dz = bx - ax, bz - az
    length = dx * dx + dz * dz
    t = 0.0 if length == 0 else max(0.0, min(1.0, ((px - ax) * dx + (pz - az) * dz) / length))
    return math.hypot(px - ax - t * dx, pz - az - t * dz)


def _clear_of_roads(x: float, z: float, margin: float) -> bool:
    if math.hypot(x, z) < 40 + margin:
        return False
    return all(
        _distance_to_segment(x, z, *a, *b) > width / 2 + margin
        for *_, width, points in FALLBACK_ROADS
        for a, b in zip(points, points[1:])
    )


def _fallback_buildings() -> list[dict]:
    buildings = []
    for row, z in enumerate(range(-250, 111, 45)):
        for column, x in enumerate(range(-180, 201, 48)):
            width, depth = 18 + (row * 7 + column * 3) % 10, 14 + (row * 3 + column * 5) % 9
            # Keep the south-west clear for the Red Sea waterfront.
            if x < -40 and z > 20:
                continue
            if not _clear_of_roads(x, z, math.hypot(width, depth) / 2 + 3):
                continue
            levels = 2 + (row * 5 + column * 11) % 4
            w, d = width / 2, depth / 2
            buildings.append({
                "id": 9000 + len(buildings),
                "height": round(levels * 3.4, 1),
                "footprint": _points([(x - w, z - d), (x + w, z - d), (x + w, z + d), (x - w, z + d), (x - w, z - d)]),
            })
    return buildings


def build_fallback_world() -> dict:
    # Counter-clockwise seen from above: north is -Z.
    ring = [
        (RING_RADIUS * math.cos(math.radians(a)), -RING_RADIUS * math.sin(math.radians(a)))
        for a in range(0, 361, 10)
    ]
    roads = [{
        "id": 1, "name": "Ayla Roundabout", "name_ar": "دوار أيلة", "highway": "primary",
        "oneway": True, "roundabout": True, "width": RING_WIDTH, "points": _points(ring),
    }]
    roads += [
        {"id": i, "name": en, "name_ar": ar, "highway": kind, "oneway": oneway,
         "roundabout": False, "width": width, "points": _points(points)}
        for i, en, ar, kind, oneway, width, points in FALLBACK_ROADS
    ]
    return _world(roads, _fallback_buildings(), [_points(FALLBACK_COASTLINE)], "built-in-fallback")


def export(world: dict) -> None:
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    SIMULATOR_COPY.parent.mkdir(parents=True, exist_ok=True)
    OUTPUT.write_text(json.dumps(world, ensure_ascii=False, indent=1), encoding="utf-8")
    shutil.copyfile(OUTPUT, SIMULATOR_COPY)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--offline", action="store_true", help="use the built-in data")
    args = parser.parse_args()
    world = None
    if not args.offline:
        try:
            world = build_3d_world_json(fetch_aqaba_osm(650))
        except (OSError, ValueError, KeyError) as error:
            print(f"Overpass unavailable ({error}); using the built-in data.")
    world = world or build_fallback_world()
    export(world)
    print(f"Exported {len(world['roads'])} roads and {len(world['buildings'])} buildings "
          f"({world['meta']['source']}).")


if __name__ == "__main__":
    main()
