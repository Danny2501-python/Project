from http.server import BaseHTTPRequestHandler,HTTPServer
from .core import Office
from .registry import AGENTS
import json
o=Office()
class H(BaseHTTPRequestHandler):
 def do_GET(self):
  data={'mode':'DISCONNECTED','agents':AGENTS,'roles':len(AGENTS),'active_sessions':0,'tasks':[dict(r) for r in o.db.execute('SELECT * FROM tasks')]}
  b=json.dumps(data).encode(); self.send_response(200); self.send_header('Content-Type','application/json'); self.send_header('Access-Control-Allow-Origin','http://localhost'); self.end_headers(); self.wfile.write(b)
HTTPServer(('127.0.0.1',8765),H).serve_forever()
