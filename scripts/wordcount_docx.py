"""Word count of the rendered draft by main section, as a journal would count it:
body paragraphs only (no equations, tables, captions, figure source lines,
footnotes, or headings of lower level than the section title)."""
import zipfile, re, sys
from xml.etree import ElementTree as ET
W='{http://schemas.openxmlformats.org/wordprocessingml/2006/main}'
M='{http://schemas.openxmlformats.org/officeDocument/2006/math}'
f = sys.argv[1] if len(sys.argv) > 1 else 'report/draft/manuscript-draft.docx'
root = ET.fromstring(zipfile.ZipFile(f).read('word/document.xml'))
body = root.find(W+'body')

def ptext(p):
    out=[]
    def walk(e):
        for c in e:
            if c.tag == M+'oMath' or c.tag == M+'oMathPara':
                continue
            if c.tag == W+'t': out.append(c.text or '')
            elif c.tag == W+'instrText': pass
            else: walk(c)
    walk(p)
    return ''.join(out)

def style(p):
    s = p.find(W+'pPr/'+W+'pStyle')
    return s.get(W+'val') if s is not None else ''

sections = {}
cur = None
for el in body:
    if el.tag == W+'tbl': continue
    if el.tag != W+'p': continue
    st = style(el); t = ptext(el).strip()
    if st.startswith('Heading1') or st == 'Heading1' or (st.startswith('Heading') and st[-1] == '1'):
        cur = t; sections.setdefault(cur, 0); continue
    if cur is None or not t: continue
    if st in ('ImageCaption', 'TableCaption', 'Caption', 'Figure', 'CaptionedFigure') or t.startswith(('Figure ', 'Table ')) and len(t) < 400 and ('Source:' in t or re.match(r'^(Figure|Table) \d+', t)):
        continue
    if t.startswith('[Source') or t.startswith('Source:'): continue
    sections[cur] += len(re.findall(r"[A-Za-z0-9][A-Za-z0-9'’./%+-]*", t))
for k, v in sections.items(): print(f'{v:6d}  {k}')
