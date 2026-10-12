#!/usr/bin/env python3
"""Close unmatched bookmarks in a finalized docx.

reportifyr's table footnotes and pandoc's reference-list bookmarks can receive the
same w:id; stripping the footnote bookmarks in `--final` then deletes the end marker
of a reference bookmark and leaves a bookmarkStart without a bookmarkEnd, which Word
may refuse to open. This adds the missing end after the paragraph that follows the
start (where pandoc puts it) and removes any end without a start. Usage:
repair_docx_bookmarks.py file.docx
"""
import re
import shutil
import sys
import zipfile

path = sys.argv[1]
zin = zipfile.ZipFile(path)
doc = zin.read("word/document.xml").decode("utf-8")

sid = lambda t: re.search(r'w:id="(\d+)"', t).group(1)
starts = re.findall(r"<w:bookmarkStart [^>]*/>", doc)
ends = re.findall(r"<w:bookmarkEnd [^>]*/>", doc)
end_ids = [sid(e) for e in ends]
start_ids = [sid(s) for s in starts]

fixed = 0
for s in starts:
    if sid(s) not in end_ids:
        i = doc.index(s)
        j = doc.index("</w:p>", i) + len("</w:p>")
        doc = doc[:j] + f'<w:bookmarkEnd w:id="{sid(s)}"/>' + doc[j:]
        fixed += 1
for e in ends:
    if sid(e) not in start_ids:
        doc = doc.replace(e, "", 1)
        fixed += 1

if fixed:
    tmp = path + ".tmp"
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED) as zout:
        for item in zin.infolist():
            data = doc.encode("utf-8") if item.filename == "word/document.xml" else zin.read(item.filename)
            zout.writestr(item, data)
    zin.close()
    shutil.move(tmp, path)
print(f"repair_docx_bookmarks: {fixed} unmatched bookmark marker(s) fixed in {path}")
