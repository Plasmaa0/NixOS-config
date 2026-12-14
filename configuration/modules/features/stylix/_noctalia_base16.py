#!/usr/bin/env python3
"""Convert Noctalia theme token JSON into a base16 scheme JSON."""

import json
import sys


SEMANTIC = {
    "base00": "terminal_background",
    "base01": "surface_container_low",
    "base02": "surface_container_high",
    "base03": "outline_variant",
    "base04": "on_surface_variant",
    "base05": "terminal_foreground",
    "base06": "terminal_bright_white",
    "base07": "terminal_bright_white",
    "base08": "terminal_normal_red",
    "base09": "tertiary",
    "base0A": "terminal_normal_yellow",
    "base0B": "terminal_normal_green",
    "base0C": "terminal_normal_cyan",
    "base0D": "terminal_normal_blue",
    "base0E": "terminal_normal_magenta",
    "base0F": "outline",
}

M3 = {
    "base00": "surface",
    "base01": "surface_container_low",
    "base02": "surface_container_high",
    "base03": "outline_variant",
    "base04": "on_surface_variant",
    "base05": "on_surface",
    "base06": "on_surface",
    "base07": "on_surface",
    "base08": "error",
    "base09": "tertiary",
    "base0A": "primary_container",
    "base0B": "secondary_container",
    "base0C": "tertiary_container",
    "base0D": "primary",
    "base0E": "secondary",
    "base0F": "outline",
}


def main():
    if len(sys.argv) != 6:
        raise SystemExit(
            "usage: _noctalia_base16.py <tokens.json> <out.json> <semantic|m3> <scheme> <polarity>"
        )
    tokens_path, out_path, mapping_name, scheme, polarity = sys.argv[1:]
    try:
        mapping = {"semantic": SEMANTIC, "m3": M3}[mapping_name]
    except KeyError:
        raise SystemExit(f"unknown mapping: {mapping_name}")

    with open(tokens_path, encoding="utf-8") as f:
        tokens = json.load(f)

    result = {
        "scheme": f"Noctalia {scheme}",
        "author": "Noctalia",
        "slug": f"noctalia-{scheme}",
        "variant": polarity,
    }
    for base16, token in mapping.items():
        value = tokens[token]
        if not isinstance(value, str):
            raise SystemExit(f"token {token} is not a string: {value!r}")
        result[base16] = value.lstrip("#").lower()

    with open(out_path, "w", encoding="utf-8") as f:
        json.dump(result, f, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main()
