#!/usr/bin/env python3
"""Build validated Chinese localization files for EasyFind."""

from __future__ import annotations

import json
import plistlib
import re
import shutil
import sys
from pathlib import Path

PLACEHOLDER_PATTERN = re.compile(
    r"%0%|%(?:\d+\$)?[-+0-9.*]*[@dDfFsSuUxX]|\$\{[A-Za-z0-9_]+\}"
)

STRINGS_FILES = (
    "Localizable",
    "InfoPlist",
    "AppShortcuts",
    "DTHelpViewer",
    "DTWelcomeAssistant",
    "MoveApplication",
)

FRAMEWORK_STRINGS_FILES = (
    "ShortcutRecorder",
    "SUAutomaticUpdateAlert",
    "SUUpdateAlert",
    "SUUpdatePermissionPrompt",
)


def read_lines(path: Path) -> list[str]:
    return path.read_text(encoding="utf-8").splitlines()


def validate_mapping(name: str, keys: list[str], values: list[str]) -> None:
    if len(keys) != len(values):
        raise ValueError(
            f"{name}: key count {len(keys)} does not match value count {len(values)}"
        )
    if len(set(keys)) != len(keys):
        raise ValueError(f"{name}: duplicate localization keys")

    mismatches: list[str] = []
    for key, value in zip(keys, values):
        if not value.strip():
            raise ValueError(f"{name}: empty translation for {key!r}")
        key_placeholders = sorted(PLACEHOLDER_PATTERN.findall(key))
        value_placeholders = sorted(PLACEHOLDER_PATTERN.findall(value))
        if key_placeholders != value_placeholders:
            mismatches.append(
                f"{key!r}: expected {key_placeholders}, got {value_placeholders}"
            )

    if mismatches:
        raise ValueError(f"{name}: placeholder mismatches\n" + "\n".join(mismatches))


def build_strings_file(name: str, keys_root: Path, translation_root: Path, output_directory: Path) -> None:
    keys = read_lines(keys_root / f"{name}.keys.txt")
    values = read_lines(
        translation_root / f"{name}.zh-Hans.values.txt"
    )
    validate_mapping(name, keys, values)

    output_directory.mkdir(parents=True, exist_ok=True)
    output_path = output_directory / f"{name}.strings"
    with output_path.open("wb") as output_file:
        plistlib.dump(dict(zip(keys, values)), output_file, fmt=plistlib.FMT_XML)


def write_mapping(output_path: Path, mapping: dict[str, str]) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    with output_path.open("wb") as output_file:
        plistlib.dump(mapping, output_file, fmt=plistlib.FMT_XML)


def validate_mapping_object(name: str, mapping: dict[str, str]) -> None:
    mismatches: list[str] = []
    for key, value in mapping.items():
        key_placeholders = sorted(PLACEHOLDER_PATTERN.findall(key))
        value_placeholders = sorted(PLACEHOLDER_PATTERN.findall(value))
        if key_placeholders != value_placeholders:
            mismatches.append(
                f"{key!r}: expected {key_placeholders}, got {value_placeholders}"
            )
    if mismatches:
        raise ValueError(f"{name}: placeholder mismatches\n" + "\n".join(mismatches))


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: build_localization.py /path/to/EasyFind.app")

    repo_root = Path(__file__).resolve().parent.parent
    keys_root = repo_root / "keys"
    translation_root = repo_root / "translations"
    output_app = Path(sys.argv[1]).resolve()
    output_directory = output_app / "Contents" / "Resources" / "zh-Hans.lproj"
    output_directory.mkdir(parents=True, exist_ok=True)

    for name in STRINGS_FILES:
        build_strings_file(name, keys_root, translation_root, output_directory)

    shutil.copy2(
        translation_root / "Welcome.zh-Hans.json", output_directory / "Welcome.json"
    )
    shutil.copy2(
        translation_root / "WhatsNew.zh-Hans.json", output_directory / "WhatsNew.json"
    )

    shortcut_resources = (
        output_app
        / "Contents"
        / "Frameworks"
        / "ShortcutRecorder.framework"
        / "Versions"
        / "A"
        / "Resources"
        / "zh-Hans.lproj"
    )
    build_strings_file("ShortcutRecorder", keys_root, translation_root, shortcut_resources)

    sparkle_resources = (
        output_app
        / "Contents"
        / "Frameworks"
        / "Sparkle.framework"
        / "Versions"
        / "A"
        / "Resources"
        / "zh-Hans.lproj"
    )
    for name in ("SUAutomaticUpdateAlert", "SUUpdateAlert", "SUUpdatePermissionPrompt"):
        build_strings_file(name, keys_root, translation_root, sparkle_resources)

    base_sparkle_mapping = json.loads(
        (keys_root / "Sparkle.Base.json").read_text(encoding="utf-8")
    )
    chinese_sparkle_mapping = json.loads(
        (translation_root / "Sparkle.zh-Hans.json").read_text(encoding="utf-8")
    )
    if set(base_sparkle_mapping) != set(chinese_sparkle_mapping):
        raise ValueError("Sparkle: translated key set does not match Base.lproj")
    validate_mapping_object("Sparkle", chinese_sparkle_mapping)

    sparkle_strings_path = sparkle_resources / "Sparkle.strings"
    write_mapping(sparkle_strings_path, chinese_sparkle_mapping)

    autoupdate_resources = (
        sparkle_resources.parent
        / "Autoupdate.app"
        / "Contents"
        / "Resources"
        / "zh-Hans.lproj"
    )
    autoupdate_resources.mkdir(parents=True, exist_ok=True)
    shutil.copy2(sparkle_strings_path, autoupdate_resources / "Sparkle.strings")

    help_resources = (
        output_app
        / "Contents"
        / "Resources"
        / "EasyFind.help"
        / "Contents"
        / "Resources"
    )
    help_resources.mkdir(parents=True, exist_ok=True)
    shutil.copytree(
        repo_root / "resources" / "EasyFind.help.zh-Hans.lproj",
        help_resources / "zh-Hans.lproj",
        dirs_exist_ok=True,
    )

    print(
        f"Built {len(STRINGS_FILES) + len(FRAMEWORK_STRINGS_FILES) + 1} strings files "
        "and 2 JSON files"
    )


if __name__ == "__main__":
    main()
