"""Generates lib/features/help/legal_content.dart from the website's pages.

The app shows the SAME Privacy Policy, Terms of Service and buyer FAQ the
website does (Frontend/src/Pages/*.jsx), so the text is converted by this
script instead of being retyped. Run it from Mobile/ after the website text
changes:

    python tool/gen_legal_content.py

test/legal_content_test.dart fails when the app copy drifts from the website.
"""
import html
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent          # Mobile/
PAGES = ROOT.parent / 'Frontend' / 'src' / 'Pages'
OUT = ROOT / 'lib' / 'features' / 'help' / 'legal_content.dart'

def dart(s: str) -> str:
    s = s.replace('\\', '\\\\').replace("'", "\\'").replace('$', '\\$')
    return "'" + s + "'"


def clean_text(t: str) -> str:
    t = re.sub(r"\{\s*'\s*'\s*\}", ' ', t)          # {' '} is a space in JSX
    t = re.sub(r'\{[^{}]*\}', '', t)                 # any other expression
    t = html.unescape(t)
    return re.sub(r'\s+', ' ', t)


def parse_runs(tokens):
    """Inline tokens -> [(text, bold)], merged and trimmed."""
    runs, bold = [], False
    for tok in tokens:
        if tok[0] == 'tag':
            name, closing = tok[1], tok[2]
            if name == 'strong':
                bold = not closing
            elif name in ('Link', 'a', 'span', 'em', 'br'):
                pass
            else:
                raise SystemExit(f'unexpected inline tag <{name}>')
        else:
            runs.append((tok[1], bold))
    merged = []
    for text, b in runs:
        if merged and merged[-1][1] == b:
            merged[-1] = (merged[-1][0] + text, b)
        else:
            merged.append((text, b))
    # trim the outer edges and collapse double spaces
    if merged:
        merged[0] = (merged[0][0].lstrip(), merged[0][1])
        merged[-1] = (merged[-1][0].rstrip(), merged[-1][1])
    out = []
    for text, b in merged:
        text = re.sub(r' {2,}', ' ', text)
        if text:
            out.append((text, b))
    return out


TAG = re.compile(r'<(/?)([A-Za-z][A-Za-z0-9]*)\b([^>]*?)(/?)>|([^<]+)', re.S)


def tokenize(src):
    for m in TAG.finditer(src):
        if m.group(2):
            yield ('tag', m.group(2), bool(m.group(1)), bool(m.group(4)))
        else:
            text = clean_text(m.group(5))
            if text.strip() != '' or text == ' ':
                yield ('text', text)


def parse_section(body):
    """One <section> -> (title, blocks)."""
    toks = list(tokenize(body))
    title, blocks, i = '', [], 0
    while i < len(toks):
        t = toks[i]
        if t[0] != 'tag' or t[2]:
            i += 1
            continue
        name = t[1]
        if name in ('h2', 'h3', 'p'):
            j, inner = i + 1, []
            while not (toks[j][0] == 'tag' and toks[j][1] == name and toks[j][2]):
                inner.append(toks[j])
                j += 1
            runs = parse_runs(inner)
            if name == 'h2':
                title = ''.join(r[0] for r in runs)
            elif name == 'h3':
                blocks.append(('h3', ''.join(r[0] for r in runs)))
            else:
                blocks.append(('p', runs))
            i = j + 1
        elif name in ('ul', 'ol'):
            j, items, cur, depth = i + 1, [], None, 0
            while not (toks[j][0] == 'tag' and toks[j][1] == name and toks[j][2] and depth == 0):
                x = toks[j]
                if x[0] == 'tag' and x[1] == 'li':
                    if x[2]:
                        items.append(parse_runs(cur))
                        cur = None
                    else:
                        cur = []
                elif cur is not None:
                    cur.append(x)
                j += 1
            blocks.append(('ol' if name == 'ol' else 'ul', items))
            i = j + 1
        else:
            i += 1
    return title, blocks


def parse_policy(path):
    src = path.read_text(encoding='utf-8')
    src = re.sub(r'\{/\*.*?\*/\}', '', src, flags=re.S)
    updated = re.search(r'Last updated:\s*([^<"]+)', src).group(1).strip()
    sections = []
    for m in re.finditer(r'<section\b[^>]*>(.*?)</section>', src, re.S):
        title, blocks = parse_section(m.group(1))
        num = re.match(r'(\d+)\.\s*(.*)', title)
        sections.append((num.group(1) if num else '', num.group(2) if num else title, blocks))
    return updated, sections


def js_strings(region, key):
    lit = r"""(?:'((?:[^'\\]|\\.)*)'|"((?:[^"\\]|\\.)*)")"""
    out = []
    for m in re.finditer(key + r'\s*:\s*' + lit, region, re.S):
        s = m.group(1) if m.group(1) is not None else m.group(2)
        out.append(re.sub(r'\\(.)', r'\1', s))
    return out


# The website's FAQ lives on the home page (Frontend/src/Components/HomeFaq.jsx) as one
# object of tabs: { orders: [{ q, a }], payments: [...], pickup: [...], vendorsRiders: [...] }.
# The app shows the buyer tabs only, under its own tab names.
FAQ_FILE = ROOT.parent / 'Frontend' / 'src' / 'Components' / 'HomeFaq.jsx'
FAQ_TABS = {'orders': 'Ordering', 'payments': 'Payments', 'pickup': 'Pickup & Delivery'}


def parse_faqs(path=FAQ_FILE):
    src = path.read_text(encoding='utf-8')
    start = src.index('const faqs = {')
    end = src.index('\n};', start)
    region = src[start:end]
    out = []
    for m in re.finditer(r'\n  (\w+): \[(.*?)\n  \],', region, re.S):
        tab, block = m.group(1), m.group(2)
        if tab not in FAQ_TABS:
            continue
        qs, ans = js_strings(block, r'\bq'), js_strings(block, r'\ba')
        assert len(qs) == len(ans) and qs, f'could not read the FAQ tab {tab}'
        out += [(q, a, FAQ_TABS[tab]) for q, a in zip(qs, ans)]
    assert out, 'could not read the website FAQ'
    return out


def emit_runs(runs):
    return '[' + ', '.join(f"LegalRun({dart(t)}{', bold: true' if b else ''})" for t, b in runs) + ']'


def emit_doc(name, title, updated, sections):
    lines = [f'const {name} = LegalDoc(', f'  title: {dart(title)},', f'  updated: {dart(updated)},', '  sections: [']
    for num, stitle, blocks in sections:
        lines.append(f'    LegalSection(number: {dart(num)}, title: {dart(stitle)}, blocks: [')
        for kind, val in blocks:
            if kind == 'h3':
                lines.append(f'      LegalHeading({dart(val)}),')
            elif kind == 'p':
                lines.append(f'      LegalParagraph({emit_runs(val)}),')
            else:
                items = ', '.join(emit_runs(i) for i in val)
                lines.append(f"      LegalList([{items}]{', ordered: true' if kind == 'ol' else ''}),")
        lines.append('    ]),')
    lines += ['  ],', ');', '']
    return '\n'.join(lines)


def main():
    priv_updated, priv = parse_policy(PAGES / 'PrivacyPolicy.jsx')
    terms_updated, terms = parse_policy(PAGES / 'TermsOfService.jsx')
    faqs = parse_faqs()

    out = [
        '// GENERATED by tool/gen_legal_content.py from Frontend/src/Pages/*.jsx.',
        '// Do not edit by hand: change the website text, then run the script.',
        '// ignore_for_file: lines_longer_than_80_chars',
        '',
        'class LegalRun {',
        '  const LegalRun(this.text, {this.bold = false});',
        '  final String text;',
        '  final bool bold;',
        '}',
        '',
        'sealed class LegalBlock {',
        '  const LegalBlock();',
        '}',
        '',
        'class LegalHeading extends LegalBlock {',
        '  const LegalHeading(this.text);',
        '  final String text;',
        '}',
        '',
        'class LegalParagraph extends LegalBlock {',
        '  const LegalParagraph(this.runs);',
        '  final List<LegalRun> runs;',
        '}',
        '',
        'class LegalList extends LegalBlock {',
        '  const LegalList(this.items, {this.ordered = false});',
        '  final List<List<LegalRun>> items;',
        '  final bool ordered;',
        '}',
        '',
        'class LegalSection {',
        '  const LegalSection({required this.number, required this.title, required this.blocks});',
        '  final String number;',
        '  final String title;',
        '  final List<LegalBlock> blocks;',
        '}',
        '',
        'class LegalDoc {',
        '  const LegalDoc({required this.title, required this.updated, required this.sections});',
        '  final String title;',
        '  final String updated;',
        '  final List<LegalSection> sections;',
        '}',
        '',
        'class FaqItem {',
        '  const FaqItem(this.question, this.answer, this.category);',
        '  final String question;',
        '  final String answer;',
        '  final String category;',
        '}',
        '',
        emit_doc('privacyPolicy', 'Privacy Policy', priv_updated, priv),
        emit_doc('termsOfService', 'Terms of Service', terms_updated, terms),
        '/// The website\'s buyer FAQ (the home page, Frontend/src/Components/HomeFaq.jsx).',
        'const websiteFaqs = <FaqItem>[',
    ]
    for q, a, tab in faqs:
        out.append(f"  FaqItem({dart(q)}, {dart(a)}, {dart(tab)}),")
    out += ['];', '']
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text('\n'.join(out), encoding='utf-8', newline='\n')
    print(f'wrote {OUT.relative_to(ROOT)}: privacy {len(priv)} sections, '
          f'terms {len(terms)} sections, {len(faqs)} faqs')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main()
