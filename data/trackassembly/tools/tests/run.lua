--[[
 * Runs the tests outside of the game. Needs only LuaJIT
 * Usage from the repository root folder:
 *   luajit data/trackassembly/tools/tests/run.lua [name]
 *   name > Run only the test files containing that name
]]
local sDir = arg[0]:gsub("\\", "/"):match("^(.*)/") or "."
local sRoot, nRoot = sDir:gsub("/?data/trackassembly/tools/tests$", "")
if(nRoot == 0) then sRoot = sDir.."/../../../.." elseif(sRoot == "") then sRoot = "." end
package.path = sDir.."/?.lua;"..package.path

local T = {Root = sRoot.."/", GMod = require("gmod")}
local bSQL, vSQL = pcall(require, "sqlite")
local nPass, nFail, nSkip, sFile = 0, 0, 0, ""

function T.Read(sN) -- Read a repository file
  local f = assert(io.open(T.Root..sN, "rb"), "Missing "..sN)
  local s = f:read("*a"); f:close(); return (s:gsub("\r\n", "\n"))
end
function T.HasSQL() return (bSQL and vSQL ~= nil and vSQL ~= true) end
-- Loads a new copy of the library. Every log is stored in the returned list
function T.Library(sMode)
  CLIENT, SERVER = true, false
  trackasmlib, package.loaded["trackasmlib"] = nil, nil
  table.Empty(T.GMod.FS)
  sql = (T.HasSQL() and vSQL() or setmetatable({}, {__index = function() return function() end end}))
  assert(loadstring(T.Read("lua/trackassembly/trackasmlib.lua"), "@trackasmlib.lua"))()
  local asmlib, tLogs = trackasmlib, {}
  assert(asmlib.InitBase("track", "assembly"))
  asmlib.MODE_DATABASE = sMode or "LUA"
  asmlib.LOG_CONFIG.Max = 100000
  asmlib.Log = function(sMsg) tLogs[#tLogs + 1] = sMsg end
  return asmlib, tLogs
end
-- Creates the database tables with the definitions of the addon
function T.Tables(asmlib)
  local s = T.Read("lua/autorun/trackassembly_init.lua")
  local a = s:find('asmlib.NewTable("PIECES",{', 1, true)
  local _, e = s:find("},true,true)", s:find('asmlib.NewTable("PHYSPROPERTIES",{', 1, true), true)
  assert(loadstring([[local asmlib = trackasmlib
    local gsSymDis, gsNoSQL, gsNoMD = asmlib.OPSYM_DISABLE, asmlib.MISS_NOSQL, asmlib.MISS_NOMD
    local gaTimerSet = {"CQT@1800@1@1", "CQT@900@1@1", "CQT@600@1@1"}
    local BEAUTY = asmlib.GetBeautify()
  ]]..s:sub(a, e), "@trackassembly_init.lua"))()
end
function T.Equal(a, b, s) if(a ~= b) then
  error((s or "value")..": expected "..tostring(b)..", got "..tostring(a), 2) end end
function T.Near(a, b, e, s) if(not (math.abs(a - b) <= e)) then
  error((s or "value")..(": expected %.4f, got %.4f"):format(b, a), 2) end end
function T.True(v, s) if(not v) then error(s or "expected true", 2) end end
function T.Test(sN, fT)
  local bS, vE = xpcall(fT, function(e) return tostring(e) end)
  if(bS) then nPass = nPass + 1; print("  ok    "..sN)
  else nFail = nFail + 1; print("  FAIL  "..sN.."\n          "..vE) end
end
function T.Skip(sN, sW) nSkip = nSkip + 1; print("  skip  "..sN.." ( "..sW.." )") end

for _, sN in ipairs({"source", "language", "logs", "curve", "export"}) do
  if(not arg[1] or sN:find(arg[1], 1, true)) then print(sN)
    local bS, vE = pcall(function() assert(loadfile(sDir.."/test_"..sN..".lua"))(T) end)
    if(not bS) then nFail = nFail + 1; print("  FAIL  "..tostring(vE)) end
  end
end
print(("\npassed %d, failed %d, skipped %d"):format(nPass, nFail, nSkip))
os.exit(nFail == 0 and 0 or 1)
