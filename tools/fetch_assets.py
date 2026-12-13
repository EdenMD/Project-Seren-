#!/usr/bin/env python3
"""Downloads open-source (CC0) assets from Poly Haven into the Godot project.

usage: fetch_assets.py <output-dir>        (e.g. game/assets)

Poly Haven: https://polyhaven.com  - all assets are CC0 (public domain).
Writes: sky/sky.hdr, ground/{diffuse,normal,rough}.jpg, models/<id>/..., manifest.gd, CREDITS.txt
The game reads manifest.gd; anything missing makes the game fall back to simple shapes.
Set POLYHAVEN_API to point at another server (used for local testing).
"""
import json
import os
import sys
import time
import urllib.request

API = os.environ.get("POLYHAVEN_API", "https://api.polyhaven.com").rstrip("/")
HEADERS = {"User-Agent": "seren-ci/1.0 (github actions; contact: edentech)"}

PREF_HDRI = "kloofendal_48d_partly_cloudy_puresky"
PREF_GROUND = ["asphalt_02", "asphalt_01", "concrete_pavement", "concrete_floor_02", "concrete_floor_01", "forrest_ground_01"]
MODEL_COUNT = 8
MODEL_MAX_BYTES = 12 * 1024 * 1024
RES = "1k"

out = sys.argv[1]
manifest_path = os.path.join(out, "manifest.gd")
if os.path.exists(manifest_path) and not os.environ.get("FORCE"):
    print("assets already present (cache hit) - skipping download")
    sys.exit(0)
os.makedirs(out, exist_ok=True)

credits = ["Assets from Poly Haven (https://polyhaven.com) - CC0 / public domain.", ""]
data = {"sky": "", "ground": {}, "models": []}


def get(url, tries=3):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=60) as r:
                return r.read()
        except Exception as e:
            print("  retry %d for %s (%s)" % (i + 1, url, e))
            time.sleep(2 * (i + 1))
    raise RuntimeError("download failed: " + url)


def get_json(url):
    return json.loads(get(url).decode("utf-8"))


def save(url, rel):
    rel = os.path.normpath(rel)
    if rel.startswith("..") or os.path.isabs(rel):
        raise ValueError("bad path " + rel)
    dest = os.path.join(out, rel)
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    with open(dest, "wb") as f:
        f.write(get(url))
    return dest


def listing(kind, category=None):
    url = "%s/assets?t=%s" % (API, kind)
    if category:
        url += "&c=" + category
    items = get_json(url)
    return sorted(items.items(), key=lambda kv: -(kv[1].get("download_count") or 0))


def res_path(rel):
    return "res://assets/" + rel.replace(os.sep, "/")


# ---- sky (HDRI) ------------------------------------------------------------
try:
    ids = [k for k, _ in listing("hdris")]
    hid = PREF_HDRI if PREF_HDRI in ids else (ids[0] if ids else None)
    if hid:
        files = get_json("%s/files/%s" % (API, hid))
        url = files["hdri"][RES]["hdr"]["url"]
        save(url, "sky/sky.hdr")
        data["sky"] = res_path("sky/sky.hdr")
        credits.append("Sky HDRI: " + hid)
        print("sky:", hid)
except Exception as e:
    print("SKY FAILED:", e)

# ---- ground texture --------------------------------------------------------
try:
    ids = [k for k, _ in listing("textures")]
    tid = next((g for g in PREF_GROUND if g in ids), None)
    if tid is None:
        ids = [k for k, _ in listing("textures", "terrain")]
        tid = ids[0] if ids else None
    if tid:
        files = get_json("%s/files/%s" % (API, tid))
        for key, name in (("Diffuse", "diffuse"), ("nor_gl", "normal"), ("Rough", "rough")):
            try:
                url = files[key][RES]["jpg"]["url"]
                save(url, "ground/%s.jpg" % name)
                data["ground"][name] = res_path("ground/%s.jpg" % name)
            except Exception as e:
                print("  ground map %s missing: %s" % (key, e))
        credits.append("Ground texture: " + tid)
        print("ground:", tid, list(data["ground"]))
except Exception as e:
    print("GROUND FAILED:", e)

# ---- models (nature props) -------------------------------------------------
try:
    for mid, _info in listing("models", "nature"):
        if len(data["models"]) >= MODEL_COUNT:
            break
        try:
            files = get_json("%s/files/%s" % (API, mid))
            entry = files["gltf"][RES]["gltf"]
            includes = entry.get("include", {})
            total = int(entry.get("size") or 0) + sum(int(v.get("size") or 0) for v in includes.values())
            if total > MODEL_MAX_BYTES:
                print("skip %s (%.1f MB)" % (mid, total / 1048576))
                continue
            main_rel = "models/%s/%s.gltf" % (mid, mid)
            save(entry["url"], main_rel)
            for rel, inc in includes.items():
                save(inc["url"], "models/%s/%s" % (mid, rel))
            data["models"].append(res_path(main_rel))
            credits.append("Model: " + mid)
            print("model:", mid, "%.1f MB" % (total / 1048576))
        except Exception as e:
            print("  model %s failed: %s" % (mid, e))
except Exception as e:
    print("MODELS FAILED:", e)

# ---- UI fonts (Rajdhani, SIL Open Font License) --------------------------------
try:
    for fn in ("Rajdhani-SemiBold.ttf", "Rajdhani-Bold.ttf"):
        save("https://github.com/google/fonts/raw/main/ofl/rajdhani/" + fn, "fonts/" + fn)
    credits.append("UI font: Rajdhani (SIL OFL) by Indian Type Foundry")
    print("fonts: Rajdhani")
except Exception as e:
    print("FONTS FAILED (UI falls back to the default font):", e)

with open(manifest_path, "w", encoding="utf-8") as f:
    f.write("# Generated by tools/fetch_assets.py - do not edit\n")
    f.write("const DATA = " + json.dumps(data, indent=1) + "\n")
with open(os.path.join(out, "CREDITS.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(credits) + "\n")
print("manifest written:", {k: (len(v) if isinstance(v, (list, dict)) else bool(v)) for k, v in data.items()})
