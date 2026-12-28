--[[
 * Loads a separate copy of the library used by the other tests
 * It has its own name, so the SQL tables, the cache and the files
 * are not shared with the addon and the player data is not changed
 * The copy works as a client, because the server does not export
 * This is not a test file. GLuaTest ignores files without cases
]]
local sName, sPurp = "gluatest", "assembly"
local tDir = {"dsv/", "exp/", "set/"}
local tNick = {"PIECES", "ADDITIONS", "PHYSPROPERTIES"}
local S = {Nick = tNick, Base = sName..sPurp.."/", Row = (sName..sPurp):upper().."_"}

function S.Equal(a, b, s) if(a ~= b) then
  error((s or "value")..": expected "..tostring(b)..", got "..tostring(a), 2) end end
function S.True(v, s) if(not v) then error(s or "expected true", 2) end end
function S.Count(s, p) return select(2, s:gsub(p, "")) end
function S.Read(sN) return file.Read(S.Base..sN, "DATA") end
function S.Write(sN, s) file.Write(S.Base..sN, s) end
function S.Path(sN, sP) return "dsv/"..sP..sName..sPurp.."_"..sN:lower()..".txt" end
function S.Files(sD) local t = {} -- Files in a sub-folder
  for _, sF in ipairs(file.Find(S.Base..sD.."*.txt", "DATA") or {}) do table.insert(t, sD..sF) end; return t end
function S.Rows(s) local t = {} -- Everything except the comments
  for r in tostring(s or ""):gmatch("[^\r\n]+") do if(r:sub(1, 1) ~= "#") then table.insert(t, r) end end
  return table.concat(t, "\n"), #t end

function S.Clean() -- Removes everything that is created by the tests
  for _, sD in ipairs(tDir) do for _, sF in ipairs(S.Files(sD)) do file.Delete(S.Base..sF) end end
  if(S.SQL()) then for _, sN in ipairs(tNick) do sql.Query("DROP TABLE IF EXISTS "..S.Row..sN..";") end end
end
function S.SQL() return (sql ~= nil and sql.Query("SELECT 1 AS A;") and true or false) end

-- Returns a new copy of the library having empty tables. Keeps the files when requested
function S.Load(sMode, bKeep)
  if(not bKeep) then S.Clean() end
  for _, sD in ipairs(tDir) do file.CreateDir(S.Base..sD:sub(1, -2)) end
  local tEnv, asmlib = {CLIENT = true, SERVER = false}, {}
  tEnv.module = function() setfenv(2, asmlib) end
  tEnv.LocalPlayer = function() return {Nick = function() return "GLuaTest" end} end
  tEnv.ents = setmetatable({}, {__index = ents})
  tEnv.IsUselessModel = function() return false end
  tEnv.game = setmetatable({SinglePlayer = function() return false end}, {__index = game})
  tEnv.file = setmetatable({Exists = function(sN, sP) -- The test models are not real
    return (sP == "GAME" or file.Exists(sN, sP)) end}, {__index = file})
  setmetatable(tEnv, {__index = _G})
  local sLib = file.Read("trackassembly/trackasmlib.lua", "LUA")
  local fLib = CompileString(sLib, "gluatest/trackasmlib.lua", false)
  if(not isfunction(fLib)) then error(tostring(fLib)) end
  setfenv(fLib, tEnv)(); S.True(asmlib.InitBase(sName, sPurp), "InitBase")
  asmlib.MODE_DATABASE = sMode; S.Logs = {}
  asmlib.LOG_CONFIG.Max = 100000
  asmlib.Log = function(sMsg) table.insert(S.Logs, sMsg) end
  -- Create the tables by using the definitions of the addon
  local sIni = file.Read("autorun/trackassembly_init.lua", "LUA"):gsub("\r", "")
  local nA = sIni:find("asmlib.NewTable(\"PIECES\",{", 1, true)
  local nB = sIni:find("asmlib.NewTable(\"PHYSPROPERTIES\",{", 1, true)
  local _, nE = sIni:find("},true,true)", nB, true)
  local fTab = CompileString([[local asmlib = trackasmlib
    local gsSymDis, gsNoSQL, gsNoMD = asmlib.OPSYM_DISABLE, asmlib.MISS_NOSQL, asmlib.MISS_NOMD
    local gaTimerSet = {"CQT@1800@1@1", "CQT@900@1@1", "CQT@600@1@1"}
    local BEAUTY = asmlib.GetBeautify()
  ]]..sIni:sub(nA, nE), "gluatest/tables.lua", false)
  if(not isfunction(fTab)) then error(tostring(fTab)) end
  tEnv.trackasmlib = asmlib; setfenv(fTab, tEnv)()
  S.Env, S.Lib = tEnv, asmlib; return asmlib
end
function S.Fill(asmlib, tRow) -- Record the given rows
  for _, sN in ipairs(tNick) do for _, r in ipairs(tRow[sN]) do
    S.True(asmlib.GetBuilderNick(sN):Record({unpack(r)}), "Record "..sN) end end
end
function S.Dump(asmlib, sNick) local s, tN = "", {} -- Contents and rows count of the database
  for _, sN in ipairs(tNick) do if(not sNick or sNick == sN) then local sF = S.Path(sN, "dump_")
    file.Delete(S.Base..sF); asmlib.ExportDSV(sN, "dump_"); local r, n = S.Rows(S.Read(sF))
    file.Delete(S.Base..sF); if(sNick) then return r, n end
    s, tN[sN] = s.."["..sN.."]\n"..r.."\n", n end end
  return s, tN
end
function S.Run(sCode, sFile) local tErr = {} -- Execute addon script with the loaded library
  local fRun = CompileString(sCode, "lua/autorun/"..sFile..".lua", false)
  if(not isfunction(fRun)) then error(tostring(fRun), 2) end
  S.Env.ErrorNoHaltWithStack = function(s) table.insert(tErr, s) end
  setfenv(fRun, S.Env)(); S.Equal(#tErr, 0, "Errors: "..tostring(tErr[1]))
end
-- Finds wrong active points. The database can have two points in the same place, but
-- in this case their directions are different. Returns nothing when the piece is valid
function S.Wrong(asmlib, sModel)
  local oRec = asmlib.CacheQueryPiece(sModel); if(not oRec) then return "missing record" end
  if(not asmlib.LocatePOA(oRec, 1)) then return "missing point" end -- Reads the attachments
  for iD = 1, oRec.Size do for _, sK in ipairs({"P", "O", "A"}) do
    local sR = tostring(oRec.Offs[iD][sK]:Raw() or "") -- Attachment name or default coordinates
    if(sR:sub(1, 1) == asmlib.OPSYM_ENTPOSANG and not sR:find(",", 1, true)
      and not asmlib.GetAttachmentByID(sModel, sR:sub(2, -1))) then
      return "missing attachment "..sR.." in point "..iD end end end
  for iD = 1, oRec.Size do for iN = iD + 1, oRec.Size do
    local tA, tB = oRec.Offs[iD], oRec.Offs[iN]
    local aA, aB = tA.A:Angle(), tB.A:Angle()
    if(tA.O:Vector():Distance(tB.O:Vector()) < 0.01 and aA:Forward():Dot(aB:Forward()) > 0.9999
      and aA:Up():Dot(aB:Up()) > 0.9999) then return "points "..iD.." and "..iN.." are the same" end end end
end
-- Adds a test case. The function is successful when there is no error
function S.Test(tCase, sTest, fTest, sMode, vWhen)
  table.insert(tCase, {name = sTest..(sMode and " "..sMode or ""), when = vWhen,
    func = function() expect(fTest, sMode).to.succeed() end}) end
function S.Mode(tCase, sTest, fTest, bWhen) -- Same test for every database mode
  for _, sMode in ipairs({"SQL", "LUA"}) do
    S.Test(tCase, sTest, fTest, sMode, bWhen ~= false and (sMode == "LUA" or S.SQL())) end end
return S
