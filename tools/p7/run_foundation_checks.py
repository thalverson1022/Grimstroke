"""Run focused P7 checks in a fresh copy with disposable user data."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import time
from save_timing_instrumentation import instrument_save_system

ROOT = Path(__file__).resolve().parents[2]
GODOT = Path(r"F:\Applications\Godot\Godot_v4.7-stable_win64.exe")
ERRORS = re.compile(r"SCRIPT ERROR|Assertion failed|Parse Error|Compile Error|FAILED")


def run(command, env, log, timeout):
    startup = None
    if os.name == "nt":
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 0
    start = time.monotonic()
    with log.open("w", encoding="utf-8") as stream:
        proc = subprocess.Popen(command, env=env, stdout=stream,
                                stderr=subprocess.STDOUT, startupinfo=startup)
        timed_out = False
        script_error = False
        while proc.poll() is None:
            timed_out = time.monotonic() - start > timeout
            script_error = bool(re.search(r"SCRIPT ERROR|Assertion failed|Compile Error|FAILED",
                                          log.read_text(encoding="utf-8", errors="replace")))
            if timed_out or script_error:
                # Run the engine itself, not its Windows console launcher, so
                # this handle owns the process that must stop on a test error.
                proc.kill()
                break
            time.sleep(0.2)
        proc.wait()
    return {"exit_code": proc.returncode, "timed_out": timed_out, "script_error": script_error,
            "seconds": round(time.monotonic() - start, 2), "command": command}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", type=Path, default=GODOT)
    parser.add_argument("--report-name", required=True)
    parser.add_argument("--tests", nargs="+", default=["p7_m2_t2_foundation_test"])
    parser.add_argument("--timeout", type=int, default=240)
    parser.add_argument("--visual", action="store_true", help="Render tests for UI screenshots; import remains headless")
    parser.add_argument("--renderer", choices=["gl_compatibility", "forward_plus", "mobile"],
                        default="gl_compatibility", help="Renderer for visual tests")
    parser.add_argument("--profile-save-timing", action="store_true",
                        help="Instrument save stages in the disposable copy only")
    parser.add_argument("--omit-cached-class", action="append", default=[],
                        help="Remove a global script class from the disposable cache after import to test stale-editor startup")
    parser.add_argument("--omit-texture-import", action="append", default=[],
                        help="Remove a texture's generated cache in the disposable copy after import")
    args = parser.parse_args()
    if os.name == "nt" and args.godot.name.endswith("_console.exe"):
        engine = args.godot.with_name(args.godot.name.replace("_console.exe", ".exe"))
        if not engine.is_file():
            parser.error("Use the Godot engine executable rather than its console launcher")
        args.godot = engine
    if not re.fullmatch(r"[a-z0-9_]+", args.report_name):
        parser.error("Invalid report name")
    for name in args.tests:
        if not re.fullmatch(r"[a-z0-9_]+", name) or not (ROOT / "project/tests" / (name + ".gd")).is_file():
            parser.error("Unknown test: " + name)
    output = ROOT / "project/reports" / args.report_name
    output.mkdir(parents=True, exist_ok=False)
    scratch = Path(tempfile.mkdtemp(prefix="grimstroke_p7_"))
    project = scratch / "project"
    shutil.copytree(ROOT / "project", project,
                    ignore=shutil.ignore_patterns(".godot", "reports", "tmp", "prototype_saves"))
    if args.profile_save_timing:
        (output / "save_timing_instrumentation.json").write_text(
            json.dumps(instrument_save_system(project), indent=2), encoding="utf-8")
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA"):
        env[key] = str(scratch / "userdata" / key)
        Path(env[key]).mkdir(parents=True)
    (output / "workspace.json").write_text(json.dumps({"scratch": str(scratch),
        "project": str(project), "APPDATA": env["APPDATA"],
        "LOCALAPPDATA": env["LOCALAPPDATA"]}, indent=2), encoding="utf-8")
    manifest = {}
    for folder in ("scripts", "scenes", "tests"):
        for path in (project / folder).rglob("*.gd"):
            manifest[str(path.relative_to(project))] = hashlib.sha256(path.read_bytes()).hexdigest()
    (output / "source_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    base = [str(args.godot), "--headless", "--path", str(project), "--audio-driver", "Dummy"]
    print("Importing fresh disposable project: " + str(project), flush=True)
    imported = run(base + ["--editor", "--import"], env, output / "import.log", args.timeout)
    import_text = (output / "import.log").read_text(encoding="utf-8", errors="replace")
    imported["pass"] = imported["exit_code"] == 0 and not ERRORS.search(import_text)
    first_import = None
    # Fresh Godot imports can load the theme before its fonts have been imported.
    # Retain that evidence, then require a clean second import of this same copy.
    parse_lines = [line for line in import_text.splitlines() if "Parse Error" in line]
    if (imported["exit_code"] == 0 and parse_lines
            and all("ui_theme.tres" in line and "assets/fonts/" in line for line in parse_lines)
            and not re.search(r"SCRIPT ERROR|Compile Error|Assertion failed", import_text)):
        first_import = imported
        imported = run(base + ["--editor", "--import"], env, output / "import_second.log", args.timeout)
        import_text = (output / "import_second.log").read_text(encoding="utf-8", errors="replace")
        imported["pass"] = imported["exit_code"] == 0 and not ERRORS.search(import_text)
    rows = []
    if imported["pass"] and args.omit_cached_class:
        cache = project / ".godot/global_script_class_cache.cfg"
        cache_text = cache.read_text(encoding="utf-8")
        entries = re.findall(r"\{[^{}]*\}", cache_text)
        for name in args.omit_cached_class:
            matching = [entry for entry in entries if f'"class": &"{name}"' in entry]
            if len(matching) != 1:
                raise RuntimeError("Expected one cached class: " + name)
            entries.remove(matching[0])
        cache.write_text("list=[" + ", ".join(entries) + "]\n", encoding="utf-8")
        (output / "omitted_cached_classes.json").write_text(json.dumps(args.omit_cached_class), encoding="utf-8")
    if imported["pass"] and args.omit_texture_import:
        omitted = []
        cache_dir = (project / ".godot" / "imported").resolve()
        for asset in args.omit_texture_import:
            if not re.fullmatch(r"assets/(?:[A-Za-z0-9_/-]+/)?[A-Za-z0-9_-]+\.(?:png|jpg|jpeg)", asset):
                parser.error("Expected a project PNG or JPEG asset path")
            sidecar = (project / (asset + ".import")).read_text(encoding="utf-8")
            match = re.search(r'^path="res://(\.godot/imported/[^"/\\]+\.ctex)"$', sidecar, re.M)
            if match is None:
                raise RuntimeError("Expected a single generated texture for " + asset)
            generated = (project / match.group(1)).resolve()
            if generated.parent != cache_dir:
                raise RuntimeError("Texture cache path escaped the disposable cache")
            generated.unlink()
            omitted.append(asset)
        (output / "omitted_texture_imports.json").write_text(json.dumps(omitted), encoding="utf-8")
    test_base = base if not args.visual else [str(args.godot), "--path", str(project),
        "--audio-driver", "Dummy", "--rendering-method", args.renderer, "--resolution", "1280x720"]
    if imported["pass"]:
        for name in args.tests:
            sub = project / "reports" / args.report_name / name
            sub.mkdir(parents=True)
            resource = "res://reports/" + args.report_name + "/" + name
            wrapper = f'''extends "res://tests/{name}.gd"
func _initialize() -> void:
\tvar actual := OS.get_user_data_dir().replace("\\\\", "/")
\tvar expected := OS.get_environment("APPDATA").replace("\\\\", "/").trim_suffix("/") + "/Grimstroke"
\tprint("ISOLATED_USER_DATA_DIR=", actual)
\tif actual.to_lower() != expected.to_lower():
\t\tpush_error("FAILED: unexpected user-data root")
\t\tquit(97)
\t\treturn
\tSaveSystem.save_path = "{resource}/adventure.json"
\tPracticeSaveSystem.save_path = "{resource}/practice.json"
\tPracticeSaveSystem.core_save_path = "{resource}/core.json"
\tSevenSlotSaveBoundary.legacy_path = "{resource}/legacy.json"
\tSevenSlotSaveBoundary.marker_path = "{resource}/epoch.json"
\tPhase7AdventureBoundary.old_adventure_path = "{resource}/old_adventure.json"
\tPhase7AdventureBoundary.legacy_path = "{resource}/legacy.json"
\tPhase7AdventureBoundary.marker_path = "{resource}/phase7_epoch.json"
\tsuper._initialize()
'''
            (sub / "isolated.gd").write_text(wrapper, encoding="utf-8")
            process_phases = {
                "p7_suspend_process_test": ["unsaved_close", "save_title_close", "consume_failure_close", "resume_close", "reopen_consumed", "failed_ending_close", "reopen_failed"],
                "p7_m6_t2_process_test": ["mountain_park", "mountain_consume_failure", "mountain_resume", "mountain_reopen"],
                "p7_m6_t3_process_test": ["lower_park", "lower_resume", "lower_exit"],
                "p7_m6_t4_process_test": ["upper_park", "upper_consume_failure", "upper_resume", "upper_exit"],
                "p7_m6_t5_process_test": ["finale_park", "finale_resume", "finale_finish"],
                "p7_m6_t6_process_test": ["effects_park", "effects_consume_failure", "effects_resume", "effects_cleanup"],
            }
            phases = process_phases.get(name, [None])
            for phase in phases:
                process_env = env.copy()
                if phase:
                    process_env["GRIMSTROKE_SUSPEND_PHASE"] = phase
                label = name + ("_" + phase if phase else "")
                row = run(test_base + ["--script", resource + "/isolated.gd"], process_env,
                          output / (label + ".log"), args.timeout)
                text = (output / (label + ".log")).read_text(encoding="utf-8", errors="replace")
                row["test"] = label
                row["pass"] = (row["exit_code"] == 0 and not ERRORS.search(text)
                               and "PASS" in text and "ISOLATED_USER_DATA_DIR=" in text)
                rows.append(row)
                print(("PASS " if row["pass"] else "FAIL ") + label, flush=True)
                if not row["pass"]:
                    break
        shutil.copytree(project / "reports", output / "artifacts", dirs_exist_ok=True)
    summary = {"initial_import": first_import, "import": imported, "tests": rows,
               "pass": bool(imported["pass"] and rows and all(r["pass"] for r in rows))}
    (output / "summary.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print("Report: " + str(output), flush=True)
    return 0 if summary["pass"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
