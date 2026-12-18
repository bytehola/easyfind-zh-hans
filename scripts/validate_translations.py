#!/usr/bin/env python3
"""Validate EasyFind Chinese translation resources without a proprietary app."""

from __future__ import annotations

import json
import re
from pathlib import Path

PLACEHOLDER_PATTERN = re.compile(
    r"%0%|%(?:\d+\$)?[-+0-9.*]*[@dDfFsSuUxX]|\$\{[A-Za-z0-9_]+\}"
)

LINE_MAPPINGS = (
    "Localizable",
    "InfoPlist",
    "AppShortcuts",
    "DTHelpViewer",
    "DTWelcomeAssistant",
    "MoveApplication",
    "ShortcutRecorder",
    "SUAutomaticUpdateAlert",
    "SUUpdateAlert",
    "SUUpdatePermissionPrompt",
)


def validate_placeholders(name: str, key: str, value: str) -> None:
    key_placeholders = sorted(PLACEHOLDER_PATTERN.findall(key))
    value_placeholders = sorted(PLACEHOLDER_PATTERN.findall(value))
    if key_placeholders != value_placeholders:
        raise ValueError(
            f"{name}: placeholder mismatch for {key!r}: "
            f"{key_placeholders} != {value_placeholders}"
        )


def main() -> None:
    repo_root = Path(__file__).resolve().parent.parent
    keys_root = repo_root / "keys"
    translations_root = repo_root / "translations"
    total_entries = 0

    for name in LINE_MAPPINGS:
        keys = (keys_root / f"{name}.keys.txt").read_text(encoding="utf-8").splitlines()
        values = (
            translations_root / f"{name}.zh-Hans.values.txt"
        ).read_text(encoding="utf-8").splitlines()
        if len(keys) != len(values):
            raise ValueError(f"{name}: {len(keys)} keys != {len(values)} values")
        if len(set(keys)) != len(keys):
            raise ValueError(f"{name}: duplicate keys")
        for key, value in zip(keys, values):
            if not value.strip():
                raise ValueError(f"{name}: empty translation for {key!r}")
            validate_placeholders(name, key, value)
        total_entries += len(keys)

    base_sparkle = json.loads((keys_root / "Sparkle.Base.json").read_text(encoding="utf-8"))
    translated_sparkle = json.loads(
        (translations_root / "Sparkle.zh-Hans.json").read_text(encoding="utf-8")
    )
    if set(base_sparkle) != set(translated_sparkle):
        raise ValueError("Sparkle: translated key set does not match Base keys")
    for key, value in translated_sparkle.items():
        validate_placeholders("Sparkle", key, value)
    total_entries += len(translated_sparkle)

    help_root = repo_root / "resources" / "EasyFind.help.zh-Hans.lproj"
    help_pages = sorted(help_root.rglob("*.html"))
    if len(help_pages) != 18:
        raise ValueError(f"Expected 18 help pages, found {len(help_pages)}")
    for page_path in help_pages:
        if page_path.read_text(encoding="utf-8").splitlines()[0] != "<!DOCTYPE html>":
            raise ValueError(f"Invalid DOCTYPE: {page_path}")

    print(
        f"Validated {total_entries} translation entries and "
        f"{len(help_pages)} help pages"
    )


if __name__ == "__main__":
    main()
