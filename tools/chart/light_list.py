"""Read the Light List's weekly PDFs into rows. Used by make_buoys.py. Needs pdftotext (poppler).
SOURCE: navcen.uscg.gov/sites/default/files/pdf/lightLists/weeklyUpdates/v7d09WeeklyChanges.pdf (Great Lakes) and v2d05WeeklyChanges.pdf (Chesapeake Bay)."""
import html, re, subprocess
COLUMNS = ['number', 'name', 'position', 'shows', 'height', 'range', 'structure', 'remarks']
HEADS = ['LLNR', 'Name', 'Position', 'Characteristic', 'Height', 'Range', 'Structure', 'Remarks']
WORD = re.compile(r'<word xMin="([\d.]+)" yMin="([\d.]+)" xMax="([\d.]+)" yMax="([\d.]+)">(.*?)</word>')
def degrees(t):
    m = re.fullmatch(r'(\d+)-(\d+)-([\d.]+)([NSEW])', t); return (int(m[1]) + int(m[2]) / 60 + float(m[3]) / 3600) * (-1 if m[4] in 'SW' else 1)
def rows(pdf):
    """Every entry, with its columns as text, its place, and the date printed at the top of the list."""
    text = subprocess.run(['pdftotext', '-bbox', pdf, '-'], capture_output=True, text=True, check=True).stdout
    out, date, starts = [], None, None
    for page in text.split('<page ')[1:]:
        words = sorted((float(y), float(x), html.unescape(t)) for x, y, _, _, t in WORD.findall(page))
        date = date or next((t for _, _, t in words if re.fullmatch(r'\d+/\d+/\d{4}', t)), None)
        head = {t: (x, y) for y, x, t in reversed(words) if t in HEADS and y < 80}
        if all(h in head for h in HEADS[:5]):
            starts = [head[h][0] if h in head else None for h in HEADS]
        top = head['LLNR'][1] + 4 if 'LLNR' in head else 0
        lines = []
        for y, x, t in words:
            if y <= top: continue
            if not lines or y - lines[-1][0] > 2.5: lines.append((y, []))
            lines[-1][1].append((x, t))
        for y, ws in lines:
            cells = {}
            for x, t in sorted(ws):
                k = max(i for i, s in enumerate(starts) if s is not None and (x >= s - 2 or i == 0)); cells.setdefault(COLUMNS[k], []).append(t)
            cells = {k: ' '.join(v) for k, v in cells.items()}
            if re.fullmatch(r'\d+(\.\d+)?', cells.get('number', '')): out.append({k: [] for k in COLUMNS}); out[-1]['number'] = [cells.pop('number')]
            elif 'number' in cells: continue          # a heading
            if out:
                for k, v in cells.items(): out[-1][k].append(v)
    done = []
    for r in out:
        r = {k: re.sub(r'\s+', ' ', ' '.join(v)).strip() for k, v in r.items()}; p = re.findall(r'\d+-\d+-[\d.]+[NSEW]', r['position'])
        if len(p) >= 2: r['latitude'], r['longitude'] = degrees(p[0]), degrees(p[1])
        done.append(r)
    return done, date
