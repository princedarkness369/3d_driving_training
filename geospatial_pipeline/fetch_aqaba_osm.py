"""Overpass API query for roads, buildings and coastline around Ayla Roundabout.

The endpoint can be overridden with the OVERPASS_URL environment variable.
Usage: python fetch_aqaba_osm.py   (writes output/aqaba_osm_raw.json)
"""
import json
import os
import urllib.parse
import urllib.request
from pathlib import Path

LAT0 = 29.53205
LON0 = 35.00630
OVERPASS_URL = os.environ.get("OVERPASS_URL", "https://overpass-api.de/api/interpreter")
RAW_PATH = Path(__file__).resolve().parent / "output" / "aqaba_osm_raw.json"


def build_query(radius_meters: int) -> str:
    return f"""
    [out:json][timeout:25];
    (
      way["highway"~"primary|secondary|tertiary|residential|unclassified"](around:{radius_meters},{LAT0},{LON0});
      way["building"](around:{radius_meters},{LAT0},{LON0});
      way["natural"="coastline"](around:{radius_meters * 2},{LAT0},{LON0});
    );
    out body;
    >;
    out skel qt;
    """


def fetch_aqaba_osm(radius_meters: int = 650) -> dict:
    data = urllib.parse.urlencode({"data": build_query(radius_meters)}).encode("utf-8")
    request = urllib.request.Request(
        OVERPASS_URL, data=data, headers={"User-Agent": "driving-track-3d-pipeline/1.0"}
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.loads(response.read().decode("utf-8"))


if __name__ == "__main__":
    RAW_PATH.parent.mkdir(parents=True, exist_ok=True)
    raw = fetch_aqaba_osm()
    RAW_PATH.write_text(json.dumps(raw, ensure_ascii=False), encoding="utf-8")
    print(f"Saved {len(raw['elements'])} OSM elements to {RAW_PATH}")
