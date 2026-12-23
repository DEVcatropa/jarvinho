"""Rebuilds assets/knowledge/security.json from already downloaded open sources.

Usage: python -I tool/build_knowledge.py SOURCES_DIR
SOURCES_DIR holds: CheatSheetSeries/, Top10/, wstg/ and api/ (API-Security) (OWASP git
checkouts), attack.json (enterprise-attack.json of mitre-attack/attack-stix-data), l.htm
(LGPD, planalto.gov.br L13709compilado.htm), csf.txt (pdftotext -enc UTF-8 -layout of
NIST.CSWP.29.pdf) and nist/800-*.txt (pdftotext -enc UTF-8 of each PDF in NIST_SP).
Standard library only. It never touches the network.
"""
import html, json, pathlib, re, sys
from collections import Counter

MAX = 1300  # characters per section, so three of them stay cheap for any AI

src = pathlib.Path(sys.argv[1])
root = pathlib.Path(__file__).resolve().parent.parent
sections = []
NIST_SP = {
    '800-12r1': 'Introduction to Information Security', '800-30r1': 'Guide for Conducting Risk Assessments',
    '800-34r1': 'Contingency Planning Guide', '800-39': 'Managing Information Security Risk',
    '800-41r1': 'Guidelines on Firewalls and Firewall Policy', '800-50': 'Security Awareness and Training Program',
    '800-46r2': 'Guide to Enterprise Telework, Remote Access and BYOD Security',
    '800-53r5': 'Security and Privacy Controls', '800-57pt1r5': 'Recommendation for Key Management',
    '800-61r3': 'Incident Response Recommendations', '800-63B-4': 'Digital Identity: Authentication',
    '800-83r1': 'Malware Incident Prevention and Handling', '800-86': 'Integrating Forensic Techniques into Incident Response',
    '800-88r2': 'Guidelines for Media Sanitization', '800-92': 'Guide to Computer Security Log Management',
    '800-94': 'Intrusion Detection and Prevention Systems', '800-115': 'Technical Guide to Security Testing (Penetration Testing)',
    '800-114r1': 'User Guide to Telework and Bring Your Own Device (BYOD) Security',
    '800-124r2': 'Security of Mobile Devices in the Enterprise', '800-150': 'Guide to Cyber Threat Information Sharing',
    '800-153': 'Securing Wireless Local Area Networks (WLANs)', '800-160v1r1': 'Engineering Trustworthy Secure Systems',
    '800-177r1': 'Trustworthy Email', '800-207': 'Zero Trust Architecture', '800-218': 'Secure Software Development Framework (SSDF)',
}


def add(source, title, heading, url, text):
    """Splits long text at paragraph ends."""
    part = ''
    for p in [p.strip() for p in text.split('\n') if p.strip()] + [None]:
        if part and (p is None or len(part) + len(p) > MAX):
            if len(part) >= 80:
                sections.append([source, title, heading, url, part[:MAX * 2]])
            part = ''
        if p:
            part += ('\n' if part else '') + p


def markdown(path, source, title, url):
    t = path.read_text('utf-8')
    t = re.sub(r'(?ms)^[ \t]*(```|~~~).*?^[ \t]*\1[ \t]*$', '', t)  # code is useless read aloud
    t = re.sub(r'(?s)<table.*?</table>|<!--.*?-->', '', t)
    t = re.sub(r'!\[[^\]]*\]\([^)]*\)(\{[^}]*\})?', '', t)
    t = re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', t)
    t = html.unescape(re.sub(r'</?[a-zA-Z][^>]*>', '', t)).replace('**', '').replace('`', '')
    heading = ''
    for chunk in re.split(r'(?m)^(?=#{1,4} )', t):
        m = re.match(r'#+ +(.*)\n?', chunk)
        if m:
            heading, chunk = m[1].strip(' .#'), chunk[m.end():]
        if not re.match(r'(?i)(references?|related articles|list of mapped|score table)', heading):
            add(source, title, '' if heading == title else heading, url, chunk)


for f in sorted((src / 'CheatSheetSeries/cheatsheets').glob('*.md')):
    name = f.stem.replace('_Cheat_Sheet', '')
    markdown(f, 0, name.replace('_', ' '), f'https://cheatsheetseries.owasp.org/cheatsheets/{f.stem}.html')
for f in sorted((src / 'Top10/2025/docs/en').glob('A*.md')):
    code, name = f.stem.split('_2025-')
    markdown(f, 1, f'{code}:2025 {name.replace("_", " ")}', f'https://owasp.org/Top10/2025/{f.stem}/')

law = (src / 'l.htm').read_bytes().decode('cp1252')
law = re.sub(r'(?is)<(strike|s|del|script|style)\b.*?</\1>', '', law)
law = re.sub(r'\s+', ' ', law)
law = re.sub(r'(?i)</?(p|br|div|tr|h\d)\b[^>]*>', '\n', law)
law = re.sub(r'[ \t\xa0]+', ' ', html.unescape(re.sub(r'<[^>]+>', '', law)))
law = law[:law.index('Este texto não substitui')]
for art in re.split(r'(?m)^ ?(?=Art\. ?\d)', law)[1:]:
    # A chapter title sitting after an article belongs to the next one.
    art = re.split(r'\n ?(?:CAPÍTULO|Seção) ', art)[0]
    number = re.match(r'Art\. ?(\d+(?:-[A-Z]+)?)', art)[1]
    add(2, 'LGPD, Lei 13.709/2018', f'Art. {number}',
        'https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/L13709compilado.htm', art)

csf = (src / 'csf.txt').read_text('utf-8')
csf = csf[csf.rindex('Appendix A. CSF Core'):csf.rindex('Appendix B.')]
csf = re.sub(r'(?m)^\s*(NIST CSWP 29.*|February 26, 2024.*|\d+)\s*$|\f', '', csf)
# "Asset Management (ID.AM): ..." followed by its "ID.AM-01: ..." outcomes.
for m in re.finditer(r'([A-Z][\w,\- ]+) \(([A-Z]{2}\.[A-Z]{2})\):(.*?)(?=[A-Z][\w,\- ]+ \([A-Z]{2}(?:\.[A-Z]{2})?\):|\Z)', csf, re.S):
    text = re.sub(r'\s+', ' ', m[3])
    text = re.sub(r' (?:o|•|·) (?=[A-Z]{2}\.[A-Z]{2}-\d)', '\n', text)
    add(3, 'NIST Cybersecurity Framework 2.0', f'{m[2]} {m[1].strip()}', 'https://doi.org/10.6028/NIST.CSWP.29', text)

for number, name in NIST_SP.items():
    kind = 'SpecialPublications/NIST.SP.'
    if number in ('800-30r1', '800-34r1', '800-39', '800-41r1', '800-50', '800-86', '800-92', '800-94', '800-115', '800-153'):
        kind = 'Legacy/SP/nistspecialpublication'
    pages = (src / f'nist/{number}.txt').read_text('utf-8').split('\f')
    # Lines on many pages are headers and footers.
    seen = Counter(line for p in pages for line in {l.strip() for l in p.split('\n')})
    for n, page in enumerate(pages, 1):
        if re.search(r'(?im)\.{6}|(\. ){6}|^(table of contents|(appendix .*)?references|(appendix .*)?acronyms.*|authority)$', page):
            continue
        lines = [l.strip() for l in page.split('\n')]
        text = '\n'.join(l for l in lines if seen[l] < max(4, len(pages) * .15) and not re.fullmatch(r'[\divxABCDEFGH.-]{1,6}', l))
        add(4, f'SP {number} {name}', f'PDF page {n}', f'https://nvlpubs.nist.gov/nistpubs/{kind}{number}.pdf#page={n}', text)

for f in sorted((src / 'wstg/document').rglob('*.md')):
    if f.name == 'README.md' or 'Appendix' in str(f):
        continue
    where = f.relative_to(src / 'wstg/document').with_suffix('').as_posix()
    markdown(f, 5, re.sub(r'^[\d.]+-', '', f.stem).replace('_', ' '),
             f'https://owasp.org/www-project-web-security-testing-guide/latest/{where}')

for f in sorted((src / 'api/editions/2023/en').glob('0xa*.md')):
    code, name = f.stem[2:].split('-', 1)
    markdown(f, 7, f'API{int(code[1:], 16)}:2023 {name.replace("-", " ")}', f'https://owasp.org/API-Security/editions/2023/en/{f.stem}/')

# Every attack technique with how to defend against it. The defense is never cut.
attack = {o['id']: o for o in json.loads((src / 'attack.json').read_text('utf-8'))['objects'] if not o.get('revoked') and not o.get('x_mitre_deprecated')}
plain = lambda s: re.sub(r'\s+', ' ', re.sub(r'\(Citation: [^)]*\)|</?code>', '', re.sub(r'\[([^\]]*)\]\([^)]*\)', r'\1', s))).strip()
defenses = {}
for o in attack.values():
    if o['type'] == 'relationship' and o['relationship_type'] == 'mitigates' and o['source_ref'] in attack:
        defenses.setdefault(o['target_ref'], []).append(f"{attack[o['source_ref']]['name']}: {plain(o.get('description', ''))}")
for o in attack.values():
    if o['type'] == 'attack-pattern':
        ref = o['external_references'][0]
        defense = '\n'.join(d if len(d) <= 350 else d[:350].rsplit(' ', 1)[0] + '...' for d in sorted(defenses.get(o['id'], []))[:6])
        what = plain(o['description'])
        what = what if len(what) <= 700 else what[:700].rsplit(' ', 1)[0] + '...'
        sections.append([6, f"{ref['external_id']} {o['name']}", ', '.join(k['phase_name'].replace('-', ' ') for k in o['kill_chain_phases']),
                         ref['url'], what + ('\nHow to defend:\n' + defense if defense else '')])

markdown(root / 'assets/knowledge/hacker_etico.md', 8, 'Hacker ético', 'https://github.com/DEVcatropa/jarvinho/blob/main/assets/knowledge/hacker_etico.md')

out = {
    'sources': [
        {'name': 'OWASP Cheat Sheet Series', 'license': 'CC BY-SA 4.0'},
        {'name': 'OWASP Top 10:2025', 'license': 'CC BY-SA 4.0'},
        {'name': 'LGPD', 'license': 'Brazilian law, no copyright (Lei 9.610/1998, art. 8, IV)'},
        {'name': 'NIST CSF 2.0', 'license': 'US government work, public domain'},
        {'name': 'NIST', 'license': 'US government work, not subject to copyright in the United States'},
        {'name': 'OWASP Web Security Testing Guide', 'license': 'CC BY-SA 4.0'},
        {'name': 'MITRE ATT&CK', 'license': '© 2026 The MITRE Corporation. This work is reproduced and distributed with the permission of The MITRE Corporation.'},
        {'name': 'OWASP API Security Top 10', 'license': 'CC BY-SA 4.0'},
        {'name': 'Guia do Jarvinho', 'license': 'CC BY-SA 4.0'},
    ],
    'sections': sections,
}
dest = root / 'assets/knowledge/security.json'
dest.write_text(json.dumps(out, ensure_ascii=False, separators=(',', ':')), 'utf-8', newline='\n')
print([sum(s[0] == i for s in sections) for i in range(9)], dest.stat().st_size)
