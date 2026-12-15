#!/usr/bin/env python3
"""Sync Noctalia GUI overrides into the repo's plain config.toml."""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

CONFIG_PATH = Path(__file__).resolve().parent / "config.toml"

INCLUDE_HEADER = """# Noctalia config; generated theme/wallpaper/font fragment is included from colors.toml.
[include]
autoload = false
files = ["colors.toml"]
"""


def state_path() -> Path:
    if os.environ.get("NOCTALIA_STATE_HOME"):
        return Path(os.environ["NOCTALIA_STATE_HOME"]) / "noctalia" / "settings.toml"
    if os.environ.get("XDG_STATE_HOME"):
        return Path(os.environ["XDG_STATE_HOME"]) / "noctalia" / "settings.toml"
    return Path.home() / ".local/state/noctalia/settings.toml"


def is_bare_key(key: str) -> bool:
    return bool(key) and all(c.isalnum() or c in "_-" for c in key)


def toml_key(key: str) -> str:
    return key if is_bare_key(key) else json.dumps(key, ensure_ascii=False)


def inline_value(value) -> str:
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int):
        return str(value)
    if isinstance(value, float):
        return repr(value)
    if isinstance(value, str):
        return json.dumps(value, ensure_ascii=False)
    if isinstance(value, list):
        return "[" + ", ".join(inline_value(v) for v in value) + "]"
    if isinstance(value, dict):
        items = ", ".join(f"{toml_key(k)} = {inline_value(v)}" for k, v in value.items())
        return "{ " + items + " }"
    raise TypeError(f"unsupported TOML value type: {type(value).__name__}")


def prune_empty(value):
    if not isinstance(value, dict):
        return
    for key in list(value):
        child = value[key]
        prune_empty(child)
        if isinstance(child, dict) and not child:
            del value[key]


def filter_generated_owned(data: dict) -> dict:
    data.pop("config_version", None)
    data.pop("theme", None)
    data.pop("include", None)

    shell = data.get("shell")
    if isinstance(shell, dict):
        shell.pop("font_family", None)

    dock = data.get("dock")
    if isinstance(dock, dict):
        dock.pop("background_opacity", None)

    wallpaper = data.get("wallpaper")
    if isinstance(wallpaper, dict):
        for name in ("default", "last"):
            table = wallpaper.get(name)
            if isinstance(table, dict):
                table.pop("path", None)
        monitors = wallpaper.get("monitors")
        if isinstance(monitors, dict):
            for table in monitors.values():
                if isinstance(table, dict):
                    table.pop("path", None)

    prune_empty(data)
    return data


def dump_toml(table: dict) -> str:
    lines: list[str] = []

    def emit_object(obj: dict, path: list[str]) -> None:
        scalars = [(k, v) for k, v in obj.items() if not isinstance(v, dict)]
        tables = [(k, v) for k, v in obj.items() if isinstance(v, dict)]

        if path:
            lines.append("[" + ".".join(toml_key(p) for p in path) + "]")
        for key, value in scalars:
            lines.append(f"{toml_key(key)} = {inline_value(value)}")
        if scalars and tables:
            lines.append("")
        for key, child in tables:
            emit_object(child, path + [key])

    emit_object(table, [])
    return "\n".join(lines).rstrip() + "\n"


def main() -> int:
    src_state = state_path()
    if not src_state.is_file():
        print(f"No Noctalia state overrides at {src_state}; nothing to sync.")
        return 0

    try:
        with src_state.open("rb") as f:
            state = tomllib.load(f)
    except Exception as exc:
        print(f"error: cannot parse {src_state}: {exc}", file=sys.stderr)
        return 1

    filtered = filter_generated_owned(state)
    if not filtered:
        print(f"No syncable Noctalia overrides in {src_state} (only generated-owned keys).")
        return 0

    noctalia = shutil.which("noctalia")
    if noctalia is None:
        print("error: noctalia binary not found in PATH", file=sys.stderr)
        return 1

    with tempfile.TemporaryDirectory(prefix="noctalia-sync-") as tmp:
        tmp_path = Path(tmp)
        config_root = tmp_path / "config"
        state_root = tmp_path / "state"
        (config_root / "noctalia").mkdir(parents=True)
        (state_root / "noctalia").mkdir(parents=True)

        shutil.copyfile(CONFIG_PATH, config_root / "noctalia" / "config.toml")
        (config_root / "noctalia" / "colors.toml").write_text("# placeholder for sync\n")
        (state_root / "noctalia" / "settings.toml").write_text(dump_toml(filtered))

        env = os.environ.copy()
        env["NOCTALIA_CONFIG_HOME"] = str(config_root)
        env["NOCTALIA_STATE_HOME"] = str(state_root)
        proc = subprocess.run(
            [noctalia, "config", "export"],
            env=env,
            text=True,
            capture_output=True,
        )
        if proc.returncode != 0:
            print(f"error: noctalia config export failed: {proc.stderr.strip()}", file=sys.stderr)
            return proc.returncode

        exported = proc.stdout.strip()
        content = INCLUDE_HEADER + ("\n" + exported if exported else "") + "\n"
        try:
            tomllib.loads(content)
        except Exception as exc:
            print(f"error: generated config.toml is invalid TOML: {exc}", file=sys.stderr)
            return 1

        tmp_config = CONFIG_PATH.with_name(CONFIG_PATH.name + ".tmp")
        tmp_config.write_text(content)
        if CONFIG_PATH.exists():
            shutil.copymode(CONFIG_PATH, tmp_config)
        os.replace(tmp_config, CONFIG_PATH)

    print(f"Synced {src_state} -> {CONFIG_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
