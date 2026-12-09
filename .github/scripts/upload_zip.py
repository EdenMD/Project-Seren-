#!/usr/bin/env python3
"""Uploads a zip to GoFile (free, no account) and prints / links the download page.

usage: upload_zip.py <file.zip> <label>
Falls back to litterbox (72 h) if GoFile fails. Never fails the workflow.
Env GOFILE_UPLOAD_URL overrides the upload endpoint (used for local tests).
"""
import json
import os
import subprocess
import sys

path, label = sys.argv[1], sys.argv[2]
summary = os.environ.get("GITHUB_STEP_SUMMARY")


def curl(args):
    r = subprocess.run(["curl", "-sS", "--max-time", "300", *args], capture_output=True, text=True)
    return r.stdout.strip(), r.stderr.strip()


def gofile(file_path):
    urls = [os.environ.get("GOFILE_UPLOAD_URL", "https://upload.gofile.io/uploadfile")]
    try:  # fallback: ask which server to use
        out, _ = curl(["https://api.gofile.io/servers"])
        server = json.loads(out)["data"]["servers"][0]["name"]
        urls.append("https://%s.gofile.io/contents/uploadfile" % server)
    except Exception:
        pass
    for url in urls:
        try:
            out, err = curl(["-F", "file=@" + file_path, url])
            data = json.loads(out)
            if data.get("status") == "ok":
                return data["data"]["downloadPage"]
            print("gofile (%s) said: %s" % (url, out[:200]))
        except Exception as e:
            print("gofile (%s) failed: %s" % (url, e))
    return None


def litterbox(file_path):
    out, err = curl(["-F", "reqtype=fileupload", "-F", "time=72h", "-F", "fileToUpload=@" + file_path,
                     "https://litterbox.catbox.moe/resources/internals/api.php"])
    return out if out.startswith("http") else None


if not os.path.exists(path):
    line = "- **%s**: no screenshots were produced" % label
    print(line)
else:
    url = gofile(path)
    host = "GoFile"
    if not url:
        url, host = litterbox(path), "litterbox (72h)"
    if url:
        line = "- **%s** screenshots: %s  _(%s)_" % (label, url, host)
    else:
        line = "- **%s**: upload failed (GoFile and fallback)" % label
    print(line)

if summary:
    with open(summary, "a", encoding="utf-8") as f:
        f.write(line + "\n")
