#!/usr/bin/env python3
"""Runs a test-flow file (tests/flow.txt) against the connected Android emulator.

usage: run_flow.py <flow-file> <output-dir> [device-name]
Command reference lives at the top of tests/flow.txt.
"""
import os
import re
import struct
import subprocess
import sys
import time

PKG = "com.edentech.seren"
flow_path, out_dir = sys.argv[1], sys.argv[2]
device = sys.argv[3] if len(sys.argv) > 3 else "device"
os.makedirs(out_dir, exist_ok=True)

results = []      # (ok, line, detail)
shot_n = 0

DIRS = {
    "right": (1, 0), "left": (-1, 0), "up": (0, -1), "down": (0, 1),
    "upright": (0.7, -0.7), "upleft": (-0.7, -0.7),
    "downright": (0.7, 0.7), "downleft": (-0.7, 0.7),
}
KEYS = {"back": "4", "home": "3", "menu": "82", "enter": "66", "space": "62", "recent": "187"}


mark_id = 0


def set_mark():
    """Writes a marker line into logcat; wait_log only looks at lines AFTER the latest marker."""
    global mark_id
    mark_id += 1
    subprocess.run(["adb", "shell", "log", "-p", "i", "-t", "SERENFLOW", "MARK%d" % mark_id], capture_output=True)
    time.sleep(0.4)


def log_since_mark():
    text = logcat()
    i = text.rfind("MARK%d" % mark_id) if mark_id else -1
    return text[i:] if i >= 0 else text


def adb(*args):
    return subprocess.run(["adb", *args], capture_output=True, text=True).stdout


def adb_bg(*args):
    return subprocess.Popen(["adb", *args], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def screencap(path):
    with open(path, "wb") as f:
        subprocess.run(["adb", "exec-out", "screencap", "-p"], stdout=f)


def screen_size():
    tmp = os.path.join(out_dir, ".size.png")
    screencap(tmp)
    try:
        with open(tmp, "rb") as f:
            w, h = struct.unpack(">II", f.read(24)[16:24])
    except Exception:
        w, h = 1280, 720
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)
    return w, h


def take_shot(name):
    global shot_n
    shot_n += 1
    fn = "%02d_%s.png" % (shot_n, re.sub(r"[^A-Za-z0-9_-]", "_", name))
    screencap(os.path.join(out_dir, fn))
    return fn


def coord(tok, total):
    return int(float(tok[:-1]) / 100.0 * total) if tok.endswith("%") else int(float(tok))


def game_scale(w, h):
    # The game uses a 1280x720 base with "keep aspect / expand" stretching.
    return min(w / 1280.0, h / 720.0)


def hud_layout(w, h):
    """Screen positions (px) of the circuit HUD controls. Mirrors circuit/game_hud.gd layout() with the default
    safe margins (16 / 12 viewport units). Returns (pad_center, pad_size, shoot, jump)."""
    import math
    s = game_scale(w, h)
    W, H = w / s, h / s                      # viewport units (the game uses 'expand' stretching)
    ml, mr, mb = 16.0, 16.0, 12.0
    psize = min(H * 0.76, W * 0.4) * 0.72
    pc = (max(psize * 0.58, ml + psize * 0.5), H - max(psize * 0.58, mb + psize * 0.5))
    rs = max(30.0, H * 0.12 * 1.04)          # BTN_MULT
    rsb = rs * 1.0                           # SHOOT_MULT
    sc = (W - max(rs * 2.3, mr + rsb * 1.4), H - max(rs * 2.1, mb + rsb * 1.4))
    a = math.radians(100.0)
    jump = (sc[0] + math.cos(a) * rs * 3.1, sc[1] - math.sin(a) * rs * 3.1)
    px = lambda p: (int(p[0] * s), int(p[1] * s))
    return px(pc), psize * s, px(sc), px(jump)


def gesture(swipe_args, secs, shot_spec):
    p = adb_bg("shell", "input", "swipe", *[str(a) for a in swipe_args], str(int(secs * 1000)))
    note = ""
    if shot_spec:
        name, at = shot_spec
        time.sleep(at)
        note = " [%s]" % take_shot(name)
    p.wait()
    return note


def logcat():
    return adb("logcat", "-d")


def alive():
    return bool(adb("shell", "pidof", PKG).strip())


def run_command(tokens, shot_spec):
    cmd, args = tokens[0].lower(), tokens[1:]

    if cmd == "mark":
        set_mark()
        return True, ""
    if cmd == "wait_log":
        timeout = 30.0
        words = list(args)
        if words and re.fullmatch(r"[0-9]+", words[-1]):
            timeout = float(words.pop())
        pattern = " ".join(words)
        end = time.time() + timeout
        started = time.time()
        while time.time() < end:
            if re.search(pattern, log_since_mark()):
                return True, ""
            if time.time() - started > 20 and not alive():
                return False, "app is not running (crashed?) while waiting for: " + pattern
            time.sleep(1.0)
        return False, "not seen within %ds: %s" % (timeout, pattern)
    if cmd == "tap_ui":
        # find the screen position the game printed for this UI element: "SEREN: target <name> <x> <y>"
        found = re.findall(r"SEREN: target %s ([0-9.]+) ([0-9.]+)" % re.escape(args[0]), logcat())
        if not found:
            return False, "no UI target named '%s' in the log" % args[0]
        fx, fy = float(found[-1][0]), float(found[-1][1])
        w, h = screen_size()
        x, y = int(fx * w), int(fy * h)
        set_mark()
        adb("shell", "input", "swipe", str(x), str(y), str(x), str(y), "120")
        return True, "(%d,%d)" % (x, y)
    if cmd == "wait":
        time.sleep(float(args[0]))
        return True, ""
    if cmd == "shot":
        return True, take_shot(args[0])
    if cmd == "launch":
        set_mark()
        adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
        return True, ""
    if cmd == "restart":
        adb("shell", "am", "force-stop", PKG)
        time.sleep(1)
        adb("shell", "monkey", "-p", PKG, "-c", "android.intent.category.LAUNCHER", "1")
        return True, ""
    if cmd == "stop":
        adb("shell", "am", "force-stop", PKG)
        return True, ""
    if cmd == "clear_data":
        adb("shell", "pm", "clear", PKG)
        return True, ""
    if cmd == "key":
        set_mark()
        adb("shell", "input", "keyevent", KEYS.get(args[0].lower(), args[0]))
        return True, ""
    if cmd == "rotate":
        adb("shell", "settings", "put", "system", "accelerometer_rotation", "0")
        adb("shell", "settings", "put", "system", "user_rotation", "1" if args[0].lower() == "landscape" else "0")
        return True, ""
    if cmd == "stick":
        w, h = screen_size()
        s = game_scale(w, h)
        dx, dy = DIRS[args[0].lower()]
        (sx, sy), psz, _shoot, _jump = hud_layout(w, h)
        ex, ey = int(sx + dx * 0.40 * psz), int(sy + dy * 0.40 * psz)
        return True, gesture([sx, sy, ex, ey], float(args[1]), shot_spec).strip()
    if cmd == "jump":
        w, h = screen_size()
        s = game_scale(w, h)
        _pad, _psz, _shoot, (jx, jy) = hud_layout(w, h)
        return True, gesture([jx, jy, jx, jy], float(args[0]), shot_spec).strip()
    if cmd == "fire":
        w, h = screen_size()
        s = game_scale(w, h)
        _pad, _psz, (fx, fy), _jump = hud_layout(w, h)
        return True, gesture([fx, fy, fx, fy], float(args[0]), shot_spec).strip()
    if cmd == "look":
        # drag a finger on the right half of the screen (FPS camera look)
        w, h = screen_size()
        s = game_scale(w, h)
        dx, dy = DIRS[args[0].lower()]
        sx, sy = int(w * 0.62), int(h * 0.40)
        ex, ey = int(sx + dx * 320 * s), int(sy + dy * 320 * s)
        return True, gesture([sx, sy, ex, ey], float(args[1]), shot_spec).strip()
    if cmd == "tap":
        w, h = screen_size()
        x, y = coord(args[0], w), coord(args[1], h)
        adb("shell", "input", "tap", str(x), str(y))
        return True, "(%d,%d)" % (x, y)
    if cmd == "hold":
        w, h = screen_size()
        x, y = coord(args[0], w), coord(args[1], h)
        return True, gesture([x, y, x, y], float(args[2]), shot_spec).strip()
    if cmd == "swipe":
        w, h = screen_size()
        pts = [coord(args[0], w), coord(args[1], h), coord(args[2], w), coord(args[3], h)]
        return True, gesture(pts, float(args[4]), shot_spec).strip()
    if cmd == "clear_log":
        adb("logcat", "-c")
        return True, ""
    if cmd == "expect_alive":
        return (alive(), "" if alive() else "app is not running (crashed or closed)")
    if cmd == "expect_log":
        pattern = " ".join(args)
        found = re.search(pattern, logcat()) is not None
        return found, "" if found else "pattern not found in log: " + pattern
    if cmd == "expect_no_log":
        pattern = " ".join(args)
        found = re.search(pattern, logcat()) is not None
        return (not found), "" if not found else "unexpected pattern in log: " + pattern
    return False, "unknown command '%s'" % cmd


def main():
    with open(flow_path, encoding="utf-8") as f:
        lines = f.read().splitlines()

    for raw in lines:
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.lower().startswith("section"):
            title = line[7:].strip()
            print("\n=== %s ===" % title)
            results.append((None, line, title))
            continue

        shot_spec = None
        if "|" in line:
            line, extra = [p.strip() for p in line.split("|", 1)]
            et = extra.split()
            if len(et) >= 3 and et[0].lower() == "shot":
                shot_spec = (et[1], float(et[2]))
        tokens = line.split()
        try:
            ok, detail = run_command(tokens, shot_spec)
        except Exception as e:  # bad arguments etc.
            ok, detail = False, "error: %s" % e
        print(("  OK   " if ok else "  FAIL ") + line + ("  -> " + detail if detail else ""))
        results.append((ok, line, detail))

    # Always finish with a log dump and a crash check
    with open(os.path.join(out_dir, "logcat.txt"), "w", encoding="utf-8") as f:
        f.write(logcat())

    failed = [r for r in results if r[0] is False]
    md = ["### %s — %s" % (device, "FAILED" if failed else "passed"), ""]
    for ok, line, detail in results:
        if ok is None:
            md.append("\n**%s**\n" % detail)
        else:
            md.append("- %s `%s`%s" % ("✅" if ok else "❌", line, (" — " + detail) if detail else ""))
    report = "\n".join(md) + "\n"
    with open(os.path.join(out_dir, "report.md"), "w", encoding="utf-8") as f:
        f.write(report)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(report + "\n")

    if failed:
        print("\n%d step(s) FAILED. Relevant log lines:" % len(failed))
        for l in [x for x in logcat().splitlines() if re.search(r"FATAL|AndroidRuntime|godot|signal", x, re.I)][-60:]:
            print("  " + l)
    sys.exit(1 if failed else 0)


main()
