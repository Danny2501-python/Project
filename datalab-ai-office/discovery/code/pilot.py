"""Rebuild local pilot metadata from the requirement CSV without executing reporting SQL."""
import csv
import hashlib
import re
from pathlib import Path

out = Path(__file__).resolve().parents[1] / 'pilot'
out.mkdir(exist_ok=True)
source, = (Path.home() / 'Downloads').glob('*Risk360*.csv')
def write(name, header, rows):
    with (out / name).open('w', newline='', encoding='utf-8') as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)

items = {}
with source.open(encoding='latin1', newline='') as file:
    reader = csv.reader(file)
    next(reader)
    for row in reader:
        end = reader.line_num
        if len(row) < 18 or row[5].strip().casefold() != 'cho vay':
            continue
        key = row[3].strip()
        if not key or key in items:
            raise ValueError(f'Missing or duplicate ID at line {end}')
        items[key] = (end - sum(c.count('\n') for c in row), end, row)
pilot = [f'CV_{n:04}' for n in range(1, 7)]
write('inventory_backlog.csv', ['id','csv_start','csv_end','name_as_stored','legacy_method','mentions_lon_dtls_fact','coverage','next_dependency'],
      [(k,a,b,r[4],r[17],bool(re.search(r'\bLON_DTLS_FACT\b',r[17],re.I)), 'PARTIAL_MAPPING' if k in pilot else 'NOT_TESTED','report grain, cutoff and reconciliation evidence' if k in pilot else 'requirement review') for k,(a,b,r) in items.items()])
rows=[]
for key in pilot:
    a,b,r=items[key]
    match=re.fullmatch(r'sum\(case when edw_dtm\.LON_DTLS_FACT\.DATA_SRC_SR_KEY = ([123]) then edw_dtm\.LON_DTLS_FACT\.DLY_OSTD_BAL_AMT_IN_(LC|TC) else 0 end\)',r[17].strip(),re.I)
    if not match: raise ValueError(f'Review changed formula at {key}')
    cls,unit=match.groups()
    rows.append((key,a,b,r[17],cls,unit,'silver.temp.loan_account_balance','DS'+cls,'dly_ostd_bal_amt_in_'+unit.lower(),'PARTIAL_MAPPING','WAITING_USER','NOT_TESTED','NOT_TESTED','NOT_TESTED','PENDING'))
write('pilot_specs.csv',['id','csv_start','csv_end','legacy_formula','edw_source','currency_basis','candidate_table','owner_confirmed_ds','candidate_measure','coverage','sql_gate','dq','reconciliation_execution','benchmark','owner_approval'],rows)
(out/'requirement_source.txt').write_text(f'{source}\nSHA-256 {hashlib.sha256(source.read_bytes()).hexdigest()}\n')
print([(k,a,b) for k,(a,b,r) in items.items() if k in pilot])

write('../reports/INDICATOR_CODE_COVERAGE.csv', ['indicator','status','reason'], [
    (key,'PARTIAL_MAPPING' if key in pilot else 'NOT_TESTED',
     'Business mapping confirmed; report parity untested' if key in pilot else 'Requirement review pending')
    for key in items])
