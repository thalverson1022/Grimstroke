"""Validate and publish the M8 Practice fixtures and their rendered gallery."""

import argparse
from collections import Counter
from html import escape
import json
import os
from pathlib import Path
import shutil
import struct


ROOT = Path(__file__).resolve().parents[2]
FIXTURES = ROOT / "project/tests/fixtures/m8_reference_builds"
PLAYTEST_BUILDS = ROOT / "project/data/playtest"
BRACKETS = {"early": 15, "middle": 36, "late": 45, "ultra_late": 45}
PRIMARIES = {"assassin", "bladedancer", "shadow", "thief"}
VIEWS = {"talents": "Talent trees", "gear": "Equipment", "character": "Character sheet"}
CSS = """
:root { color-scheme: dark; font-family: system-ui,sans-serif; background: #181410; color: #f0e2c5; }
body { width: min(1440px, 94vw); margin: 3rem auto; }
h1,h2,h3 { font-family: Georgia,serif; font-weight: 500; }
h1 { font-size: clamp(2.2rem,5vw,4rem); margin: 0; } h2 { color: #edbe74; margin-top: 2.5rem; }
p { line-height: 1.55; } a { color: #f4c47b; } nav { display: flex; gap: 1.5rem; flex-wrap: wrap; }
article { border-top: 1px solid #544433; padding: 1rem 0 1.5rem; } h3 { margin: .35rem 0; font-size: 1.5rem; }
.meta { color: #d7c0a5; margin: .25rem 0; }
.views { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(310px,100%),1fr)); gap: 1rem; }
figure { margin: 0; } figcaption { margin: .5rem 0; }
img { display: block; width: 100%; background: #201a14; border: 1px solid #544433; }
"""


def relative_link(source, target):
    return escape(Path(os.path.relpath(target, source)).as_posix(), quote=True)


def validate(manifest, source):
    rows = manifest["builds"]
    identities = {(row["bracket"], row["primary"]) for row in rows}
    if len(rows) != 16 or identities != {(tier, primary) for tier in BRACKETS for primary in PRIMARIES}:
        raise ValueError("Expected exactly one build for every bracket and primary")
    if manifest["fight_attempts"] != 0:
        raise ValueError("Build authoring must have zero combat attempts")
    for row in rows:
        if row["id"] != f'{row["bracket"]}_{row["primary"]}':
            raise ValueError(f'Unexpected fixture identifier: {row["id"]}')
        native = json.loads((source / f'{row["id"]}.json').read_text(encoding="utf-8"))
        build = native["build"]
        if native["gold"] != manifest["reference_wallet"] or build["earned_talent_points"] != BRACKETS[row["bracket"]]:
            raise ValueError(f'Incorrect reference context: {row["id"]}')
        if sum(build["talent_ranks"].values()) != BRACKETS[row["bracket"]] or len(row["gear"]) != 7 or not row["macro"]:
            raise ValueError(f'Incomplete character: {row["id"]}')
        tier_mix = Counter(item["tier"] for item in row["gear"])
        expected = {
            "early": {"BASIC": 5, "MASTER": 2},
            "middle": {"BASIC": 2, "MASTER": 3, "EPIC": 2},
            "late": {"EPIC": 4, "CURSED": 1, "CHAOS": 1, "LEGENDARY": 1},
            "ultra_late": {"LEGENDARY": 6, "EPIC": 1},
        }[row["bracket"]]
        earned = row["id"] == "middle_assassin"
        if not earned and tier_mix != expected:
            raise ValueError(f'Incorrect gear mix: {row["id"]}: {dict(tier_mix)}')
        row["tier_counts"] = dict(tier_mix)
        for view in VIEWS:
            png = (source / f'{row["id"]}_{view}.png').read_bytes()
            if png[:8] != b"\x89PNG\r\n\x1a\n" or struct.unpack(">II", png[16:24]) != (1920, 1080):
                raise ValueError(f'Invalid capture: {row["id"]} {view}')


def gallery(manifest, source, destination):
    links = " ".join(f'<a href="#{name}">{name.replace("_", " ").title()}</a>' for name in BRACKETS)
    html = [f"""<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>M8 reference builds</title><style>{CSS}</style>
<h1>M8 reference builds</h1>
<p>Sixteen frozen Practice loadouts. Each uses one general-purpose sequence and a {manifest["reference_wallet"]:,}g reference wallet.</p>
<nav aria-label="Brackets">{links}</nav>"""]
    for bracket, points in BRACKETS.items():
        html.append(f'<section id="{bracket}"><h2>{bracket.replace("_", " ").title()} · {points} talent points</h2>')
        for row in manifest["builds"]:
            if row["bracket"] != bracket:
                continue
            display = f'{row["primary"].title()} / {row["secondary"].title()}'
            gear = ", ".join(f'{count} {tier.title()}' for tier, count in row["tier_counts"].items())
            talent_split = f'{row["primary_points"]}/{row["secondary_points"]}'
            save = relative_link(destination, PLAYTEST_BUILDS / f'{row["id"]}.json')
            html.append(f"""<article><h3>{display}</h3>
<p class="meta">{talent_split} talent split · {gear} · {escape(row["provenance"])}</p>
<p>{escape(" → ".join(row["macro"]))} · <a href="{save}">Practice save</a></p><div class="views">""")
            for view, label in VIEWS.items():
                png = relative_link(destination, source / f'{row["id"]}_{view}.png')
                html.append(f'<figure><a href="{png}"><img src="{png}" loading="lazy" alt="{display} {label.lower()}">'
                            f'<figcaption>{label}</figcaption></a></figure>')
            html.append("</div></article>")
        html.append("</section>")
    return "\n".join(html) + "\n</html>\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    source = next(args.report.rglob("manifest.json")).parent
    manifest = json.loads((source / "manifest.json").read_text(encoding="utf-8"))
    validate(manifest, source)
    FIXTURES.mkdir(parents=True, exist_ok=True)
    PLAYTEST_BUILDS.mkdir(parents=True, exist_ok=True)
    for row in manifest["builds"]:
        name = row["id"] + ".json"
        shutil.copyfile(source / name, PLAYTEST_BUILDS / name)
    (FIXTURES / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (args.report / "index.html").write_text(gallery(manifest, source, args.report.resolve()), encoding="utf-8")
    print("Published 16 native Practice saves and a gallery with 48 captures.")


if __name__ == "__main__":
    main()
