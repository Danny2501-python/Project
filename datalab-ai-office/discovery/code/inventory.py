"""Static first pass. Only allowlisted DDL and job text is opened."""
import csv
import hashlib
import os
import re
from pathlib import Path

base = Path.home() / 'Downloads'
root = base / 'src_20261130/spark-001-project-sync-vtb-prod'
out = Path(__file__).resolve().parents[1]
inventory, tables, columns, edges, code, evidence = [], [], [], [], [], []
topic = re.compile(r'loan|lon_dtls|overdue|repay|disburs|ftp|nii|risk360|credit_limit', re.I)
sensitive = re.compile(r'credential|secret|password|private|cert|truststore|keystore|binary|\.env', re.I)

def save(folder, name, header, rows):
    with (out / folder / (name+'.csv')).open('w', newline='') as stream:
        writer = csv.writer(stream)
        writer.writerow(header)
        writer.writerows(rows)

for folder, suffix in [('DDL','.sql'), ('jobs/src','.yaml')]:
    for parent, dirs, names in os.walk(root / folder):
        dirs[:] = [d for d in dirs if not d.startswith('.') and not sensitive.search(d) and not (Path(parent)/d).is_symlink()]
        for name in sorted(names):
            f = Path(parent)/name
            if f.is_symlink() or not name.endswith(suffix) or sensitive.search(name) or name.startswith('.'):
                continue
            rel = f.relative_to(root).as_posix()
            inventory.append((rel, f.stat().st_size))
            lines = f.read_text(errors='replace').splitlines()
            target = next((m[1] for l in lines if (m:=re.search(r'^\s*target_table:\s*([\w.]+)',l))), '')
            relevant = topic.search(rel)
            for i, line in enumerate(lines,1):
                if line.lstrip().startswith(('--','#')): continue
                ids = re.findall(r'\bCV_\d{4}\b',line,re.I)
                for indicator in ids: evidence.append((indicator.upper(),rel,i,'identifier mention'))
                if re.search(r'\bdata_src_sr_key\s*(?:=\s*2\b|in\s*\([^)]*\b2\b)|\b2\s+(?:as\s+)?data_src_sr_key\b',line,re.I):
                    evidence.append(('source key 2',rel,i,'literal predicate or assignment; inspect context'))
                if not relevant: continue
                if m:=re.search(r'CREATE\s+TABLE\s+(?:IF NOT EXISTS\s+)?([\w.]+)',line,re.I):
                    tables.append((m[1],rel,i))
                if suffix=='.sql' and (m:=re.match(r'^\s*"([\w]+)"\s+([\w]+(?:\([\d, ]+\))?)',line)):
                    columns.append((name[:-4],m[1],m[2],rel,i))
                if suffix=='.yaml':
                    for m in re.finditer(r'\b(FROM|JOIN)\s+([\w]+(?:\.[\w]+){2})\b',line,re.I):
                        edges.append((m[2],target or 'unresolved',rel,i,m[1]))
                if re.search(r'\bloan_clsfy\b|\bdata_src_sr_key\b',line,re.I):
                    code.append((rel,i,'loan_clsfy' if 'loan_clsfy' in line.lower() else 'data_src_sr_key'))
save('metadata','SOURCE_INVENTORY',['path','bytes'],inventory)
save('metadata','TABLE_CATALOG',['declared_table','path','line'],tables)
save('metadata','COLUMN_CATALOG',['ddl_file_stem','column','declared_type','path','line'],columns)
save('metadata','STATIC_LINEAGE',['sql_reference','declared_job_target','path','line','clause'],edges)
save('reports','LENDING_CODE_MAP',['path','line','field'],code)
save('metadata','literal_evidence',['key','path','line','kind'],evidence)
# Current coverage is generated from the requirement CSV by pilot.py.
archive=base/'src_20261130.zip'
with archive.open('rb') as stream: digest=hashlib.file_digest(stream,'sha256').hexdigest()
(out/'metadata'/'archive.sha256').write_text(f'{digest}  {archive}\n')
print('files/tables/columns/edges',*(len(x) for x in [inventory,tables,columns,edges]),'hash',digest)
print('Literal evidence',evidence[:12],len(evidence))
