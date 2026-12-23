#!/usr/bin/env python3
"""Self-check for the 终场铃 EN text table.

Run from the project root:  python tools/check_i18n.py
Checks that every Chinese literal in src/*.gd has an entry in src/i18n_en.gd,
that templates keep the same % placeholders in the same order, and that no
English value still contains Chinese.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CJK = re.compile(r"[\u4e00-\u9fff]")
TOKEN = re.compile(r"%(?:%|[-+0-9.]*[dsfxoc])")
# Labels that are meant to stay bilingual in the settings screen.
KEEP = {"中文", "中文 / English", "语言 / Language"}


def load_en():
    text = (ROOT / "src/i18n_en.gd").read_text(encoding="utf-8")
    pairs = re.findall(r'^\t("(?:[^"\\]|\\.)*"): ("(?:[^"\\]|\\.)*"),$', text, re.M)
    return {json.loads(k): json.loads(v) for k, v in pairs}


def tokens(s):
    return [t for t in TOKEN.findall(s) if t != "%%"]


def main():
    en = load_en()
    bad = []
    for k, v in en.items():
        if CJK.search(v):
            bad.append("Chinese left in value: %r -> %r" % (k, v))
        if tokens(k) != tokens(v):
            bad.append("placeholder mismatch: %r %s -> %s" % (k, tokens(k), tokens(v)))
    keys = set(en)
    for path in sorted((ROOT / "src").glob("*.gd")):
        if path.name.startswith("i18n"):
            continue
        for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', path.read_text(encoding="utf-8")):
            s = m.group(1)
            if CJK.search(s):
                s = s.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")
                if s not in keys and s not in KEEP:
                    bad.append("missing translation in %s: %r" % (path.name, s))
    for line in bad:
        print(line)
    print("%d entries, %d problems" % (len(en), len(bad)))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
