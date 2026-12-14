#!/usr/bin/env python3
"""Sumber versi tunggal: version.txt di akar proyek.

Perintah:
  check            pastikan project.godot, export_presets.cfg, dan
                   scripts/update_checker.gd sama dengan version.txt
  apply            tulis versi dari version.txt ke tiga file itu
  outputs          cetak version/version_code/tag/apk/notes (key=value)
                   untuk $GITHUB_OUTPUT
  manifest <url>   tulis update.json menunjuk ke URL APK rilis

Dipakai lokal saat menaikkan versi dan oleh .github/workflows/build.yml.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def read_version() -> dict:
    data = {}
    for line in (ROOT / "version.txt").read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        key, _, value = line.partition("=")
        data[key.strip()] = value.strip()
    version = data["version"]
    code = int(data["version_code"])
    if not re.fullmatch(r"\d+\.\d+(\.\d+)?", version):
        raise SystemExit(f"version tidak valid: {version!r}")
    if code < 1:
        raise SystemExit("version_code harus >= 1")
    return {"version": version, "version_code": code,
            "notes": data.get("notes", "")}


# (file, pola regex dengan satu grup nilai, template pengganti)
TARGETS = [
    ("project.godot",
     r'(config/version=")[^"]*(")',
     "version"),
    ("export_presets.cfg",
     r'(version/name=")[^"]*(")',
     "version"),
    ("export_presets.cfg",
     r"(version/code=)\d+",
     "version_code"),
    ("scripts/update_checker.gd",
     r'(const VERSION := ")[^"]*(")',
     "version"),
    ("scripts/update_checker.gd",
     r"(const VERSION_CODE := )\d+",
     "version_code"),
]


def current_values() -> list[tuple[str, str, str]]:
    """(file, kunci, nilai sekarang) untuk tiap target."""
    found = []
    for rel, pattern, key in TARGETS:
        text = (ROOT / rel).read_text(encoding="utf-8")
        m = re.search(pattern, text)
        if not m:
            raise SystemExit(f"pola versi tidak ketemu di {rel}: {pattern}")
        # nilai = teks yang diganti pola, di luar grup 1 (dan grup 2 bila ada)
        whole = m.group(0)
        value = whole[len(m.group(1)):]
        if m.lastindex and m.lastindex >= 2:
            value = value[: -len(m.group(2))]
        found.append((rel, key, value))
    return found


def cmd_check(v: dict) -> None:
    bad = []
    for rel, key, value in current_values():
        want = str(v[key])
        if value != want:
            bad.append(f"{rel}: {key}={value} (version.txt: {want})")
    if bad:
        print("Versi tidak sinkron, jalankan: "
              "python3 tools/release_version.py apply")
        for line in bad:
            print(" -", line)
        raise SystemExit(1)
    print(f"Versi sinkron: {v['version']} (code {v['version_code']})")


def cmd_apply(v: dict) -> None:
    for rel, pattern, key in TARGETS:
        path = ROOT / rel
        text = path.read_text(encoding="utf-8")

        def repl(m, key=key):
            tail = m.group(2) if m.lastindex and m.lastindex >= 2 else ""
            return f"{m.group(1)}{v[key]}{tail}"

        new, n = re.subn(pattern, repl, text, count=1)
        if n != 1:
            raise SystemExit(f"pola versi tidak ketemu di {rel}: {pattern}")
        if new != text:
            path.write_text(new, encoding="utf-8")
            print(f"{rel}: {key} -> {v[key]}")
    cmd_check(v)


def cmd_outputs(v: dict) -> None:
    print(f"version={v['version']}")
    print(f"version_code={v['version_code']}")
    print(f"tag=v{v['version']}")
    print(f"apk=stickman-duel-android-v{v['version']}.apk")
    print(f"notes={v['notes']}")


def cmd_manifest(v: dict, apk_url: str) -> None:
    manifest = {
        "version": v["version"],
        "version_code": v["version_code"],
        "apk_url": apk_url,
        "notes": v["notes"],
    }
    (ROOT / "update.json").write_text(
        json.dumps(manifest, ensure_ascii=False) + "\n", encoding="utf-8")
    print("update.json:", json.dumps(manifest, ensure_ascii=False))


def main(argv: list[str]) -> None:
    v = read_version()
    cmd = argv[1] if len(argv) > 1 else "check"
    if cmd == "check":
        cmd_check(v)
    elif cmd == "apply":
        cmd_apply(v)
    elif cmd == "outputs":
        cmd_outputs(v)
    elif cmd == "manifest":
        if len(argv) != 3:
            raise SystemExit("pakai: release_version.py manifest <apk_url>")
        cmd_manifest(v, argv[2])
    else:
        raise SystemExit(f"perintah tidak dikenal: {cmd}")


if __name__ == "__main__":
    main(sys.argv)
