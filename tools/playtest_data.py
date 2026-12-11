#!/usr/bin/env python3
"""Builds a publishable playtest page from tools/run_bots.sh output.

    python3 tools/playtest_data.py OUTDIR PAGEDIR [findings.json]

PAGEDIR gets index.html (from tools/playtest_page.html), data.json and img/*.jpg.
findings.json (optional) is a hand-written list of {title, detail, where, status, shot}
that replaces the raw issue list; shot is "persona/file.png".
"""
import json
import shutil
import sys
from pathlib import Path

from PIL import Image

LABELS = {
    "farmer": ("The farmer", "Drives the tractor: plows, sows with the seeder, waters, harvests, unloads at the silo, refuels and sells at the market."),
    "rancher": ("The rancher", "Buys animals and feed, does the rounds of the coop, barn, sty and sheep fold, plants by hand from the item wheel and pets the dog."),
    "life": ("The homebody", "Goes through the Settings menu, learns skills in the journal, fishes, chats with Rosa, reads, decorates and cooks."),
    "chaos": ("The button masher", "Presses random buttons and sticks, opens and closes every menu, and never goes to bed, so it passes out each night."),
}
ORDER = ["farmer", "rancher", "life", "chaos"]


def nice(caption: str) -> str:
    """Bot captions use internal persona names; say them as the page does."""
    for a, b in (("Life heads", "The homebody heads"), ("Chaos bot mid-mash", "The button masher, mid-mash"),
                 ("Farmer ", "The farmer "), ("Rancher ", "The rancher ")):
        if caption.startswith(a):
            caption = b + caption[len(a):]
    return caption


def jpg(src: Path, dst: Path) -> str:
    dst.parent.mkdir(parents=True, exist_ok=True)
    im = Image.open(src).convert("RGB")
    if im.width > 1280:
        im = im.resize((1280, round(im.height * 1280 / im.width)), Image.LANCZOS)
    im.save(dst, "JPEG", quality=82, optimize=True, progressive=True)
    return dst.as_posix()


def main() -> None:
    root, page = Path(sys.argv[1]), Path(sys.argv[2])
    findings = json.loads(Path(sys.argv[3]).read_text()) if len(sys.argv) > 3 else None
    if page.exists():
        shutil.rmtree(page)
    (page / "img").mkdir(parents=True)

    def img(persona: str, file: str) -> str:
        name = f"{persona}_{Path(file).stem}.jpg"
        jpg(root / persona / file, page / "img" / name)
        return f"img/{name}"

    bots, total_days, total_shots = [], 0, 0
    for p in ORDER:
        rp = root / p / "report.json"
        if not rp.exists():
            continue
        r = json.loads(rp.read_text())
        label, desc = LABELS.get(p, (p.capitalize(), ""))
        shots = [{"src": img(p, s["file"]), "caption": nice(s["caption"]), "day": s["day"], "time": s["time"],
                  "season": s.get("season", "")} for s in r["shots"] if (root / p / s["file"]).exists()
                 and (not bots or "title" not in s["file"])]   # the title screen once is enough
        total_days += max(0, r["final_day"] - 1)
        total_shots += len(shots)
        bots.append({"label": label, "desc": desc, "final_day": r["final_day"], "money": r["money"],
                     "level": r["level"], "shots": shots, "daily": r.get("daily", []),
                     "timeline": [t for t in r.get("timeline", []) if "first picture" not in t]})

    if findings is None:
        findings = []
        for p in ORDER:
            rp = root / p / "report.json"
            if rp.exists():
                for i in json.loads(rp.read_text())["issues"]:
                    findings.append({"title": i["msg"], "detail": i["kind"], "status": "open" if i["severity"] == "bug" else "watch" if i["severity"] == "possible" else "bot",
                                     "where": f"{p}, day {i['day']} {i['time']}", "shot": f"{p}/{i['shot']}" if i.get("shot") else ""})
    for f in findings:
        if f.get("shot"):
            persona, file = f["shot"].split("/", 1)
            f["shot"] = img(persona, file) if (root / persona / file).exists() else ""

    fixed = sum(1 for f in findings if f["status"] == "fixed")
    hero_want = sys.argv[4] if len(sys.argv) > 4 else ""
    hero = next((s for b in bots for s in b["shots"] if hero_want and hero_want in s["src"]), None) or \
        next((s for b in bots for s in b["shots"][1:]), None)
    data = {
        "title": f"Four bots played {total_days} days of Willowmere Acres and found {fixed} bugs, all now fixed" if fixed and fixed == sum(1 for f in findings if f['status'] in ('fixed', 'open')) else f"Four bots played {total_days} days of Willowmere Acres",
        "subtitle": "Each bot played with a simulated controller, the way you would on the AYN Thor, while a checker watched the game state every frame and photographed anything that looked wrong.",
        "hero": hero,
        "figures": [[str(total_days), "in-game days played"], [str(total_shots), "pictures taken"], [str(fixed), "bugs fixed"],
                    [str(sum(1 for f in findings if f['status'] in ('open', 'watch'))), "left to look at"]],
        "bug_lede": "Real game bugs come first, then things worth a look, then places where the bot itself was clumsy (not the game's fault). Click a picture to see it full size.",
        "findings": findings,
        "bots": bots,
        "footnote": "Bots ran the Windows/Linux build of Godot 4.3 at a fixed 30 frames per second with the Ultra graphics preset, each with its own save folder. Every morning each bot also saved, reloaded and saved again and compared the two files.",
    }
    (page / "data.json").write_text(json.dumps(data, indent=1))
    shutil.copy(Path(__file__).with_name("playtest_page.html"), page / "index.html")
    print(f"{page}: {total_shots} pictures, {len(findings)} findings")


if __name__ == "__main__":
    main()
