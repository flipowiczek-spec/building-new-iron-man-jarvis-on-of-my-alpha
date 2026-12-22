"""Rebuilds Workspace.PigeonCrewMap in the open place (Edit mode) from src/. Uses fresh module copies, because
require() caches old sources in Edit mode."""
import json,os,subprocess,sys
LUA='''
local RS=game:GetService("ReplicatedStorage")
for _,n in {"Baseplate","SpawnLocation","_Preview"} do local x=workspace:FindFirstChild(n) if x then x:Destroy() end end
local old=RS.Shared
local fresh=old:Clone()
old.Parent=nil
fresh.Parent=RS
local ok,res=pcall(function()
 local tmp=game.ServerScriptService.PigeonCrew.MapBuilder:Clone()
 return require(tmp).build()
end)
fresh.Parent=nil
old.Parent=RS
if not ok then error(res) end
workspace.StreamingEnabled=true
workspace.StreamingMinRadius=128
workspace.StreamingTargetRadius=384
workspace.StreamOutBehavior=Enum.StreamOutBehavior.Opportunistic
game:GetService("StarterPlayer").EnableMouseLockOption=false
workspace.StreamingIntegrityMode=Enum.StreamingIntegrityMode.PauseOutsideLoadedArea
game:GetService("StarterGui").ScreenOrientation=Enum.ScreenOrientation.LandscapeSensor
local c=0 for _,d in res:GetDescendants() do if d:IsA("BasePart") then c+=1 end end
local up=res.Plaza.BirdBath:GetPivot().UpVector
return ("map parts %d, plots %d, bird bath up = %s, streaming = %s %d/%d %s"):format(c,#res.Plots:GetChildren(),tostring(up),tostring(workspace.StreamingEnabled),workspace.StreamingMinRadius,workspace.StreamingTargetRadius,workspace.StreamOutBehavior.Name)
'''
here=os.path.dirname(os.path.abspath(__file__))
calls=[{"name":"execute_luau","arguments":{"datamodel_type":"Edit","code":LUA}}]
if len(sys.argv)>1: calls+=json.load(open(sys.argv[1],encoding='utf8'))
sys.exit(subprocess.run([sys.executable,os.path.join(here,'studio_mcp.py'),'-'],input=json.dumps(calls).encode()).returncode)
