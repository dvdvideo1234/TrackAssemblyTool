--[[
 * Quick check outside of the game. Needs only LuaJIT
 * The main tests are in the gluatest folder and are executed by GLuaTest
 * on a real server. Here is tested only the source code and translations
 * Usage from the repository root folder:
 *   luajit data/trackassembly/tools/tests/run.lua [name]
 *   name > Run only the test files containing that name
 * The GLuaTest files are also executed here with an imitation of the game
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
function T.Equal(a, b, s) if(a ~= b) then
  error((s or "value")..": expected "..tostring(b)..", got "..tostring(a), 2) end end
function T.Near(a, b, e, s) local d = math.abs(a - b); if(d > e or d ~= d) then
  error((s or "value")..(": expected %.4f, got %.4f"):format(b, a), 2) end end
function T.True(v, s) if(not v) then error(s or "expected true", 2) end end
function T.Test(sN, fT)
  local bS, vE = xpcall(fT, function(e) return tostring(e) end)
  if(bS) then nPass = nPass + 1; print("  ok    "..sN)
  else nFail = nFail + 1; print("  FAIL  "..sN.."\n          "..vE) end
end
function T.Skip(sN, sW) nSkip = nSkip + 1; print("  skip  "..sN.." ( "..sW.." )") end

-- Minimal version of the GLuaTest expectations which are being used
local function expect(v, ...) local tA = {n = select("#", ...), ...}
  local function Check(b, s, c) if(not b) then
    error("expected "..tostring(v).." to "..s.." "..tostring(c), 3) end end
  return {to = {
    equal         = function(c) Check(v == c, "equal", c) end,
    aboutEqual    = function(c, t) Check(math.abs(v - c) <= (t or 0.00001), "about equal", c) end,
    beLessThan    = function(c) Check(v < c, "be less than", c) end,
    beGreaterThan = function(c) Check(v > c, "be greater than", c) end,
    beNil         = function() Check(v == nil, "be", nil) end,
    succeed       = function() local b, e = pcall(v, unpack(tA, 1, tA.n)); if(not b) then error(e, 0) end end,
    exist         = function() Check(v ~= nil, "exist", "") end
  }}
end
function T.Group(sN) -- Run a file in GLuaTest format
  T.Library().LOG_CONFIG.Max = 0; table.Empty(T.GMod.FS); T.GMod.Server(T.Root)
  CLIENT, SERVER = false, true
  local tG = assert(loadstring(T.Read("data/trackassembly/tools/tests/gluatest/"..sN..".lua"), "@"..sN..".lua"))()
  for _, tC in ipairs(tG.cases) do local state = {}
    setfenv(tC.func, setmetatable({expect = expect}, {__index = _G}))
    if(tG.beforeEach) then tG.beforeEach(state) end
    if(tC.when == false) then T.Skip(tC.name, "Not available") else
      T.Test(tC.name, function() tC.func(state) end) end
    if(tG.afterEach) then tG.afterEach(state) end
  end
end

for _, sN in ipairs({"curve", "logs", "database", "author", "attachment"}) do
  if(not arg[1] or sN:find(arg[1], 1, true)) then print(sN.." ( GLuaTest )")
    local bS, vE = pcall(T.Group, sN)
    if(not bS) then nFail = nFail + 1; print("  FAIL  "..tostring(vE)) end
  end
end
for _, sN in ipairs({"source", "language", "logs"}) do
  if(not arg[1] or sN:find(arg[1], 1, true)) then print(sN)
    local bS, vE = pcall(function() assert(loadfile(sDir.."/test_"..sN..".lua"))(T) end)
    if(not bS) then nFail = nFail + 1; print("  FAIL  "..tostring(vE)) end
  end
end
print(("\npassed %d, failed %d, skipped %d"):format(nPass, nFail, nSkip))
os.exit(nFail == 0 and 0 or 1)
