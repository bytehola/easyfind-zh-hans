#!/usr/bin/env python3
"""Expand EasyFind's Content Match excerpt while preserving highlighting."""

from __future__ import annotations

import argparse
import os
import plistlib
import shutil
import stat
import subprocess
import tempfile
from pathlib import Path

ARCHITECTURE_PATCHES = {
    "x86_64": (
        (0x56831, b"\x48\x81\xf9\xa1\x00\x00\x00", b"\x48\x81\xf9\x81\x02\x00\x00"),
        (0x5683A, b"\x48\x83\xc3\xdc", b"\x48\x83\xc3\x80"),
        (0x56848, b"\xb8\xa0\x00\x00\x00", b"\xb8\x80\x02\x00\x00"),
    ),
    "arm64": (
        (0x41740, b"\x7f\x84\x02\xf1", b"\x7f\x04\x0a\xf1"),
        (0x41748, b"\xe9\x92\x00\xd1", b"\xe9\x02\x02\xd1"),
        (0x41758, b"\x09\x14\x80\x52", b"\x09\x50\x80\x52"),
        (0x4175C, b"\x1f\x81\x02\xf1", b"\x1f\x01\x0a\xf1"),
    ),
}


def patch_slice(binary: bytearray, architecture: str) -> None:
    for offset, expected, replacement in ARCHITECTURE_PATCHES[architecture]:
        actual = bytes(binary[offset : offset + len(expected)])
        if actual != expected:
            raise ValueError(
                f"{architecture} offset {offset:#x}: expected {expected.hex()}, "
                f"found {actual.hex()}"
            )
        binary[offset : offset + len(replacement)] = replacement


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("app", type=Path)
    parser.add_argument(
        "--profile",
        choices=("extended",),
        default="extended",
        help="extended: 640-character excerpt with 128 characters of leading context",
    )
    arguments = parser.parse_args()

    repo_root = Path(__file__).resolve().parent.parent
    app_path = arguments.app.resolve()
    info_plist_path = app_path / "Contents" / "Info.plist"
    with info_plist_path.open("rb") as info_plist_file:
        info = plistlib.load(info_plist_file)
    executable_path = app_path / "Contents" / "MacOS" / info["CFBundleExecutable"]
    original_mode = stat.S_IMODE(executable_path.stat().st_mode)

    with tempfile.TemporaryDirectory(prefix="easyfind-context-patch-") as temp_directory:
        temp_root = Path(temp_directory)
        thin_paths = []
        for architecture in ARCHITECTURE_PATCHES:
            thin_path = temp_root / f"EasyFind-{architecture}"
            subprocess.run(
                ["lipo", executable_path, "-thin", architecture, "-output", thin_path],
                check=True,
            )
            binary = bytearray(thin_path.read_bytes())
            patch_slice(binary, architecture)
            thin_path.write_bytes(binary)
            thin_paths.append(thin_path)

        subprocess.run(
            ["lipo", "-create", *thin_paths, "-output", executable_path],
            check=True,
        )

    os.chmod(executable_path, original_mode)
    subprocess.run(
        [
            "codesign",
            "--force",
            "--options",
            "runtime",
            "--entitlements",
            repo_root / "translations" / "EasyFind.entitlements.plist",
            "--sign",
            "-",
            app_path,
        ],
        check=True,
    )
    subprocess.run(["codesign", "-v", "--strict", "--deep", app_path], check=True)
    print(f"Patched Content Match excerpt in {app_path}")


if __name__ == "__main__":
    main()
