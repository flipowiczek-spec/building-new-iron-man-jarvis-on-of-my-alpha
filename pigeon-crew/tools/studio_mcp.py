"""Minimal stdio client for the official Roblox Studio MCP server.
usage: rbx.py calls.json   ([{"name":..,"arguments":{..}},...]; "-" = stdin) | rbx.py --tools
Calls run in order; exits as soon as the last answer arrives."""
import subprocess,json,os,sys,threading,queue,time,base64
sys.stdout.reconfigure(encoding='utf8')
HERE=os.path.join(os.path.dirname(os.path.abspath(__file__)),".out"); os.makedirs(HERE,exist_ok=True)
p=subprocess.Popen(['cmd','/c',os.environ['LOCALAPPDATA']+r'\Roblox\mcp.bat'],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.DEVNULL)
q=queue.Queue()
def rd():
    for l in p.stdout: q.put(l)
    q.put(None)
threading.Thread(target=rd,daemon=True).start()
n=0
def send(o): p.stdin.write((json.dumps(o)+'\n').encode());p.stdin.flush()
def req(m,params,timeout=120):
    global n; n+=1; i=n
    send(dict(jsonrpc='2.0',id=i,method=m,params=params)); end=time.time()+timeout
    while True:
        l=q.get(timeout=max(.01,end-time.time()))
        if l is None: raise SystemExit('server closed')
        try:o=json.loads(l)
        except ValueError: continue
        if o.get('id')==i and 'method' not in o: return o
try:
    req('initialize',dict(protocolVersion='2025-03-26',capabilities={},clientInfo=dict(name='claude-code',version='1')))
    send(dict(jsonrpc='2.0',method='notifications/initialized'))
    tools=[]; end=time.time()+25
    while not tools and time.time()<end:
        tools=req('tools/list',{},30).get('result',{}).get('tools',[])
        if not tools: time.sleep(.3)
    if not tools: raise SystemExit('no tools: is the MCP toggle on in Studio?')
    if sys.argv[1]=='--tools':
        json.dump(tools,open(HERE+'/tools.json','w',encoding='utf8'),indent=1)
        for t in tools: print(t['name'],json.dumps({k:v.get('enum',v.get('type')) for k,v in t['inputSchema'].get('properties',{}).items()}),'req=',t['inputSchema'].get('required'))
    else:
        calls=json.load(sys.stdin if sys.argv[1]=='-' else open(sys.argv[1],encoding='utf8'))
        bad=0; sid=None; end=time.time()+40
        while not sid:
            t=req('tools/call',dict(name='list_roblox_studios',arguments={}))['result']['content'][0]['text']
            st=json.loads(t).get('studios',[])
            if st: sid=st[0].get('studio_id') or st[0].get('id'); print('STUDIO',t) if os.environ.get('V') else None
            elif time.time()>end: raise SystemExit('no studio connected')
            else: time.sleep(.3)
        for k,c in enumerate(calls):
            t0=time.time(); r=req('tools/call',dict(name=c['name'],arguments=dict(c.get('arguments',{}),studio_id=sid)),c.get('timeout',120))
            res=r.get('result') or {}
            err='error' in r or res.get('isError'); bad|=bool(err)
            print(f"## {c['name']} {time.time()-t0:.1f}s{' ERROR' if err else ''}")
            if 'error' in r: print(r['error'])
            for x in res.get('content',[]):
                if x['type']=='text': print(x['text'])
                elif x['type']=='image':
                    f=f"{HERE}/img_{int(time.time())}_{k}.png"; open(f,'wb').write(base64.b64decode(x['data'])); print('IMAGE',f)
            if err and not c.get('continue'): break
        sys.exit(int(bad))
finally:
    try:p.stdin.close();p.wait(3)
    except Exception: subprocess.run(['taskkill','/T','/F','/PID',str(p.pid)],capture_output=True)
