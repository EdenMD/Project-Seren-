#!/usr/bin/env python3
"""Downloads open-source asset packs listed in tools/asset_sources.txt and prepares a few
models of each for Godot.

usage: fetch_packs.py <sources.txt> <output-dir>      (e.g. tools/asset_sources.txt game/assets)

For every pack: download zip(s) -> unpack -> pick up to MAX_MODELS_PER_PACK models
(.glb preferred, then .gltf, then .fbx; small ones, spread across the pack) -> copy them with the
files they need into <output-dir>/packs/<pack>/<model>/ .
Writes packs_manifest.gd (read by the game) and PACKS_REPORT.txt (what was in each pack).
"""
import json
import os
import re
import shutil
import sys
import tempfile
import time
import urllib.parse
import urllib.request
import zipfile

UA = "Mozilla/5.0 (X11; Linux x86_64) seren-ci/1.0"
MAX_MODELS_PER_PACK = 10
MAX_MODEL_BYTES = 6 * 1024 * 1024         # per model, including its textures
MAX_DOWNLOAD_BYTES = 400 * 1024 * 1024    # per pack
RANK = {"glb": 0, "gltf": 1, "fbx": 2}

sources_file, out = sys.argv[1], sys.argv[2]
manifest_path = os.path.join(out, "packs_manifest.gd")
if os.path.exists(manifest_path) and not os.environ.get("FORCE"):
    print("packs already present (cache hit) - skipping download")
    sys.exit(0)
os.makedirs(out, exist_ok=True)
report = []


def log(msg):
    print(msg)
    report.append(msg)


def get(url, tries=3):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=120) as r:
                return r.read()
        except Exception as e:
            print("  retry %d for %s (%s)" % (i + 1, url, e))
            time.sleep(2 * (i + 1))
    raise RuntimeError("could not fetch " + url)


def download_file(url, dest):
    for i in range(3):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            total = 0
            with urllib.request.urlopen(req, timeout=180) as r, open(dest, "wb") as f:
                while True:
                    chunk = r.read(1 << 20)
                    if not chunk:
                        break
                    total += len(chunk)
                    if total > MAX_DOWNLOAD_BYTES:
                        raise RuntimeError("file too large")
                    f.write(chunk)
            return total
        except Exception as e:
            print("  retry %d for %s (%s)" % (i + 1, url, e))
            time.sleep(3 * (i + 1))
    raise RuntimeError("download failed: " + url)


def page_zip_urls(page_url):
    html = get(page_url).decode("utf-8", "replace")
    urls = re.findall(r'href=["\']([^"\']+?\.zip)["\']', html, re.I)
    return list(dict.fromkeys(urllib.parse.urljoin(page_url, u) for u in urls))


def safe_extract(zip_path, dest):
    with zipfile.ZipFile(zip_path) as z:
        for m in z.infolist():
            target = os.path.realpath(os.path.join(dest, m.filename))
            if not target.startswith(os.path.realpath(dest) + os.sep) and target != os.path.realpath(dest):
                continue  # zip-slip guard
            z.extract(m, dest)


def find_by_basename(root, base):
    base = base.lower()
    for dp, _dn, fn in os.walk(root):
        for f in fn:
            if f.lower() == base:
                return os.path.join(dp, f)
    return None


def ext(p):
    return os.path.splitext(p)[1].lower().lstrip(".")


def collect_models(root):
    by_stem = {}
    for dp, _dn, fn in os.walk(root):
        for f in fn:
            e = ext(f)
            if e not in RANK or re.search(r"(^|[_ -])(lod\d|collision|collider)", f, re.I):
                continue
            p = os.path.join(dp, f)
            stem = os.path.splitext(f)[0].lower()
            best = by_stem.get(stem)
            if best is None or RANK[e] < RANK[ext(best)]:
                by_stem[stem] = p
    return [by_stem[k] for k in sorted(by_stem)]


def prepare_model(src, root, dest_dir):
    """Copies a model and what it needs into dest_dir. Returns (file name, total bytes) or None."""
    os.makedirs(dest_dir, exist_ok=True)
    e = ext(src)
    name = os.path.basename(src)
    if e == "gltf":
        data = json.load(open(src, encoding="utf-8"))
        total = os.path.getsize(src)
        for key in ("buffers", "images"):
            for item in data.get(key, []):
                uri = item.get("uri")
                if not uri or uri.startswith("data:"):
                    continue
                rel = urllib.parse.unquote(uri)
                cand = os.path.normpath(os.path.join(os.path.dirname(src), rel))
                if not os.path.exists(cand):
                    cand = find_by_basename(root, os.path.basename(rel))
                if not cand:
                    continue
                base = os.path.basename(cand)
                shutil.copy(cand, os.path.join(dest_dir, base))
                total += os.path.getsize(cand)
                item["uri"] = urllib.parse.quote(base)
        if total > MAX_MODEL_BYTES:
            shutil.rmtree(dest_dir, ignore_errors=True)
            return None
        json.dump(data, open(os.path.join(dest_dir, name), "w", encoding="utf-8"))
        return name, total
    total = os.path.getsize(src)
    if total > MAX_MODEL_BYTES:
        shutil.rmtree(dest_dir, ignore_errors=True)
        return None
    shutil.copy(src, os.path.join(dest_dir, name))
    if e == "fbx":   # textures next to the fbx, if any
        n = 0
        for f in sorted(os.listdir(os.path.dirname(src))):
            if ext(f) in ("png", "jpg", "jpeg") and n < 6 and os.path.getsize(os.path.join(os.path.dirname(src), f)) < 3 * 1024 * 1024:
                shutil.copy(os.path.join(os.path.dirname(src), f), os.path.join(dest_dir, f))
                n += 1
    return name, total


def spread(items, n):
    if len(items) <= n:
        return items
    return [items[round(i * (len(items) - 1) / (n - 1))] for i in range(n)]


manifest = {"packs": {}}
credits = []

for raw in open(sources_file, encoding="utf-8"):
    line = raw.strip()
    if not line or line.startswith("#"):
        continue
    parts = [p.strip() for p in line.split("|")]
    if len(parts) not in (3, 4):
        log("skip bad line: " + line)
        continue
    pack, kind, url = parts[0], parts[1], parts[2]
    limit = MAX_MODELS_PER_PACK
    if len(parts) == 4 and parts[3].startswith("max="):
        limit = int(parts[3][4:])
    log("\n=== pack: %s (%s) ===" % (pack, kind))
    tmp = tempfile.mkdtemp(prefix="pack_")
    try:
        urls = page_zip_urls(url) if kind == "page" else [url]
        if not urls:
            log("no .zip links found on the page")
            continue
        for i, u in enumerate(urls):
            zp = os.path.join(tmp, "dl_%d.zip" % i)
            size = download_file(u, zp)
            log("downloaded %s (%.1f MB)" % (u, size / 1048576))
            ex = os.path.join(tmp, "x")
            safe_extract(zp, ex)
            os.remove(zp)
        root = os.path.join(tmp, "x")
        cands = collect_models(root)
        counts = {}
        for c in cands:
            counts[ext(c)] = counts.get(ext(c), 0) + 1
        log("models found: %d  %s" % (len(cands), counts))
        # what is in the pack (top-level folders) - helps us pick better next time
        tops = sorted(os.listdir(root))[:15]
        log("top-level: " + ", ".join(tops))
        chosen = []
        for src in spread(cands, limit * 3):      # try more than we need, some are too big
            if len(chosen) >= limit:
                break
            stem = re.sub(r"[^A-Za-z0-9_-]", "_", os.path.splitext(os.path.basename(src))[0])
            dest = os.path.join(out, "packs", pack, stem)
            try:
                r = prepare_model(src, root, dest)
            except Exception as e:
                log("  skip %s (%s)" % (os.path.basename(src), e))
                continue
            if r:
                chosen.append("res://assets/packs/%s/%s/%s" % (pack, stem, r[0]))
                log("  + %s (%.2f MB)" % (r[0], r[1] / 1048576))
        manifest["packs"][pack] = chosen
        credits.append("Pack %s: %s" % (pack, url))
    except Exception as e:
        log("PACK FAILED: %s" % e)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

with open(manifest_path, "w", encoding="utf-8") as f:
    f.write("# Generated by tools/fetch_packs.py - do not edit\n")
    f.write("const DATA = " + json.dumps(manifest, indent=1) + "\n")
with open(os.path.join(out, "PACKS_REPORT.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(report) + "\n")
with open(os.path.join(out, "CREDITS_PACKS.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(credits) + "\n")
print("\nmanifest written:", {k: len(v) for k, v in manifest["packs"].items()})
