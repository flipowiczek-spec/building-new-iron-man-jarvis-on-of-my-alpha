"""Pushes src/ into the open Studio place (Edit mode) through the official Studio MCP server.
Creates missing folders/scripts, updates changed ones, never duplicates. usage: sync.py [extra_calls.json]"""
import json,os,subprocess,sys
ROOT=os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
files=[]
for d,_,fs in os.walk(os.path.join(ROOT,'src')):
    for f in sorted(fs):
        if not f.endswith('.luau'): continue
        rel=os.path.relpath(d,os.path.join(ROOT,'src')).replace('\\','/').split('/')
        b=f[:-5]; cls='ModuleScript'
        if b.endswith('.server'): b,cls=b[:-7],'Script'
        elif b.endswith('.client'): b,cls=b[:-7],'LocalScript'
        files.append((rel,b,cls,open(os.path.join(d,f),encoding='utf8').read()))
def q(s):
    n=1
    while ']'+'='*n+']' in s: n+=1
    return '['+'='*n+'[\n'+s+']'+'='*n+']'
code=['local SE=game:GetService("ScriptEditorService")','local bad,changed,msgs=0,0,{}',
'local function put(path,name,cls,src)',
' local p=game:GetService(path[1])',
' for i=2,#path do local c=p:FindFirstChild(path[i]) if not c then c=Instance.new("Folder") c.Name=path[i] c.Parent=p end p=c end',
' local s=p:FindFirstChild(name)',
' if s and s.ClassName~=cls then error(name.." exists as "..s.ClassName) end',
' if not s then s=Instance.new(cls) s.Name=name s.Parent=p end',
' local fn,err=loadstring(src) if not fn then bad+=1 table.insert(msgs,"SYNTAX "..name..": "..tostring(err)) end',
' if s.Source~=src then SE:UpdateSourceAsync(s,function() return src end) changed+=1 end',
'end']
for rel,b,cls,src in files:
    if rel[0]=='StarterPlayer' : pass
    code.append('put({%s},%s,%s,%s)'%(','.join(json.dumps(x) for x in rel),json.dumps(b),json.dumps(cls),q(src)))
code.append('return ("synced %d files, changed %%d, syntax errors %%d"):format(changed,bad).."\\n"..table.concat(msgs,"\\n")'%len(files))
calls=[{"name":"execute_luau","arguments":{"datamodel_type":"Edit","code":'\n'.join(code)}}]
if len(sys.argv)>1: calls+=json.load(open(sys.argv[1],encoding='utf8'))
p=subprocess.run([sys.executable,os.path.join(ROOT,'tools','studio_mcp.py'),'-'],input=json.dumps(calls).encode()); sys.exit(p.returncode)
