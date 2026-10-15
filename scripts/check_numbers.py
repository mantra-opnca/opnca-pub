#!/usr/bin/env python3
"""Fail if a number is typed into the prose instead of being pulled from the data.

Run from publication/:  python3 scripts/check_numbers.py [--docx report/final/manuscript-final.docx ...]

Source check: every numeral in the prose of manuscript.qmd, sections/*.qmd and supplement/*.qmd
(outside comments, code chunks, display math, shortcodes, citations and inline R) must be covered
by an entry of scripts/number_allowlist.csv (file glob, regular expression, reason). The allowlist is
for labels (Participant 3, Table S3.4, Supplemental 2) and for fixed design choices (tolerances, number
of random cases, a generator's parameters). A measurement belongs in scripts/facts.R and is quoted
with an inline `r fct$name`.

Docx check (optional): the rendered text must have no unresolved inline code, NA, NaN, Inf, or NULL.
"""
import csv
import fnmatch
import glob
import re
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FILES = ["manuscript.qmd"] + sorted(glob.glob("sections/*.qmd")) + sorted(glob.glob("supplement/*.qmd"))
NUM = re.compile(r"(?<![\w.@])(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?(?:\s*\\times\s*10\^\{-?\d+\})?%?")
MATH_NUM = re.compile(r"\d+\.\d+|\d{2,}|\\times\s*10|10\^")     # in inline math: decimals, 2+ digits, exponents


def prose(text):
    """Blank out everything that is not prose, keeping offsets so matches can be reported."""
    def blank(m):
        return re.sub(r"[^\n]", " ", m.group(0))
    text = re.sub(r"<!--.*?-->", blank, text, flags=re.S)
    text = re.sub(r"```\{.*?```", blank, text, flags=re.S)
    text = re.sub(r"^---.*?^---", blank, text, count=1, flags=re.S | re.M)
    text = re.sub(r"\$\$.*?\$\$", blank, text, flags=re.S)
    text = re.sub(r"\{\{<(?!\s*(?:fig|tbl)_caption).*?>\}\}", blank, text)   # captions are prose
    text = re.sub(r"\{\{<\s*((?:fig|tbl)_caption)\s+\"[^\"]*\"\s+", lambda m: " " * len(m.group(0)), text)
    text = re.sub(r">\}\}", "   ", text)
    text = re.sub(r"\[@[^\]]*\]", blank, text)
    text = re.sub(r"`r [^`]*`", blank, text)
    text = re.sub(r"https?://\S+", blank, text)
    text = re.sub(r"`[^`\n]*`", blank, text)            # inline code (commands, names, versions of tools)
    return text


def tokens(text):
    """Numerals in prose: (start, end, kind); in inline math only decimals, 2+ digits and exponents."""
    out = []
    math_spans = [(m.start(), m.end()) for m in re.finditer(r"\$[^$\n]+\$", text)]
    def in_math(i):
        return next(((a, b) for a, b in math_spans if a <= i < b), None)
    for m in NUM.finditer(text):
        sp = in_math(m.start())
        if sp is None:
            out.append((m.start(), m.end()))
        elif MATH_NUM.search(m.group(0)):
            out.append((m.start(), m.end()))
    for a, b in math_spans:                               # exponents of ten written without a leading digit run
        for m in re.finditer(r"10\^\{?-?\d+\}?", text[a:b]):
            out.append((a + m.start(), a + m.end()))
    out = sorted(set(out))
    return [t for t in out if not any(o != t and o[0] <= t[0] and t[1] <= o[1] for o in out)]


def load_allow():
    rows = list(csv.DictReader(open(ROOT / "scripts" / "number_allowlist.csv")))
    return [(r["file"], re.compile(r["regex"], re.S), r["reason"]) for r in rows]


def check_sources():
    allow = load_allow()
    bad = []
    used = set()
    for f in FILES:
        raw = (ROOT / f).read_text(encoding="utf-8")
        text = prose(raw)
        # captions written in R code (tab_title) are prose too
        text += "\n" + "\n".join(re.findall(r'tab_title\(\d+,\s*(?:sprintf\(\s*)?"((?:[^"\\]|\\.)*)"', raw))
        spans = []
        for fg, rx, why in allow:
            if fnmatch.fnmatch(f, fg):
                for m in rx.finditer(text):
                    spans.append((m.start(), m.end(), rx.pattern))
        for a, b in tokens(text):
            cover = [p for s, e, p in spans if s <= a and b <= e]
            if cover:
                used.update(cover)
            else:
                line = text.count("\n", 0, a) + 1
                ctx = text[max(0, a - 50): b + 40].replace("\n", " ")
                bad.append((f, line, text[a:b], ctx))
    return bad, used, allow


def check_docx(path):
    x = zipfile.ZipFile(path).read("word/document.xml").decode("utf-8")
    t = re.sub(r"<[^>]+>", "", re.sub(r"</w:p>", "\n", x))
    problems = []
    for pat, what in ((r"`r |fct\$", "unresolved inline code"), (r"\bNaN\b|\bInf\b|\bNULL\b", "NaN, Inf, or NULL"),
                      (r"(?<![\w/])NA(?![\w/])", "NA"), (r"\{rpfy\}", "magic string")):
        for m in re.finditer(pat, t):
            problems.append((what, t[max(0, m.start() - 40): m.end() + 40].replace("\n", " ")))
    return problems


if __name__ == "__main__":
    bad, used, allow = check_sources()
    status = 0
    if bad:
        status = 1
        print(f"{len(bad)} number(s) typed into the prose and not in scripts/number_allowlist.csv:")
        for f, line, tok, ctx in bad:
            print(f"  {f}:{line}  {tok!r}  ...{ctx}...")
        print("Measurements belong in scripts/facts.R (inline `r fct$name`); labels and design values go in the allowlist.")
    unused = [(fg, rx.pattern) for fg, rx, _ in allow if rx.pattern not in used]
    if unused and "--strict" in sys.argv:
        status = 1
        print("Allowlist entries that cover nothing (remove them):")
        for fg, p in unused:
            print("  ", fg, p)
    for a in sys.argv[1:]:
        if a.endswith(".docx"):
            probs = check_docx(a)
            for what, ctx in probs:
                status = 1
                print(f"{a}: {what}: ...{ctx}...")
    if status == 0:
        print("check_numbers: ok")
    sys.exit(status)
