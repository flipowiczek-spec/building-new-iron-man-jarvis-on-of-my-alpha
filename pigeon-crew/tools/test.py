"""Runs tools/tests/server_tests.luau in the open Studio place (Edit mode) on throw-away copies of the synced scripts."""
import json,os,subprocess,sys
here=os.path.dirname(os.path.abspath(__file__))
code=open(os.path.join(here,'tests','server_tests.luau'),encoding='utf8').read()
calls=[{"name":"execute_luau","arguments":{"datamodel_type":"Edit","code":code,"timeout":110},"timeout":120}]
r=subprocess.run([sys.executable,os.path.join(here,'studio_mcp.py'),'-'],input=json.dumps(calls).encode(),capture_output=True)
t=r.stdout.decode('utf8'); print(t); sys.exit(1 if r.returncode or 'FAIL' in t or ' 0 failed' not in t else 0)
