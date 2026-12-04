#!/usr/bin/env python3
"""Conservative domain selection from changed paths, not elapsed-time heuristics."""
import argparse
import json
import os
from pathlib import Path
import re
import subprocess
import urllib.parse
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
GROUPS = {
    "expansion": ("perilous_dark", "writhing_fumes", "ishers_weapon_shop", "dog_days", "malcor", "folio", "expedition", "content_profile", "rule_hooks", "battle_scenario_action", "scenario_objectives", "scenario_setup_audit", "red_king_floor_parity"),
    "turn": ("turn", "group", "time_magic", "creatures", "creature_traits", "victory_and_bot_replay", "battle_snapshot", "hotseat_ownership", "perilous_dark", "writhing_fumes"),
    "combat": ("melee", "shooting", "combat", "creature", "displacement", "fury", "wards", "status_effects", "player_actions", "writhing_fumes", "floor_wraith", "floor_fury"),
    "magic": ("spell", "casting", "magic", "resistance", "summon", "illusion", "runes", "wards", "scroll", "power_pool", "shatterstar", "decay", "plane_walk", "insects", "beauty", "writhing_fumes", "perilous_dark"),
    "movement": ("movement", "navigation", "route", "geom", "elevation", "climb", "floor", "layered", "boundary", "swimming", "battle_deployment", "battle_move", "shared_", "terrain", "architecture", "bot_budget"),
    "ai": ("bot", "tactical", "magic_planning", "sim", "victory_and_bot_replay", "writhing_fumes", "soldier_orders", "layered_tactics"),
    "campaign": ("campaign", "base", "roster", "warband", "injur", "ritual", "preparation", "presets", "content_profile", "writhing_fumes"),
    "treasure": ("treasure", "scenario", "victory", "shrinking", "writhing_fumes", "campaign", "battle_followup"),
    "equipment": ("gear", "equipment", "potion", "fate", "weapon", "caster_loadout", "global_consumables", "transference", "power_pool", "combat"),
    "battle_ui": ("battle_", "player_actions", "context_controls", "ruler", "camera", "readability", "action_art", "hotseat", "roll_summary", "soldier", "spell_followup", "figure_inspector", "group_draft"),
    "menus": ("campaign", "roster", "warband", "phone_safe_area", "menu", "reference", "spell_synergy", "headquarters", "content_profile", "presets"),
    "visual": ("miniature", "sculpt", "school_art", "visual", "render", "environment", "scenic", "district", "ground_profiles", "exterior", "architecture", "camera", "boundary_view"),
}
SMOKES = {
    "player": "player_smoke.gd", "scenario": "scenario_ui_smoke.gd",
    "roster": "roster_smoke.gd", "inventory": "inventory_smoke.gd",
    "title": "title_smoke.gd", "layered_demo": "layered_demo_smoke.gd",
    "layered_skirmish": "layered_skirmish_smoke.gd", "main": "",
}

def plan(paths, files, full=False):
    groups, selected, smokes, changed_classes = set(), set(), set(), set()
    runtime = False
    bake = False
    for p in paths:
        name = Path(p).stem
        if p.startswith("docs/") or p.endswith((".md", ".uid")) or p == ".github/android-build-request.txt":
            continue
        if p.startswith(".github/workflows/") or p.startswith("tools/ci_") or p == "tests/run_tests.gd":
            # Selector/runner changes themselves require a real end-to-end check.
            if p in (".github/workflows/ci.yml", "tools/ci_impact.py", "tests/run_tests.gd"):
                runtime = True
                groups.add("expansion")
            continue
        runtime = True
        if p.startswith("tests/unit/"):
            if Path(p).name in files:
                selected.add(Path(p).name)
            continue
        if p.startswith("tests/"):
            smokes.update(k for k,v in SMOKES.items() if v == Path(p).name)
            if p in ("tests/test_case.gd", "tests/loaded_dice.gd"):
                full = True
            continue
        if p == "project.godot" or p.startswith("src/core/util/") and name != "content_profile":
            full = True
            continue
        if p.endswith(".gd"):
            source = ROOT / p
            if source.exists():
                m = re.search(r"^class_name\s+(\w+)", source.read_text(errors="replace"), re.M)
                if m:
                    changed_classes.add(m.group(1))
        before = len(groups)
        if p.startswith("src/core/scenarios/") or p.startswith("data/expansions/") or name == "expansions":
            groups.add("expansion")
            if "red_king" in p:
                selected.update(f for f in files if "red_king" in f)
            if name in ("expansions","scenario_loader"):
                groups.update(("campaign","treasure"))
                smokes.update(("scenario","title"))
        if p.startswith("src/core/state/"):
            if name in ("turn_flow","game_state","controller_activation","pack_rules"):
                groups.add("turn")
            elif name in ("scenario_loader","encounter_actions","battle_scenario_action"):
                groups.update(("expansion","treasure"))
            elif name == "controller_combat":
                groups.add("combat")
            elif "movement" in name or "deployment" in name:
                groups.add("movement")
            else:
                full = True
        for prefix, group in [
            ("src/core/rules/turn/","turn"), ("src/core/rules/combat/","combat"),
            ("src/core/rules/magic/","magic"), ("src/core/rules/movement/","movement"),
            ("src/core/rules/treasure/","treasure"), ("src/core/rules/equipment/","equipment"),
            ("src/core/rules/creatures/","combat"), ("src/core/layered/","movement"),
            ("src/core/ai/","ai"), ("src/core/campaign/","campaign"), ("src/core/figures/","combat"),
            ("src/view/battle/","battle_ui"), ("src/view/hud/","menus"),
            ("data/scenarios/","expansion"), ("data/boards/","movement"),
        ]:
            if p.startswith(prefix):
                groups.add(group)
        if p.startswith("src/view/battle/"):
            smokes.add("player")
            if "floor" in name or "layered" in name:
                smokes.add("layered_skirmish")
        elif p.startswith("src/view/hud/"):
            if any(x in name for x in ("warband","roster","portrait","workshop","safe_area","theme")):
                smokes.add("roster")
            if any(x in name for x in ("campaign","inventory","equipment","workshop")):
                smokes.add("inventory")
            if any(x in name for x in ("title","home","launch","expansion","scenario","briefing","safe_area")):
                smokes.update(("title","scenario"))
            if not smokes:
                smokes.add("player")
        elif p.startswith("src/view/") or p.startswith("assets/"):
            groups.add("visual")
            if any(x in p for x in ("miniature","sculpt","baked","model","terrain_art")):
                bake = True
            smokes.add("main")
        if p.startswith("data/") and not p.startswith(("data/scenarios/","data/boards/","data/expansions/")):
            if name in ("spells","schools"):
                groups.update(("magic","campaign"))
            elif name in ("figures","weapons","encounters"):
                groups.update(("combat","ai","campaign"))
            elif name in ("terrain","visual_palettes","exterior_profiles"):
                groups.update(("movement","visual"))
            elif name in ("action_labels",):
                groups.add("battle_ui")
                smokes.add("player")
            elif name != "expansions":
                groups.update(("campaign","equipment"))
        if p.startswith("src/core/") and len(groups)==before and not any(p.startswith(x) for x in ("src/core/scenarios/","src/core/state/","src/core/rules/","src/core/ai/","src/core/campaign/","src/core/layered/","src/core/figures/")):
            full = True
        if name in ("rule_hooks","game_controller","game_state","battle_snapshot","battle_record","figure","board","floor_layout","move_grid"):
            # Common invariants affect multiple rules and saved/replayed battles.
            groups.update(("turn","combat","magic","movement","treasure","equipment","ai","campaign"))
        if p.startswith("src/core/") and not groups:
            full = True
        if p.startswith(("data/scenarios/", "data/boards/")):
            stem = name.removeprefix("pd_")
            selected.update(f for f in files if stem in f)
        if p.startswith("src/core/scenarios/perilous_dark/"):
            selected.update(f for f in files if name in f)
    for group in groups:
        selected.update(f for f in files if any(term in f for term in GROUPS[group]))
    if changed_classes:
        # Also include direct class references even outside their nominal domain.
        rx = re.compile(r"\b(?:" + "|".join(map(re.escape, sorted(changed_classes))) + r")\b")
        selected.update(f for f in files if rx.search((ROOT/"tests/unit"/f).read_text(errors="replace")))
    if full:
        selected = set(files)
        smokes = set(SMOKES)
        bake = True
        runtime = True
    if runtime and not selected and not smokes:
        selected = set(files)
        full = True
    return dict(runtime=runtime, full=full, tests=sorted(selected), smokes=sorted(smokes), bake=bake, groups=sorted(groups))

def verified_base(default, branch, head):
    """Reuse a successful CI run on the same branch, only if it is an ancestor.
    API errors and first runs fall back to the ordinary comparison.
    """
    token = os.environ.get("GH_TOKEN")
    repo = os.environ.get("GITHUB_REPOSITORY")
    if not token or not repo or not branch:
        return default
    params = urllib.parse.urlencode({"branch": branch, "status": "success", "per_page": 30})
    url = f"https://api.github.com/repos/{repo}/actions/workflows/ci.yml/runs?{params}"
    try:
        request = urllib.request.Request(url, headers={"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json", "User-Agent": "frostgame-ci-impact"})
        with urllib.request.urlopen(request, timeout=10) as response:
            runs = json.load(response).get("workflow_runs", [])
        for run in runs:
            sha = run.get("head_sha", "")
            if not re.fullmatch(r"[0-9a-f]{40}", sha) or sha == head:
                continue
            if subprocess.run(["git","merge-base","--is-ancestor",sha,head], cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0:
                continue
            # Do not regress behind the usual base if the candidate is older.
            if default and subprocess.run(["git","merge-base","--is-ancestor",default,sha], cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode != 0:
                continue
            print("Incremental comparison from verified CI:", sha)
            return sha
    except (OSError, ValueError) as error:
        print("Could not reuse CI baseline; using ordinary comparison:", error)
    return default

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--full", action="store_true")
    parser.add_argument("--base")
    parser.add_argument("--head", default="HEAD")
    parser.add_argument("--verified-branch")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    files = sorted(p.name for p in (ROOT/"tests/unit").glob("test_*.gd"))
    if args.self_test:
        assert not plan(["docs/notes.md"], files)["runtime"]
        assert plan(["src/core/scenarios/perilous_dark/writhing_fumes.gd"], files)["tests"].count("test_writhing_fumes.gd") == 1
        assert not plan(["src/core/scenarios/perilous_dark/writhing_fumes.gd"], files)["bake"]
        if "test_ishers_weapon_shop.gd" in files:
            assert "test_ishers_weapon_shop.gd" in plan(["data/scenarios/pd_ishers_weapon_shop.json"], files)["tests"]
        assert "roster" in plan(["src/view/hud/warband_setup.gd"], files)["smokes"]
        assert plan([], files, True)["tests"] == files
        print("Impact selector checks passed")
        return
    if args.verified_branch and not args.full:
        args.base = verified_base(args.base, args.verified_branch, args.head)
    full = args.full or not args.base or args.base == "0"*40
    paths = []
    if not full:
        try:
            paths = subprocess.check_output(["git","diff","--name-only","--no-renames","-z",args.base,args.head], cwd=ROOT).decode().split("\0")
            paths = [p for p in paths if p]
        except subprocess.CalledProcessError:
            full = True
    result = plan(paths, files, full)
    print(json.dumps(result, indent=2))
    if os.environ.get("GITHUB_OUTPUT"):
        with open(os.environ["GITHUB_OUTPUT"],"a") as out:
            for key in ("runtime","bake"):
                print(f"{key}={str(result[key]).lower()}", file=out)
            print("tests="+",".join(result["tests"]), file=out)
            print("smokes="+",".join(result["smokes"]), file=out)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"],"a") as out:
            print(f'### Impact selection\n{len(result["tests"])} of {len(files)} unit files; smoke: {", ".join(result["smokes"]) or "none"}; asset bake: {result["bake"]}.', file=out)
            print("Domains: "+", ".join(result["groups"]),file=out)

if __name__ == "__main__":
    main()
