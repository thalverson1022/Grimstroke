"""Capture Git-visible working files without importing Godot or accessing profiles."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[2]
EXCLUDED = {".git", ".godot", "prototype_saves", "userdata", ".aws", ".codex"}


def git(*args):
    return subprocess.check_output(["git", "-C", str(ROOT), *args])


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def visible_files():
    names = git("ls-files", "-z", "--cached", "--others", "--exclude-standard")
    return sorted(set(name.decode("utf-8") for name in names.split(b"\0") if name))


def capture(output):
    output.mkdir(parents=True, exist_ok=False)
    snapshot = output / "snapshot"
    snapshot.mkdir()
    names = visible_files()
    status = git("status", "--porcelain=v1", "-z", "--untracked-files=all")
    manifest = {}
    absent = []
    for name in names:
        relative = Path(name)
        if relative.is_absolute() or ".." in relative.parts or EXCLUDED.intersection(relative.parts):
            raise RuntimeError("Unsafe baseline path: " + name)
        if "reports" in relative.parts and relative.name != ".gdignore":
            raise RuntimeError("Unexpected Git-visible report: " + name)
        source = ROOT / relative
        if not source.exists():
            absent.append(name)
            continue
        if source.is_symlink() or not source.is_file() or not source.resolve().is_relative_to(ROOT):
            raise RuntimeError("Not a regular contained file: " + name)
        target = snapshot / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        before = digest(source)
        shutil.copy2(source, target)
        if digest(target) != before or digest(source) != before:
            raise RuntimeError("File changed during capture: " + name)
        manifest[name] = {"sha256": before, "bytes": target.stat().st_size}
    if names != visible_files() or status != git("status", "--porcelain=v1", "-z", "--untracked-files=all"):
        raise RuntimeError("Git inventory changed during capture")
    changed = [name for name, row in manifest.items() if digest(ROOT / name) != row["sha256"]]
    if changed:
        raise RuntimeError("Content changed during capture: " + repr(changed))
    (output / "source_manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    (output / "git_status.z").write_bytes(status)
    (output / "git_status.txt").write_bytes(git("status", "--short", "--untracked-files=all"))
    (output / "git_index.z").write_bytes(git("ls-files", "--stage", "-z"))
    (output / "tracked_changes.patch").write_bytes(git("diff", "--binary", "HEAD", "--"))
    (output / "staged_changes.patch").write_bytes(git("diff", "--cached", "--binary", "--"))
    summary = {
        "captured_utc": datetime.now(timezone.utc).isoformat(),
        "root": str(ROOT), "snapshot": str(snapshot),
        "head": git("rev-parse", "HEAD").decode().strip(),
        "branch": git("branch", "--show-current").decode().strip(),
        "files": len(manifest), "bytes": sum(row["bytes"] for row in manifest.values()),
        "absent_tracked_paths": absent,
        "manifest_sha256": digest(output / "source_manifest.json"),
        "scope": "All existing Git-visible tracked and nonignored untracked files; working bytes, not HEAD bytes.",
        "exclusions": "Git metadata, ignored caches/reports/local profiles and ignored generated files. No player profiles read.",
        "capture_verified": True,
    }
    (output / "baseline.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(json.dumps(summary, indent=2))


def verify(output):
    manifest = json.loads((output / "source_manifest.json").read_text(encoding="utf-8"))
    result = {}
    for label, base in (("snapshot", output / "snapshot"), ("working_tree", ROOT)):
        missing, changed = [], []
        for name, row in manifest.items():
            path = base / name
            if not path.is_file():
                missing.append(name)
            elif digest(path) != row["sha256"]:
                changed.append(name)
        result[label] = {"missing": missing, "changed": changed}
    result["working_tree_added"] = sorted(set(visible_files()) - set(manifest))
    result["snapshot_matches"] = not any(result["snapshot"].values())
    result["gameplay_matches"] = not any(
        name.startswith("project/") for name in
        result["working_tree"]["missing"] + result["working_tree"]["changed"] + result["working_tree_added"])
    (output / "verification.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print(json.dumps(result, indent=2))
    return 0 if result["snapshot_matches"] and result["gameplay_matches"] else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report-name", required=True)
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args()
    if not re.fullmatch(r"[a-z0-9_]+", args.report_name):
        parser.error("Invalid report name")
    output = ROOT / "project/reports" / args.report_name
    if args.verify:
        return verify(output)
    capture(output)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
