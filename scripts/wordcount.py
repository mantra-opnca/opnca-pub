"""Word counts of the manuscript body sections, excluding what journals usually
exclude: HTML comments, YAML, code chunks, shortcodes, inline and display math,
citations, and figure/table caption shortcodes (counted separately)."""
import re, sys

def clean(s, keep_captions=False):
    s = re.sub(r'<!--.*?-->', '', s, flags=re.S)
    s = re.sub(r'`r [^`]*`', ' 1 ', s)          # an inline value counts as one word
    s = re.sub(r'^---\n.*?\n---\n', '', s, flags=re.S)
    s = re.sub(r'```.*?```', '', s, flags=re.S)
    caps = re.findall(r'\{\{< (?:fig|tbl)_caption "[^"]*" "([^"]*)" >\}\}', s)
    s = re.sub(r'\{\{< (?:fig|tbl)_caption[^>]*>\}\}', '', s)
    s = re.sub(r'\{\{<[^>]*>\}\}', ' X ', s)   # cross-references count as one word
    s = re.sub(r'\{rpfy\}:\S+', '', s)
    s = re.sub(r'\$\$.*?\$\$', '', s, flags=re.S)
    s = re.sub(r'\$[^$\n]*\$', '', s)
    s = re.sub(r'\[@[^\]]*\]', '', s)
    s = re.sub(r'@[A-Za-z][\w:-]*', 'X', s)
    s = re.sub(r'\\gls\{([^}]*)\}', r'\1', s)
    s = re.sub(r'`([^`]*)`', r'\1', s)
    s = re.sub(r'^#+ .*$', lambda m: m.group(0).lstrip('# ').split('{')[0], s, flags=re.M)
    s = re.sub(r'\{#[^}]*\}', '', s)
    s = re.sub(r'[*_>#|-]{1,}', ' ', s)
    return s, caps

def wc(s):
    return len(re.findall(r"[A-Za-z0-9][A-Za-z0-9'’./%-]*", s))

def section(path, after=None, before=None):
    s = open(path).read()
    if after:
        i = s.index(after); s = s[i+len(after):]
    if before and before in s:
        s = s[:s.index(before)]
    t, caps = clean(s)
    return wc(t), sum(wc(c) for c in caps), t

if __name__ == '__main__':
    rows = [
     ('Introduction', 'sections/01_introduction.qmd', '# Text', None),
     ('Materials and Methods', 'sections/02_materials_and_methods.qmd', '# Text', '## AI Use'),
     ('AI use', 'sections/02_materials_and_methods.qmd', '## AI Use', None),
     ('Results', 'sections/03_results.qmd', None, None),
     ('Discussion', 'sections/04_discussion.qmd', None, None),
     ('Conclusion', 'sections/05_conclusion.qmd', None, None),
    ]
    tot = 0
    for name, p, a, b in rows:
        n, c, _ = section(p, a, b)
        print(f'{name:24s} {n:6d}  (captions {c})')
        if name in ('Introduction','Materials and Methods','Results'): tot += n
    print('Intro + M&M + Results', tot)
