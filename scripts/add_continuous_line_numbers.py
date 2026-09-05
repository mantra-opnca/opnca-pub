#!/usr/bin/env python3
"""Add continuous Word line numbering to a docx's section properties.

AAPS Journal's Instructions for Authors mandate continuous line numbers in the
manuscript body file. Quarto/pandoc's docx writer has no metadata field for this
(confirmed: quartifyr's style.yaml schema has no line-numbering field either --
this is a Word section property, not something a Lua filter can inject after the
fact, since pandoc's own section-properties block is written from the
reference-doc's own sectPr, which filters never get to touch). So this is baked
directly into the reference docx via python-docx/lxml, once, rather than left as
a manual "open Word and click Layout > Line Numbers > Continuous" step.

Usage: .venv/bin/python3 scripts/add_continuous_line_numbers.py templates/aaps-reference.docx
"""
import sys

from docx import Document
from docx.oxml.ns import qn
from docx.oxml import OxmlElement


def add_continuous_line_numbers(path: str) -> None:
    document = Document(path)
    for section in document.sections:
        sectPr = section._sectPr
        # Remove any pre-existing lnNumType (idempotent re-run safety).
        for existing in sectPr.findall(qn("w:lnNumType")):
            sectPr.remove(existing)
        ln_num_type = OxmlElement("w:lnNumType")
        ln_num_type.set(qn("w:countBy"), "1")
        ln_num_type.set(qn("w:start"), "1")
        ln_num_type.set(qn("w:restart"), "continuous")
        sectPr.append(ln_num_type)
    document.save(path)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(f"usage: {sys.argv[0]} <path-to-docx>", file=sys.stderr)
        sys.exit(1)
    add_continuous_line_numbers(sys.argv[1])
    print(f"Added continuous line numbering to {sys.argv[1]}")
