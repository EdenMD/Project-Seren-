#!/usr/bin/env python3
"""Builds a contact sheet per device + one zip of everything, uploads them to a
temporary file host and prints/links them in the GitHub run summary.

usage: publish_shots.py <shots-dir> <work-dir>
  <shots-dir> contains one sub-folder per device (screenshots-<name>/ *.png)
"""
import glob
import os
import subprocess
import sys
import zipfile

shots_dir, work = sys.argv[1], sys.argv[2]
os.makedirs(work, exist_ok=True)
summary_path = os.environ.get("GITHUB_STEP_SUMMARY")
md = ["## Test screenshots", ""]


def upload(path):
    """Try temporary hosts in order. Returns a URL or None."""
    attempts = [
        ("litterbox (72h)", ["curl", "-sS", "--max-time", "120",
                              "-F", "reqtype=fileupload", "-F", "time=72h",
                              "-F", "fileToUpload=@" + path,
                              "https://litterbox.catbox.moe/resources/internals/api.php"]),
        ("0x0.st", ["curl", "-sS", "--max-time", "120", "-A", "seren-ci/1.0",
                     "-F", "file=@" + path, "-F", "expires=72", "https://0x0.st"]),
    ]
    for host, cmd in attempts:
        try:
            r = subprocess.run(cmd, capture_output=True, text=True)
            out = r.stdout.strip()
            if r.returncode == 0 and out.startswith("http"):
                return out
            print("  upload to %s failed: %s %s" % (host, out[:120], r.stderr.strip()[:120]))
        except Exception as e:
            print("  upload to %s error: %s" % (host, e))
    return None


def contact_sheet(device, files, out_path):
    from PIL import Image, ImageDraw
    thumbs = []
    for f in files:
        im = Image.open(f).convert("RGB")
        im.thumbnail((620, 620))
        thumbs.append((os.path.splitext(os.path.basename(f))[0], im))
    cols = 3 if len(thumbs) > 2 else len(thumbs)
    rows = (len(thumbs) + cols - 1) // cols
    cw = max(t[1].width for t in thumbs) + 20
    ch = max(t[1].height for t in thumbs) + 20 + 34
    sheet = Image.new("RGB", (cols * cw, rows * ch + 50), (235, 235, 240))
    d = ImageDraw.Draw(sheet)
    d.text((14, 14), device, fill=(0, 0, 0))
    for i, (label, im) in enumerate(thumbs):
        x, y = (i % cols) * cw + 10, (i // cols) * ch + 50
        d.text((x, y), label, fill=(0, 0, 0))
        sheet.paste(im, (x, y + 20))
    sheet.save(out_path)


devices = sorted(d for d in glob.glob(os.path.join(shots_dir, "*")) if os.path.isdir(d))
if not devices:
    print("No screenshot folders found - nothing to publish.")
    md.append("_No screenshots were produced (did the emulator tests run?)_")
else:
    all_zip = os.path.join(work, "all-screenshots.zip")
    with zipfile.ZipFile(all_zip, "w", zipfile.ZIP_DEFLATED) as z:
        for f in glob.glob(os.path.join(shots_dir, "**", "*"), recursive=True):
            if os.path.isfile(f):
                z.write(f, os.path.relpath(f, shots_dir))

    for d in devices:
        name = os.path.basename(d).replace("screenshots-", "", 1)
        files = sorted(glob.glob(os.path.join(d, "*.png")))
        md.append("### %s" % name)
        if not files:
            md.append("_no screenshots (see report/log)_")
            continue
        sheet = os.path.join(work, "sheet-%s.png" % name)
        try:
            contact_sheet(name, files, sheet)
        except Exception as e:
            print("contact sheet failed for %s: %s" % (name, e))
            sheet = files[0]
        url = upload(sheet)
        if url:
            print("%s: %s" % (name, url))
            md.append("[open full size](%s)\n\n![%s](%s)" % (url, name, url))
        else:
            md.append("_upload failed - use the `screenshots-%s` artifact instead_" % name)
        md.append("")

    zurl = upload(all_zip)
    if zurl:
        print("ALL (zip): %s" % zurl)
        md.append("**Everything (zip, every screenshot + logs):** %s" % zurl)
    md.append("\n_Links on a temporary host; they expire after about 3 days._")

text = "\n".join(md) + "\n"
print("\n" + text)
if summary_path:
    with open(summary_path, "a", encoding="utf-8") as f:
        f.write(text)
