#!/usr/bin/env python3
"""Import story stills from an asset-pack zip into the game's art folder.

  python3 .github/scripts/import_stills.py --zip pack.zip [--dest game/art/still] [--folder still]
                                           [--overwrite] [--dry-run]

* Takes every  <folder>/still_*.webp  from the zip (the zip may have an extra top folder).
* By default only ADDS stills that are missing; existing files are never touched (use --overwrite to replace).
* Validates every image first (opens, size). If any image is corrupt nothing is imported.
* Cross-checks the story data: lists stills the story uses that are still missing, and imported ones nothing uses yet.
* Writes GitHub outputs (changed, added) and a Markdown report to $GITHUB_STEP_SUMMARY when run in Actions.
"""
import argparse
import os
import re
import shutil
import sys
import tempfile
import zipfile

NAME_RE = re.compile(r"^still_[A-Za-z0-9_]+\.webp$")
EXPECT = (2400, 1080)
MAX_BYTES = 6 * 1024 * 1024
STORY = "game/scripts/story_data.gd"


def referenced_stills(root):
    path = os.path.join(root, STORY)
    if not os.path.exists(path):
        return set()
    text = open(path, encoding="utf-8").read()
    return set(re.findall(r'"still"\s*:\s*"(still_[A-Za-z0-9_]+)"', text))


def image_info(data_path):
    try:
        from PIL import Image
        with Image.open(data_path) as im:
            im.load()
            return im.size, None
    except Exception as e:  # corrupt / not an image
        return None, str(e)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--zip", required=True)
    ap.add_argument("--dest", default="game/art/still")
    ap.add_argument("--folder", default="still")
    ap.add_argument("--overwrite", action="store_true")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--root", default=".")
    a = ap.parse_args()

    root = os.path.abspath(a.root)
    dest = os.path.join(root, a.dest)
    os.makedirs(dest, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="stills_")      # outside the repo, so nothing can be committed by accident

    pat = re.compile(r"(^|/)" + re.escape(a.folder) + r"/(still_[A-Za-z0-9_]+\.webp)$")
    found = {}
    with zipfile.ZipFile(a.zip) as z:
        bad = z.testzip()
        if bad:
            print(f"::error::zip is damaged (first bad member: {bad})")
            shutil.rmtree(tmp, ignore_errors=True)
            return 1
        for info in z.infolist():
            m = pat.search(info.filename)
            if not m or info.is_dir():
                continue
            name = m.group(2)
            if not NAME_RE.match(name):
                continue
            out = os.path.join(tmp, name)
            with z.open(info) as src, open(out, "wb") as dst:
                shutil.copyfileobj(src, dst)
            found[name] = out

    if not found:
        print(f"::error::no {a.folder}/still_*.webp files found in the zip")
        shutil.rmtree(tmp, ignore_errors=True)
        return 1

    rows, errors = [], 0
    to_copy = []
    for name in sorted(found):
        size, err = image_info(found[name])
        kb = os.path.getsize(found[name]) // 1024
        exists = os.path.exists(os.path.join(dest, name))
        if err:
            errors += 1
            print(f"::error::{name} is not a valid image: {err}")
            rows.append((name, "-", kb, "CORRUPT"))
            continue
        note = ""
        if size != EXPECT:
            note = f" (size {size[0]}x{size[1]}, expected {EXPECT[0]}x{EXPECT[1]})"
            print(f"::warning::{name}: {size[0]}x{size[1]}, expected {EXPECT[0]}x{EXPECT[1]}")
        if os.path.getsize(found[name]) > MAX_BYTES:
            print(f"::warning::{name} is {kb} KB - large for the APK")
        if exists and not a.overwrite:
            rows.append((name, f"{size[0]}x{size[1]}", kb, "kept existing"))
        else:
            to_copy.append(name)
            rows.append((name, f"{size[0]}x{size[1]}", kb, ("replaced" if exists else "ADDED") + note))

    if errors:
        print(f"::error::{errors} corrupt image(s) - nothing was imported")
        shutil.rmtree(tmp, ignore_errors=True)
        return 1

    if not a.dry_run:
        for name in to_copy:
            shutil.copyfile(found[name], os.path.join(dest, name))
    shutil.rmtree(tmp, ignore_errors=True)

    present = {f[:-5] for f in os.listdir(dest) if NAME_RE.match(f)}
    if a.dry_run:
        present |= {n[:-5] for n in to_copy}
    used = referenced_stills(root)
    missing = sorted(used - present)
    unused = sorted(present - used)

    lines = ["## Stills import", "",
             f"{'DRY RUN - nothing written. ' if a.dry_run else ''}"
             f"**{len(to_copy)}** imported, {len(rows) - len(to_copy)} kept, {len(present)} stills in `{a.dest}` afterwards.", "",
             "| File | Size | KB | Result |", "|---|---|---|---|"]
    lines += [f"| `{n}` | {s} | {k} | {r} |" for n, s, k, r in rows]
    lines += ["", f"**Used by the story but still missing:** {', '.join(f'`{m}`' for m in missing) or 'none'}",
              f"**Present but not used by any story scene yet:** {len(unused)} "
              f"({', '.join(f'`{u}`' for u in unused[:30])}{' ...' if len(unused) > 30 else ''})"]
    report = "\n".join(lines)
    print(report)
    for m in missing:
        print(f"::warning::story uses {m} but there is no such file")

    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(report + "\n")
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a", encoding="utf-8") as f:
            f.write(f"changed={'true' if to_copy and not a.dry_run else 'false'}\n")
            f.write(f"added={len(to_copy)}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main())
