#!/usr/bin/env python3
"""Write a submission copy of the final docx without reportifyr's working notes.

In every footnote paragraph that begins with "[Source:", remove the source line and its line
break, the "Notes: " label, and an empty abbreviation list ("Abbreviations: N/A") with the break
before it. A paragraph left without text is dropped. Everything else, including non-empty
abbreviation lists, is unchanged. The input keeps its provenance lines.

Usage (from publication/):  python3 scripts/clean_submission.py [input.docx [output.docx]]
Defaults: report/final/manuscript-final.docx -> report/final/manuscript-submission.docx
"""
import sys
import zipfile
from pathlib import Path
from xml.dom import minidom

ROOT = Path(__file__).resolve().parent.parent
SOURCE, NOTES, EMPTY = "[Source:", "Notes: ", "Abbreviations: N/A"


def text(node):
    return "".join(c.data for t in node.getElementsByTagName("w:t") for c in t.childNodes)


def is_break(run):
    return bool(run.getElementsByTagName("w:br")) and not text(run)


def remove(run):
    run.parentNode.removeChild(run)


def clean(doc):
    counts = {"footnotes": 0, "source lines": 0, "Notes labels": 0, "empty abbreviation lists": 0,
              "empty paragraphs": 0}
    for p in list(doc.getElementsByTagName("w:p")):
        if not text(p).startswith(SOURCE):
            continue
        counts["footnotes"] += 1
        runs = list(p.getElementsByTagName("w:r"))
        keep = []
        drop_break = False
        for run in runs:
            t = text(run).strip()
            if drop_break and is_break(run):
                remove(run)
                drop_break = False
                continue
            drop_break = False
            if t.startswith(SOURCE) and t.endswith("]"):
                remove(run)
                counts["source lines"] += 1
                drop_break = True
            elif t == EMPTY:
                if keep and is_break(keep[-1]):
                    remove(keep.pop())
                remove(run)
                counts["empty abbreviation lists"] += 1
                drop_break = not keep
            else:
                if t.startswith(NOTES.strip()):
                    node = run.getElementsByTagName("w:t")[0].firstChild
                    if node.data.startswith(NOTES):
                        node.data = node.data[len(NOTES):]
                        counts["Notes labels"] += 1
                keep.append(run)
        while keep and is_break(keep[-1]):
            remove(keep.pop())
        if not text(p).strip() and not p.getElementsByTagName("w:drawing"):
            p.parentNode.removeChild(p)
            counts["empty paragraphs"] += 1
    return counts


def leftovers(doc):
    bad = []
    for p in doc.getElementsByTagName("w:p"):
        t = text(p)
        if SOURCE in t or EMPTY in t or t.startswith(NOTES):
            bad.append(t[:100])
    return bad


def main(argv):
    src = Path(argv[0]) if argv else ROOT / "report" / "final" / "manuscript-final.docx"
    dst = Path(argv[1]) if len(argv) > 1 else src.with_name(src.stem.removesuffix("-final") + "-submission.docx")
    if src.resolve() == dst.resolve():
        sys.exit("clean_submission: input and output are the same file")
    dst.unlink(missing_ok=True)                  # never leave a stale copy behind a failure
    with zipfile.ZipFile(src) as zin:
        doc = minidom.parseString(zin.read("word/document.xml"))
        counts = clean(doc)
        if not counts["footnotes"]:
            sys.exit(f"clean_submission: no '{SOURCE}' footnote in {src}; has the reportifyr format changed?")
        bad = leftovers(doc)
        if bad:
            sys.exit("clean_submission: not removed:\n  " + "\n  ".join(bad))
        with zipfile.ZipFile(dst, "w", zipfile.ZIP_DEFLATED) as zout:
            for item in zin.infolist():
                data = doc.toxml(encoding="UTF-8") if item.filename == "word/document.xml" else zin.read(item.filename)
                zout.writestr(item, data)
    print("clean_submission: " + ", ".join(f"{v} {k}" for k, v in counts.items()) + f" -> {dst}")


if __name__ == "__main__":
    main(sys.argv[1:])
