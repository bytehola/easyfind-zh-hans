#!/usr/bin/env python3
"""Translate EasyFind help HTML while preserving markup and skipping code."""

from __future__ import annotations

import json
import re
import shutil
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

from bs4 import BeautifulSoup, NavigableString

API_URL = "https://api.mymemory.translated.net/get"
MAX_CHUNK_LENGTH = 450
SKIP_ANCESTORS = {"code", "pre", "script", "style", "kbd", "samp"}


def split_chunks(text: str) -> list[str]:
    chunks: list[str] = []
    remaining = text
    while len(remaining) > MAX_CHUNK_LENGTH:
        split_at = max(
            remaining.rfind(". ", 0, MAX_CHUNK_LENGTH),
            remaining.rfind("; ", 0, MAX_CHUNK_LENGTH),
            remaining.rfind(", ", 0, MAX_CHUNK_LENGTH),
            remaining.rfind(" ", 0, MAX_CHUNK_LENGTH),
        )
        if split_at < 100:
            split_at = MAX_CHUNK_LENGTH
        chunks.append(remaining[: split_at + 1].strip())
        remaining = remaining[split_at + 1 :].lstrip()
    if remaining:
        chunks.append(remaining)
    return chunks


def request_translation(text: str) -> str:
    query = urllib.parse.urlencode(
        {"q": text, "langpair": "en|zh-CN", "de": "codex@example.com"}
    )
    request = urllib.request.Request(
        f"{API_URL}?{query}", headers={"User-Agent": "EasyFind-Localizer/1.0"}
    )
    with urllib.request.urlopen(request, timeout=30) as response:
        payload = json.load(response)
    translated = payload.get("responseData", {}).get("translatedText", "")
    if not translated:
        raise RuntimeError(f"Empty translation for: {text[:80]!r}")
    return translated


def translate_text(text: str, cache: dict[str, str]) -> str:
    if text in cache:
        return cache[text]
    translated_chunks = []
    for chunk in split_chunks(text):
        translated_chunks.append(request_translation(chunk))
        time.sleep(0.25)
    translated = " ".join(translated_chunks)
    cache[text] = translated
    return translated


def should_translate(text: str, node: NavigableString) -> bool:
    stripped = text.strip()
    if len(stripped) < 2 or not re.search(r"[A-Za-z]", stripped):
        return False
    return not any(parent.name in SKIP_ANCESTORS for parent in node.parents)


def translate_html(source_path: Path, output_path: Path, cache: dict[str, str]) -> None:
    soup = BeautifulSoup(source_path.read_text(encoding="utf-8"), "html.parser")
    html_tag = soup.find("html")
    if html_tag:
        html_tag["lang"] = "zh-Hans"

    for node in list(soup.find_all(string=True)):
        if not should_translate(node, node):
            continue
        leading_whitespace = node[: len(node) - len(node.lstrip())]
        trailing_whitespace = node[len(node.rstrip()) :]
        compact_text = " ".join(node.split())
        translated = translate_text(compact_text, cache)
        node.replace_with(
            NavigableString(leading_whitespace + translated + trailing_whitespace)
        )

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(str(soup), encoding="utf-8")


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: translate_help.py /path/to/EasyFind.app")
    repo_root = Path(__file__).resolve().parent.parent
    app_path = Path(sys.argv[1]).resolve()
    source_root = (
        app_path
        / "Contents"
        / "Resources"
        / "EasyFind.help"
        / "Contents"
        / "Resources"
        / "en.lproj"
    )
    output_root = source_root.parent / "zh-Hans.lproj"
    cache_path = repo_root / "cache" / "help-translation-cache.json"
    cache_path.parent.mkdir(parents=True, exist_ok=True)
    cache = json.loads(cache_path.read_text(encoding="utf-8")) if cache_path.exists() else {}

    if output_root.exists():
        shutil.rmtree(output_root)
    shutil.copytree(source_root, output_root)

    for source_path in sorted(source_root.rglob("*.html")):
        relative_path = source_path.relative_to(source_root)
        translate_html(source_path, output_root / relative_path, cache)
        cache_path.write_text(
            json.dumps(cache, ensure_ascii=False, indent=2, sort_keys=True) + "\n",
            encoding="utf-8",
        )

    info_strings = output_root / "InfoPlist.strings"
    info_strings.write_text('"HPDBookTitle" = "EasyFind 帮助";\n', encoding="utf-8")
    print(f"Translated {len(list(source_root.rglob('*.html')))} help pages")


if __name__ == "__main__":
    main()
