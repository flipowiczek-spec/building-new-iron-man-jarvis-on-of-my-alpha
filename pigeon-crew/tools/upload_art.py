"""Uploads new or changed assets/art/*.png to Roblox as images and records the ids in assets/art/ids.json"""
import functools, hashlib, http.server, json, os, re, subprocess, sys, threading
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART = os.path.join(ROOT, 'assets', 'art'); IDS = os.path.join(ART, 'ids.json')
ids = json.load(open(IDS)) if os.path.exists(IDS) else {}
new = []
for f in sorted(os.listdir(ART)):
    if f.endswith('.png'):
        h = hashlib.md5(open(os.path.join(ART, f), 'rb').read()).hexdigest()
        if ids.get(f[:-4], {}).get('hash') != h: new.append((f[:-4], h))
class Q(http.server.SimpleHTTPRequestHandler):
    def log_message(s, *a): pass
srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Q, directory=ART))
threading.Thread(target=srv.serve_forever, daemon=True).start()
url = f'http://localhost:{srv.server_port}/'
for k in range(0, len(new), 6):
    part = new[k:k + 6]
    p = subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'studio_mcp.py'), '-'], capture_output=True, text=True, encoding='utf8',
        input=json.dumps([dict(name='upload_image', arguments=dict(imagePaths=[url + n + '.png' for n, _ in part]))]))
    for n, h in part:
        m = re.search(re.escape(n) + r'\.png\\?"\s*:\s*\\?"(rbxassetid://\d+)', p.stdout)
        if m: ids[n] = dict(id=m[1], hash=h)
        else: print('FAILED', n, p.stdout[:400])
    json.dump(ids, open(IDS, 'w'), indent=0)
print(len(new), 'uploaded,', len(ids), 'total')
