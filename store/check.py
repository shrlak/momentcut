#!/usr/bin/env python3
"""Counts the texts in app-store.md and review-notes.md against the limits written in their headings, such as (≤30) or (≤100 bytes)."""
import pathlib
import re
import sys

here = pathlib.Path(__file__).parent
bad = 0


def check(name, text, limit, is_bytes):
    global bad
    size = len(text.encode()) if is_bytes else len(text)
    bad += size > limit
    print(f"{'ok ' if size <= limit else 'TOO LONG'} {size:5} / {limit:<5} {name}")


text = (here / "app-store.md").read_text()
for heading in re.finditer(r"^### (.+?) \(≤([\d,]+)( bytes)?\)[^\n]*\n((?:(?!^#).*\n)*)", text, re.M):
    name, limit, is_bytes, body = heading.groups()
    for block in re.findall(r"^```\n(.*?)\n```", body, re.M | re.S):
        check(name, block, int(limit.replace(",", "")), bool(is_bytes))
for caption in re.findall(r"^   ```\n   (.*?)\n   ```", text, re.M):
    check("캡션 " + caption, caption, 20, False)
notes = re.search(r"^```\n(.*?)\n```", (here / "review-notes.md").read_text(), re.M | re.S).group(1)
check("review-notes.md", notes, 4000, False)
sys.exit(1 if bad else 0)
