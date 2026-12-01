import sqlite3, json, time, uuid
from pathlib import Path
from .registry import AGENTS

DB=Path(__file__).resolve().parent.parent/'office.sqlite3'
SCHEMA='''
PRAGMA foreign_keys=ON;
CREATE TABLE IF NOT EXISTS projects(id TEXT PRIMARY KEY,name TEXT,root TEXT,access TEXT DEFAULT 'read-only');
CREATE TABLE IF NOT EXISTS agent_registry(id TEXT PRIMARY KEY,name TEXT,department TEXT);
CREATE TABLE IF NOT EXISTS agent_sessions(id TEXT PRIMARY KEY,agent_id TEXT,state TEXT,runtime_thread_id TEXT,created_at INTEGER,FOREIGN KEY(agent_id) REFERENCES agent_registry(id));
CREATE TABLE IF NOT EXISTS tasks(id TEXT PRIMARY KEY,title TEXT,state TEXT,complexity REAL DEFAULT 0.5,retries INTEGER DEFAULT 0,created_at INTEGER,checkpoint TEXT);
CREATE TABLE IF NOT EXISTS task_dependencies(task_id TEXT,depends_on TEXT,PRIMARY KEY(task_id,depends_on));
CREATE TABLE IF NOT EXISTS task_assignments(task_id TEXT,agent_id TEXT,state TEXT,write_scope TEXT,PRIMARY KEY(task_id,agent_id));
CREATE TABLE IF NOT EXISTS agent_workload(agent_id TEXT PRIMARY KEY,score REAL,level TEXT,updated_at INTEGER);
CREATE TABLE IF NOT EXISTS runtime_events(id TEXT PRIMARY KEY,kind TEXT,payload TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS checkpoints(task_id TEXT PRIMARY KEY,payload TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS handoffs(id TEXT PRIMARY KEY,task_id TEXT,from_agent TEXT,to_agent TEXT,payload TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS approvals(id TEXT PRIMARY KEY,kind TEXT,payload TEXT,state TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS change_requests(id TEXT PRIMARY KEY,state TEXT,backup_id TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS backups(id TEXT PRIMARY KEY,path TEXT,sha256 TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS test_runs(id TEXT PRIMARY KEY,result TEXT,details TEXT,created_at INTEGER);
CREATE TABLE IF NOT EXISTS token_metrics(id TEXT PRIMARY KEY,source TEXT,input_tokens INTEGER,output_tokens INTEGER,measured INTEGER,created_at INTEGER);
CREATE TABLE IF NOT EXISTS audit_logs(id TEXT PRIMARY KEY,action TEXT,details TEXT,created_at INTEGER);
'''
class Office:
 def __init__(self,path=DB):
  self.db=sqlite3.connect(path); self.db.row_factory=sqlite3.Row; self.db.executescript(SCHEMA); self.db.executemany('INSERT OR IGNORE INTO agent_registry VALUES(?,?,?)',[(a['id'],a['name'],a['department']) for a in AGENTS]); self.db.commit()
 def audit(self,action,details='{}'):
  self.db.execute('INSERT INTO audit_logs VALUES(?,?,?,?)',(str(uuid.uuid4()),action,details,int(time.time()))); self.db.commit()
 def submit(self,title,complexity=.5,dependencies=()):
  t=str(uuid.uuid4()); c=self.db.cursor(); c.execute('INSERT INTO tasks(id,title,state,complexity,created_at) VALUES(?,?,?,?,?)',(t,title,'queued',complexity,int(time.time()))); c.executemany('INSERT INTO task_dependencies VALUES(?,?)',[(t,x) for x in dependencies]); self.audit('task.submitted',json.dumps({'id':t})); return t
 def schedule(self,limit=2):
  limit=max(1,min(int(limit),8)); active=self.db.execute("SELECT count(*) FROM task_assignments WHERE state='active'").fetchone()[0]; slots=max(0,limit-active)
  rows=self.db.execute("SELECT t.* FROM tasks t WHERE t.state='queued' AND NOT EXISTS(SELECT 1 FROM task_dependencies d JOIN tasks p ON p.id=d.depends_on WHERE d.task_id=t.id AND p.state!='done') ORDER BY t.created_at").fetchall()
  assigned=[]
  for task in rows[:slots]:
   agent=self.db.execute("SELECT a.id FROM agent_registry a WHERE a.id!='A00' AND NOT EXISTS(SELECT 1 FROM task_assignments x WHERE x.agent_id=a.id AND x.state='active') ORDER BY a.id LIMIT 1").fetchone()
   if not agent: break
   self.db.execute("INSERT INTO task_assignments VALUES(?,?,?,NULL)",(task['id'],agent['id'],'active')); self.db.execute("UPDATE tasks SET state='active' WHERE id=?",(task['id'],)); assigned.append((task['id'],agent['id']))
  self.db.commit(); return assigned
 def workload(self,agent_id):
  active=self.db.execute("SELECT count(*) FROM task_assignments WHERE agent_id=? AND state='active'",(agent_id,)).fetchone()[0]; complexity=self.db.execute("SELECT avg(t.complexity) FROM tasks t JOIN task_assignments a ON a.task_id=t.id WHERE a.agent_id=? AND a.state='active'",(agent_id,)).fetchone()[0]
  if complexity is None: return {'score':None,'level':'UNKNOWN'}
  score=min(100,round(active*30+complexity*20)); return {'score':score,'level':'NORMAL' if score<50 else 'BUSY' if score<70 else 'HIGH LOAD' if score<85 else 'OVERLOAD'}
 def checkpoint(self,task_id,payload):
  self.db.execute('INSERT OR REPLACE INTO checkpoints VALUES(?,?,?)',(task_id,json.dumps(payload),int(time.time()))); self.db.execute('UPDATE tasks SET checkpoint=? WHERE id=?',(json.dumps(payload),task_id)); self.db.commit()
