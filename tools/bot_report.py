#!/usr/bin/env python3
"""Builds a playtest report from tools/run_bots.sh output.

    python3 tools/bot_report.py OUTDIR

Writes OUTDIR/report.md and OUTDIR/index.html (a gallery with the bug list),
using each bot's report.json and log.txt.
"""
import html
import json
import re
import sys
from pathlib import Path

NOISE = [
    'Parameter "m" is null', "mesh_storage", "ALSA", "All audio drivers failed",
    'Condition "status < 0"', "RID allocations", "leaked at exit", "still in use at exit",
    "ObjectDB instances leaked", "Pages in use exist at exit",
]


def engine_errors(log: Path) -> list:
    """SCRIPT ERROR / ERROR / WARNING lines from Godot's output, minus known noise."""
    out, lines = [], log.read_text(errors="replace").splitlines() if log.exists() else []
    for i, line in enumerate(lines):
        if not re.match(r"^(SCRIPT ERROR|ERROR|WARNING):", line):
            continue
        where = lines[i + 1].strip() if i + 1 < len(lines) and lines[i + 1].strip().startswith("at:") else ""
        text = f"{line.strip()} {where}".strip()
        if any(n in text for n in NOISE):
            continue
        out.append(text)
    counted = {}
    for t in out:
        counted[t] = counted.get(t, 0) + 1
    return [{"text": t, "count": c} for t, c in counted.items()]


def main() -> None:
    root = Path(sys.argv[1])
    bots = []
    for d in sorted(p for p in root.iterdir() if (p / "report.json").exists()):
        rep = json.loads((d / "report.json").read_text())
        rep["dir"] = d.name
        rep["engine_errors"] = engine_errors(d / "log.txt")
        bots.append(rep)
    for d in sorted(p for p in root.iterdir() if p.is_dir() and not (p / "report.json").exists()):
        bots.append({"persona": d.name, "dir": d.name, "crashed": True, "issues": [], "shots": [],
                     "engine_errors": engine_errors(d / "log.txt"), "daily": [], "counters": {}})

    order = {"bug": 0, "possible": 1, "bot": 2}
    md = ["# Bot playtest report", ""]
    for b in bots:
        if b.get("crashed"):
            md.append(f"- **{b['persona']}**: did not finish (crash or timeout); see {b['dir']}/log.txt")
            continue
        n = {s: sum(1 for i in b["issues"] if i["severity"] == s) for s in order}
        cut = "" if b.get("finished", True) else " (stopped early: timeout or crash, report from its last morning)"
        md.append(f"- **{b['persona']}**{cut}: played to day {b['final_day']}, ended with ${b['money']:,.0f}, level {b['level']}; "
                  f"{n['bug']} bugs, {n['possible']} possible, {n['bot']} bot notes, {len(b['engine_errors'])} engine errors; "
                  f"{b['wall_seconds']/60:.0f} min")
    md.append("")
    for b in bots:
        md.append(f"## {b['persona']}")
        for i in sorted(b["issues"], key=lambda i: order[i["severity"]]):
            shot = f" ({i['shot']})" if i.get("shot") else ""
            md.append(f"- [{i['severity']}] **{i['kind']}** x{i['count']}: {i['msg']} (day {i['day']} {i['time']}, task: {i['task']}){shot}")
        for e in b["engine_errors"]:
            md.append(f"- [engine] x{e['count']}: `{e['text']}`")
        if b.get("daily"):
            md.append("")
            md.append("| Day | Season | Weather | Money | Level |")
            md.append("|---|---|---|---|---|")
            for dd in b["daily"]:
                md.append(f"| {dd['day']} | {dd['season']} | {dd['weather']} | ${dd['money']:,.0f} | {dd['level']} |")
        md.append("")
    (root / "report.md").write_text("\n".join(md) + "\n")

    # HTML gallery
    h = ['<!DOCTYPE html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">',
         "<title>Willowmere Acres: bot playtest</title><style>",
         "body{font:15px/1.5 system-ui,sans-serif;margin:0;background:#15171a;color:#e8e4dc}main{max-width:1200px;margin:auto;padding:24px}",
         "h1{font:600 28px Georgia,serif;letter-spacing:.04em}h2{font:600 20px Georgia,serif;margin-top:36px;border-bottom:1px solid #333;padding-bottom:6px}",
         ".grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:14px}figure{margin:0;background:#1f2226;border-radius:6px;overflow:hidden}",
         "figure img{width:100%;display:block}figcaption{padding:8px 10px;font-size:13px;color:#bdb7ad}",
         ".sev{display:inline-block;font-size:11px;padding:1px 7px;border-radius:9px;margin-right:6px;text-transform:uppercase;letter-spacing:.05em}",
         ".bug{background:#c8423a;color:#fff}.possible{background:#b58a2a;color:#fff}.bot{background:#444;color:#ccc}.engine{background:#6a3fb0;color:#fff}",
         "li{margin:4px 0}code{font-size:12px;color:#d8c9a8}</style></head><body><main>",
         "<h1>Willowmere Acres: bot playtest</h1><ul>"]
    for line in md[2:2 + len(bots)]:
        h.append("<li>" + html.escape(line[2:]).replace("**", "") + "</li>")
    h.append("</ul>")
    for b in bots:
        h.append(f"<h2>{html.escape(b['persona'].capitalize())}</h2>")
        items = sorted(b["issues"], key=lambda i: order[i["severity"]])
        if items or b["engine_errors"]:
            h.append("<ul>")
            for i in items:
                h.append(f'<li><span class="sev {i["severity"]}">{i["severity"]}</span>{html.escape(i["msg"])} '
                         f'<small>(day {i["day"]} {i["time"]}, x{i["count"]})</small></li>')
            for e in b["engine_errors"]:
                h.append(f'<li><span class="sev engine">engine</span><code>{html.escape(e["text"])}</code> x{e["count"]}</li>')
            h.append("</ul>")
        figs = [(s["file"], f'{s["caption"]} · day {s["day"]}, {s["time"]}') for s in b["shots"]]
        figs += [(i["shot"], "Bug evidence: " + i["msg"]) for i in items if i.get("shot")]
        if figs:
            h.append('<div class="grid">')
            for f, cap in figs:
                h.append(f'<figure><img loading="lazy" src="{b["dir"]}/{f}" alt="{html.escape(cap)}"><figcaption>{html.escape(cap)}</figcaption></figure>')
            h.append("</div>")
    h.append("</main></body></html>")
    (root / "index.html").write_text("\n".join(h))
    print((root / "report.md").read_text())


if __name__ == "__main__":
    main()
