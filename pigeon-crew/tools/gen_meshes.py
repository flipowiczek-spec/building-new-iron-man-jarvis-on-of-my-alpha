"""Generates the textured meshes listed in assets/meshes.json through Studio's mesh generator and files them in
ReplicatedStorage/Models/<name>. Finished ones are skipped. usage: gen_meshes.py [name ...]   (names = redo these)"""
import json, os, queue, subprocess, sys, threading, time
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAN = os.path.join(ROOT, 'assets', 'meshes.json')
man = json.load(open(MAN, encoding='utf8'))
style, items = man['style'], man['items']
redo = set(sys.argv[1:])
PAR = int(os.environ.get('PAR', '6'))

class Rbx:
    def __init__(s):
        s.p = subprocess.Popen(['cmd', '/c', os.environ['LOCALAPPDATA'] + r'\Roblox\mcp.bat'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        s.q, s.n = queue.Queue(), 0
        threading.Thread(target=lambda: [s.q.put(l) for l in s.p.stdout], daemon=True).start()
        s.req('initialize', dict(protocolVersion='2025-03-26', capabilities={}, clientInfo=dict(name='claude-code', version='1')))
        s.send(dict(jsonrpc='2.0', method='notifications/initialized'))
        for _ in range(60):
            try:
                st = json.loads(s.call('list_roblox_studios', {}, False)[1])['studios']
                if st: s.sid = st[0]['id']; return
            except Exception: pass
            time.sleep(.5)
        raise SystemExit('no studio')
    def send(s, o): s.p.stdin.write((json.dumps(o) + '\n').encode()); s.p.stdin.flush()
    def req(s, m, params, timeout=120):
        s.n += 1; i = s.n; s.send(dict(jsonrpc='2.0', id=i, method=m, params=params))
        while True:
            o = json.loads(s.q.get(timeout=timeout))
            if o.get('id') == i and 'method' not in o: return o
    def call(s, name, args, sid=True):
        r = s.req('tools/call', dict(name=name, arguments=dict(args, studio_id=s.sid) if sid else args))
        res = r.get('result') or {}
        return not ('error' in r or res.get('isError')), '\n'.join(c.get('text', '') for c in res.get('content', [])) or str(r.get('error'))

FILE = '''
local tag, name = %s, %s
local m = game:GetService("CollectionService"):GetTagged(tag)[1]
if not m then for _, c in workspace:GetChildren() do if c:HasTag(tag) then m = c end end end
if not m then return "MISSING" end
local rs = game:GetService("ReplicatedStorage")
local f = rs:FindFirstChild("Models") or Instance.new("Folder") f.Name = "Models" f.Parent = rs
local old = f:FindFirstChild(name) if old then old:Destroy() end
m.Name = name
local out = {}
for _, d in m:GetDescendants() do if d:IsA("MeshPart") then
  d.Anchored, d.CanCollide = true, false
  table.insert(out, {name=d.Name, mesh=d.MeshId, texture=d.TextureID, size={d.Size.X,d.Size.Y,d.Size.Z}}) end end
m:PivotTo(CFrame.new()) m.Parent = f
return game:GetService("HttpService"):JSONEncode(out)'''
lock = threading.Lock()
todo = queue.Queue()
for k, v in items.items():
    if (k in redo) if redo else not v.get('parts'): todo.put(k)
print('to do', todo.qsize(), flush=True)

def worker():
    r = Rbx()
    while True:
        try: k = todo.get_nowait()
        except queue.Empty: break
        v, t0 = items[k], time.time()
        a = dict(textPrompt=v['prompt'] + ', ' + style, size=dict(zip('xyz', v['size'])), maxTriangles=v.get('tris', 3000), **{'async': True})
        if v.get('seg'): a.update(segmentation='explicit', partNames=v['seg'])
        else: a['segmentation'] = 'none'
        for attempt in range(3):
            ok, txt = r.call('generate_mesh', a)
            try: job = json.loads(txt).get('jobId')
            except Exception: job = None
            if not (ok and job): print(k, 'SUBMIT', txt[:200], flush=True); time.sleep(15); continue
            while True:
                ok, txt = r.call('wait_job_finished', dict(jobId=job, timeout=40))
                if 'Running' not in txt and 'Pending' not in txt: break
            i = txt.find('Assistant-')
            if i < 0: print(k, 'FAILED', txt[:300], flush=True); time.sleep(5); continue
            tag = txt[i:i + 46].split('"')[0].split('\\')[0]
            ok, res = r.call('execute_luau', dict(datamodel_type='Edit', code=FILE % (json.dumps(tag), json.dumps(k))))
            if not res.startswith('['): print(k, 'FILE', tag, res[:200], flush=True); break
            with lock:
                v['parts'] = json.loads(res)
                json.dump(man, open(MAN, 'w', encoding='utf8'), indent=1)
            print(f'{k} ok {time.time()-t0:.0f}s {[p["name"] for p in v["parts"]]}', flush=True); break
    r.p.stdin.close()
ts = [threading.Thread(target=worker) for _ in range(min(PAR, max(1, todo.qsize())))]
[t.start() for t in ts]; [t.join() for t in ts]
