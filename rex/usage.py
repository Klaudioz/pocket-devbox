"""Read provider quota windows without writing credentials or account data to disk."""
import curses
import datetime as dt
import json
import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

PROVIDERS = {"Claude": "cache", "Codex": "oauth", "Antigravity": "auto",
             "Z.ai": "api", "OpenCode Go": "api"}
IDS = {"Z.ai": "zai", "OpenCode Go": "opencodego"}
WINDOWS = {300: "5h", 10080: "week", 43200: "month"}


def read_json(command, env):
    result = subprocess.run(command, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                            stderr=subprocess.DEVNULL, timeout=25)
    return json.loads(result.stdout)


def quota(name, live=False):
    env = os.environ.copy()
    if name == "Claude":
        command = ["mcc", "usage", "--json"]
        if live:
            command.append("--all")
        entry = next(x for x in read_json(command, env) if x["name"] == "default")
        data = entry["usage"]
        windows = [(label, data[key]["percent"], data[key].get("resets_at"))
                   for key, label in (("five_hour", "5h"), ("weekly", "week")) if data.get(key)]
        return windows, "cache", data.get("updated_at")
    if name == "Z.ai" and not env.get("Z_AI_API_KEY"):
        auth = Path.home() / ".local/share/opencode/auth.json"
        if auth.exists():
            token = json.loads(auth.read_text()).get("zai-coding-plan", {}).get("key")
            if token:
                env["Z_AI_API_KEY"] = token
    provider = IDS.get(name, name.lower())
    record = read_json(["codexbar", "usage", "--provider", provider, "--source",
                        PROVIDERS[name], "--json", "--no-credits"], env)[0]
    data = record["usage"]
    source = record["source"]
    if name == "OpenCode Go" and source != "api":
        source = "estimate"
    if source == "offline":
        return [], "offline", None
    windows = []
    for key in ("primary", "secondary", "tertiary"):
        w = data.get(key)
        if w and w.get("usedPercent") is not None and w.get("usageKnown", True):
            minutes = w.get("windowMinutes")
            label = WINDOWS.get(minutes, f"{minutes}m" if minutes else key)
            windows.append((label, w["usedPercent"], w.get("resetsAt")))
    return windows, source, data.get("updatedAt")


def delta(stamp):
    return (dt.datetime.fromisoformat(stamp.replace("Z", "+00:00")).timestamp() - time.time())


def remaining(stamp):
    if not stamp:
        return "—"
    seconds = delta(stamp)
    if seconds <= 0:
        return "due"
    minutes = int(seconds / 60)
    if minutes >= 1440:
        return f"{minutes//1440}d{minutes%1440//60:02}h"
    return f"{minutes//60}h{minutes%60:02}m" if minutes >= 60 else f"{minutes}m"


def draw(screen, results, busy):
    h, width = screen.getmaxyx()
    screen.erase()

    def put(y, x, text, color=0, bold=False):
        if y < h and x < width - 1:
            screen.addnstr(y, x, text, width-x-1, curses.color_pair(color) |
                           (curses.A_BOLD if bold else 0))

    put(0, 1, "PLAN USAGE", 6, True)
    put(0, 16, "Used · resets in", 7)
    hint = "Updating…" if busy else "r refresh"
    put(0, max(36, width-len(hint)-2), hint, 6)
    col = min(32, max(10, (width-17)//3))
    for y, name in enumerate(PROVIDERS, 1):
        put(y, 1, name, 0, True)
        if name not in results:
            put(y, 16, "Loading…" if name in busy else "Unavailable", 3)
            continue
        windows, source, stamp = results[name]
        if not windows:
            put(y, 16, "Quota unavailable", 3)
            continue
        note = ""
        if source == "estimate":
            note = "local est."
        if source == "cache" and stamp:
            note = f"cache {max(0,int(-delta(stamp)/60))}m"
        x = 16
        for label, value, reset in windows:
            if x + col > width and col >= 16:
                break
            color = 1 if value >= 90 else 3 if value >= 70 else 2
            bar = min(8, max(0, col - 21))
            put(y, x, f"{label:5} {value:3.0f}%", color)
            if bar:
                filled = round(bar * max(0, min(100, value))/100)
                put(y, x+11, "█"*filled, color)
                put(y, x+11+filled, "·"*(bar-filled), 7)
            if col >= 18:
                put(y, x+11+bar+(1 if bar else 0), remaining(reset), 7)
            x += col
        if note:
            if x + len(note) < width:
                put(y, x, note, 3)
            else:
                if source == "estimate":
                    put(y, 1, "OpenCode Go ~", 3)
                elif name == "Claude":
                    put(y, 1, f"Claude {note[6:]}"[:14], 3)
    screen.refresh()


def fit_strip():
    # The Mac client may rebalance visible splits after session.new_split.
    if len(sys.argv) != 3 or not os.getenv("REX_BLOCK"):
        return
    time.sleep(0.8)
    session, anchor = sys.argv[1:]
    params = {"direction": "vertical", "before_block_id": anchor,
              "after_block_id": os.environ["REX_BLOCK"], "ratio": 0.80}
    try:
        subprocess.run(["rex", "api", "call", "-s", session, "session.resize_pane",
                        json.dumps(params)], stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=5)
    except (OSError, subprocess.TimeoutExpired):
        pass


def main(screen):
    curses.curs_set(0)
    curses.use_default_colors()
    for color in range(1, 8):
        curses.init_pair(color, color, -1)
    screen.timeout(400)
    results, jobs = {}, {}
    refresh_at = 0
    with ThreadPoolExecutor(max_workers=6) as pool:
        pool.submit(fit_strip)
        while True:
            key = screen.getch()
            if key in (ord("q"), 27):
                return
            if not jobs and (time.monotonic() >= refresh_at or key == ord("r")):
                jobs = {n: pool.submit(quota, n, key == ord("r")) for n in PROVIDERS}
                refresh_at = time.monotonic() + 300
            for name, job in list(jobs.items()):
                if job.done():
                    del jobs[name]
                    try:
                        results[name] = job.result()
                    except (OSError, ValueError, KeyError, IndexError, TypeError,
                            StopIteration, subprocess.TimeoutExpired):
                        results[name] = [], "unavailable", None
            draw(screen, results, jobs)


if __name__ == "__main__":
    curses.wrapper(main)
