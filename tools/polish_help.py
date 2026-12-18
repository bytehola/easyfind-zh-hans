#!/usr/bin/env python3
"""Normalize machine-assisted EasyFind help translations."""

from __future__ import annotations

import re
import sys
from pathlib import Path

from bs4 import BeautifulSoup, Doctype, NavigableString

SKIP_ANCESTORS = {"code", "pre", "script", "style", "kbd", "samp"}

EXACT_REPLACEMENTS = {
    "The.": "",
    "The": "",
    "exposes": "提供",
    "menu:": "菜单：",
    "Columns": "列",
    "Name": "名称",
    "flag": "标记",
    "or": "或",
    "Package Contents": "软件包内容",
    "for a": "作为",
    "search windows": "搜索窗口",
    "saved sets": "已存储搜索",
    "menu bar mode": "菜单栏模式",
    "search window": "搜索窗口",
    "search text": "搜索文本",
    "result count": "结果数量",
    "searching": "正在搜索",
    "results": "结果",
    "close": "关闭",
    "result": "结果",
    "open": "打开",
    "reveal": "在 Finder 中显示",
    "move to trash": "移到废纸篓",
    "rename": "重命名",
    "search": "搜索",
    "recall": "调用",
}

SUBSTRING_REPLACEMENTS = {
    "注重结果的工作方式": "处理搜索结果",
    "信息检查员": "信息检查器",
    "已保存和最近的搜索": "已存储与最近的搜索",
    "已保存的搜索": "已存储的搜索",
    "已保存的集": "已存储搜索",
    "热键": "快捷键",
    "搜索包裹内容物": "搜索软件包内容",
    "包裹内容物": "软件包内容",
    "查找器": "Finder",
    "操作人员": "运算符",
    "经过一番寻找": "搜索后",
    "集结返回": "返回",
    "籂選": "筛选",
    "飞艇信息": "信息",
    "物资专员": "内容匹配",
    "客服代表模式": "菜单栏模式",
    "蓝色 设置": "设置",
    "蓝色设置": "设置",
    "最近7天": "最近 7 天",
    "Mac电脑": "Mac",
    "评论": "注释",
}


def polish_text(text: str) -> str:
    replacement = EXACT_REPLACEMENTS.get(text)
    if replacement is not None:
        return replacement
    polished = text
    for source, target in SUBSTRING_REPLACEMENTS.items():
        polished = polished.replace(source, target)
    polished = re.sub(r"(?<=[\u4e00-\u9fff])([A-Za-z])", r" \1", polished)
    polished = re.sub(r"([A-Za-z])(?=[\u4e00-\u9fff])", r"\1 ", polished)
    polished = re.sub(r"\s+([，。；：！？])", r"\1", polished)
    return polished


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("Usage: polish_help.py /path/to/EasyFind.app")
    app_path = Path(sys.argv[1]).resolve()
    help_root = (
        app_path
        / "Contents"
        / "Resources"
        / "EasyFind.help"
        / "Contents"
        / "Resources"
        / "zh-Hans.lproj"
    )
    for page_path in sorted(help_root.rglob("*.html")):
        soup = BeautifulSoup(page_path.read_text(encoding="utf-8"), "html.parser")
        for child in list(soup.contents):
            if isinstance(child, NavigableString) and str(child).strip() == "html":
                child.replace_with(Doctype("html"))

        for node in list(soup.find_all(string=True)):
            if isinstance(node, Doctype):
                continue
            if any(parent.name in SKIP_ANCESTORS for parent in node.parents):
                continue
            original = str(node)
            leading_whitespace = original[: len(original) - len(original.lstrip())]
            trailing_whitespace = original[len(original.rstrip()) :]
            compact = " ".join(original.split())
            polished = polish_text(compact)
            node.replace_with(NavigableString(leading_whitespace + polished + trailing_whitespace))

        page_title = soup.title.get_text(strip=True) if soup.title else ""
        if page_title:
            for meta in soup.find_all("meta", attrs={"name": "AppleTitle"}):
                meta["content"] = page_title

        page_path.write_text(str(soup), encoding="utf-8")


if __name__ == "__main__":
    main()
