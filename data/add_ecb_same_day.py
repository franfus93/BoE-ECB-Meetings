"""Add the column ECB_same_day to the 'surprises' and 'factors' sheets of UK-MPD.xlsx.

    python add_ecb_same_day.py UK-MPD.xlsx raw/dl_ea/EA-MPD.xlsx

ECB_same_day is 1 when the event falls on the day of an ECB monetary policy
decision (a date of the 'Monetary Event Window' sheet of the EA-MPD of Altavilla
et al. 2019), 0 when it does not, and empty for events after the last date of
the EA-MPD, where it cannot be determined. The column is not part of the
database of Braun, Miranda-Agrippino and Saha (2025); it is appended as the last
column and nothing else in the workbook is changed (the sheet XML is edited in
place, so the cover image and the formats are kept). Needs openpyxl to read the
dates. Running it again on a workbook that already has the column is refused.
"""
import datetime, os, re, shutil, sys, tempfile, zipfile
import openpyxl

NAME = 'ECB_same_day'


def col_letter(n):
    s = ''
    while n:
        n, r = divmod(n - 1, 26)
        s = chr(65 + r) + s
    return s


def to_date(v):
    if isinstance(v, datetime.datetime):
        return v.date()
    if isinstance(v, datetime.date):
        return v
    if isinstance(v, str):
        for fmt in ('%d/%m/%Y', '%Y-%m-%d %H:%M:%S', '%Y-%m-%d'):
            try:
                return datetime.datetime.strptime(v.strip(), fmt).date()
            except ValueError:
                pass
    return None


def main(uk_path, ea_path):
    ea = openpyxl.load_workbook(ea_path, read_only=True)['Monetary Event Window']
    ecb = {to_date(r[0]) for r in ea.iter_rows(min_row=2, values_only=True)} - {None}
    last = max(ecb)
    wb = openpyxl.load_workbook(uk_path, read_only=True)
    sheets = {}
    for title in ('surprises', 'factors'):
        ws = wb[title]
        if NAME in [c for c in next(ws.iter_rows(min_row=1, max_row=1, values_only=True))]:
            sys.exit('%s already has the column %s' % (title, NAME))
        vals = {}
        for i, r in enumerate(ws.iter_rows(min_row=2, values_only=True), start=2):
            d = to_date(r[0])
            vals[i] = None if d is None or d > last else int(d in ecb)
        sheets[title] = (ws.max_column + 1, vals)
    order = wb.sheetnames
    wb.close()

    tmp = tempfile.mkdtemp()
    with zipfile.ZipFile(uk_path) as z:
        names = z.namelist()
        data = {n: z.read(n) for n in names}
    # the sheet files, by the order of the sheets in the workbook
    rels = dict(re.findall(r'<Relationship Id="([^"]+)"[^>]*Target="([^"]+)"', data['xl/_rels/workbook.xml.rels'].decode()))
    rels.update({k: v for v, k in re.findall(r'<Relationship [^>]*Target="([^"]+)"[^>]*Id="([^"]+)"', data['xl/_rels/workbook.xml.rels'].decode())})
    sheet_file = {}
    for name, rid in re.findall(r'<sheet name="([^"]+)"[^>]*r:id="([^"]+)"', data['xl/workbook.xml'].decode()):
        sheet_file[name] = 'xl/' + rels[rid].lstrip('/').replace('xl/', '')
    sst = data['xl/sharedStrings.xml'].decode()
    m = re.search(r'count="(\d+)" uniqueCount="(\d+)"', sst)
    idx = int(m.group(2))
    sst = sst.replace(m.group(0), 'count="%d" uniqueCount="%d"' % (int(m.group(1)) + 2, idx + 1), 1)
    sst = sst.replace('</sst>', '<si><t>%s</t></si></sst>' % NAME)
    data['xl/sharedStrings.xml'] = sst.encode()
    for title, (ncol, vals) in sheets.items():
        xml = data[sheet_file[title]].decode()
        L = col_letter(ncol)

        def add(mm):
            r = int(mm.group(1)); attrs = re.sub(r'spans="1:\d+"', 'spans="1:%d"' % ncol, mm.group(2)); body = mm.group(3)
            if r == 1:
                st = re.findall(r'<c r="[A-Z]+1"( s="\d+")?', body)[-1]
                cell = '<c r="%s1"%s t="s"><v>%d</v></c>' % (L, st, idx)
            elif vals.get(r) is None:
                cell = ''
            else:
                cell = '<c r="%s%d"><v>%d</v></c>' % (L, r, vals[r])
            return '<row r="%d"%s>%s%s</row>' % (r, attrs, body, cell)

        xml, n = re.subn(r'<row r="(\d+)"([^>]*)>(.*?)</row>', add, xml, flags=re.S)
        xml = re.sub(r'<dimension ref="A1:[A-Z]+(\d+)"/>', lambda q: '<dimension ref="A1:%s%s"/>' % (L, q.group(1)), xml, count=1)
        data[sheet_file[title]] = xml.encode()
        ones = sum(1 for v in vals.values() if v == 1); empty = sum(1 for v in vals.values() if v is None)
        print('%s: column %s, %d rows, %d on an ECB day, %d left empty (after %s)' % (title, L, n - 1, ones, empty, last))
    out = os.path.join(tmp, 'out.xlsx')
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED) as z:
        for n in names:
            z.writestr(n, data[n])
    shutil.move(out, uk_path)
    shutil.rmtree(tmp, ignore_errors=True)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
