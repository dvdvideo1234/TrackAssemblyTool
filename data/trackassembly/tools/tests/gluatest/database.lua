--[[
 * Exporting, importing and synchronizing the database contents
 * Executed by GLuaTest and by data/trackassembly/tools/tests/run.lua
]]
local S = include("tests/trackassembly/sandbox.lua")
local tCase, tNam, sP = {}, S.Nick, "test_"
local tRow = {
  PIECES = {
    {"models/test/a.mdl", "Type A", "Piece A", 1, "10,0,0", "", "0,90,0", ""},
    {"models/test/a.mdl", "Type A", "Piece A", 2, "-10,0,0", "", "0,-90,0", ""},
    {"models/test/b's.mdl", "Type B", "Bob's piece", 1, "", "1.5,2,-3", "", ""}},
  ADDITIONS = {
    {"models/test/a.mdl", "models/test/c.mdl", "buttonx", 1, "0,0,1", "0,90,0", 6, 6, -1, -1, 1, 6}},
  PHYSPROPERTIES = {{"Type A", 1, "metal"}, {"Type A", 2, "wood"}, {"Type B", 1, "ice"}}
}
local function Test(...) S.Test(tCase, ...) end
local function Mode(...) S.Mode(tCase, ...) end
local function File(sN) return S.Path(sN, sP) end
local function Load(sMode, bEmpty) local asmlib = S.Load(sMode) -- Having the test records
  if(not bEmpty) then S.Fill(asmlib, tRow) end; return asmlib end
local function Dump(asmlib, sN) return S.Dump(asmlib, sN) end

for _, sN in ipairs(tNam) do
  Mode("Export and import "..sN, function(sMode)
    local asmlib = Load(sMode)
    S.True(asmlib.ExportDSV(sN, sP), "Export"); local sF = S.Read(File(sN))
    local sA, nA = S.Rows(sF); S.Equal(nA, #tRow[sN], "Rows")
    asmlib = Load(sMode, true); S.Write(File(sN), sF)
    S.True(asmlib.ImportDSV(sN, true, sP), "Import")
    S.Equal(Dump(asmlib, sN), sA, "Contents")
  end)
end
Mode("Import with the settings in the file", function(sMode)
  local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP)
  local sF, sN = S.Read(File("PIECES")), "dsv/custom.txt"
  asmlib = Load(sMode, true); S.Write(sN, sF)
  S.True(asmlib.ImportDSV(S.Base..sN, true), "Import"); S.Equal(Dump(asmlib, "PIECES"), S.Rows(sF), "Contents")
end)
Mode("Import without commit changes nothing", function(sMode)
  local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP); local sF = S.Read(File("PIECES"))
  asmlib = Load(sMode, true); S.Write(File("PIECES"), sF)
  S.True(asmlib.ImportDSV("PIECES", false, sP), "Import"); S.Equal(select(2, Dump(asmlib, "PIECES")), 0, "Rows")
end)
for sW, fB in pairs({
  ["other table"]    = function(s) return s..S.Row.."OTHER\ta\tb\n" end,
  ["missing column"] = function(s) return s..S.Row.."PIECES\tmodels/test/z.mdl\tType Z\n" end}) do
  Mode("Import having "..sW, function(sMode)
    local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP); asmlib.ExportDSV("ADDITIONS", sP)
    local sF, sG = S.Read(File("PIECES")), S.Read(File("ADDITIONS"))
    asmlib = Load(sMode, true); S.Write(File("PIECES"), fB(sF)); S.Write(File("ADDITIONS"), sG)
    S.Equal(asmlib.ImportDSV("PIECES", true, sP), false, "Import")
    if(sMode == "SQL") then -- Transaction must not be left open
      S.True(sql.Query("BEGIN;") ~= false, "Transaction left open: "..tostring(sql.LastError())); sql.Query("COMMIT;") end
    S.Equal(Dump(asmlib, "PIECES"), S.Rows(sF), "Rows before the wrong one")
    S.True(asmlib.ImportDSV("ADDITIONS", true, sP), "Next import")
  end)
end
Mode("Import of missing file", function(sMode)
  S.Equal(Load(sMode).ImportDSV("PIECES", true, "none_"), false, "Import") end)
for _, sN in ipairs(tNam) do
  Test("Failed export keeps the old "..sN.." file LUA", function()
    local asmlib = Load("LUA"); S.Write(File(sN), "old")
    asmlib.GetBuilderNick(sN):GetDefinition().Cache.ExportDSV = function() return false end
    S.Equal(asmlib.ExportDSV(sN, sP), false, "Export"); S.Equal(S.Read(File(sN)), "old", "File")
  end)
end
Test("Failed export keeps the old file SQL", function()
  local asmlib = Load("SQL", true); S.Write(File("PIECES"), "old")
  S.Equal(asmlib.ExportDSV("PIECES", sP), false, "Empty"); S.Equal(S.Read(File("PIECES")), "old", "Empty")
  sql.Query("DROP TABLE "..S.Row.."PIECES;")
  S.Equal(asmlib.ExportDSV("PIECES", sP), false, "Error"); S.Equal(S.Read(File("PIECES")), "old", "Error")
end, nil, S.SQL())
for _, sN in ipairs(tNam) do
  Mode("Erase and record "..sN, function(sMode)
    local asmlib = Load(sMode); local oB = asmlib.GetBuilderNick(sN); local sA = Dump(asmlib, sN)
    S.True(oB:Erase(), "Erase"); S.Equal(select(2, Dump(asmlib, sN)), 0, "Rows")
    for _, r in ipairs(tRow[sN]) do S.True(oB:Record({unpack(r)}), "Record") end
    S.Equal(Dump(asmlib, sN), sA, "Contents")
  end)
end

local function Pack(sT) return {
  ["models/test/a.mdl"] = {{sT, "Piece A", 1, "1,0,0", "", "", ""}, {sT, "Piece A", 2, "2,0,0", "", "", ""}},
  ["models/test/n.mdl"] = {{sT, "New", "#", "3,0,0", "", "", ""}}} end
local function Sync(bRepl) local asmlib = Load("LUA")
  asmlib.ExportDSV("PIECES", sP)
  S.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), bRepl, sP), "Synchronize")
  return S.Rows(S.Read(File("PIECES"))) end
Test("Synchronize adds new and keeps the old records", function() local s, n = Sync(false)
  S.Equal(n, 4, "Rows"); S.True(s:find("n.mdl", 1, true), "New"); S.True(s:find("b's.mdl", 1, true), "Other")
  S.Equal(select(2, s:gsub("Mine", "")), 1, "Replaced") end)
Test("Synchronize replaces only the given records", function() local s, n = Sync(true)
  S.Equal(n, 4, "Rows"); S.True(s:find("b's.mdl", 1, true), "Other")
  S.Equal(select(2, s:gsub("Mine", "")), 3, "Replaced") end)
Test("Synchronize twice gives the same file", function() local asmlib = Load("LUA")
  asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP); local s = S.Rows(S.Read(File("PIECES")))
  S.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP), "Second")
  S.Equal(S.Rows(S.Read(File("PIECES"))), s, "Contents") end)
Test("Synchronize denies skipped line ID and keeps the file", function() local asmlib = Load("LUA")
  asmlib.ExportDSV("PIECES", sP); local s, t = S.Read(File("PIECES")), Pack("Mine")
  t["models/test/a.mdl"][2][3] = 3
  S.Equal(asmlib.SynchronizeDSV("PIECES", t, true, sP), false, "Synchronize")
  S.Equal(S.Read(File("PIECES")), s, "File") end)
Mode("Synchronized file is imported", function(sMode) local asmlib = Load(sMode, true)
  S.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP), "Synchronize")
  S.True(asmlib.ImportDSV("PIECES", true, sP), "Import"); S.Equal(select(2, Dump(asmlib, "PIECES")), 3, "Rows") end)

for _, sN in ipairs(tNam) do Test("Translate "..sN.." to valid code", function()
  local asmlib = Load("LUA"); asmlib.ExportDSV(sN, sP); S.True(asmlib.TranslateDSV(sN, sP), "Translate")
  local sA, sC = Dump(asmlib, sN); for _, k in ipairs(S.Files("exp/")) do if(k:find("[lua-sv-tr]", 1, true)) then sC = S.Read(k) end end
  sC = S.Rows(sC); asmlib = Load("LUA", true); local fC = CompileString(sC, "translate", false); S.True(isfunction(fC), tostring(fC))
  setfenv(fC, setmetatable({[sN] = asmlib.GetBuilderNick(sN)}, {__index = _G}))(); S.Equal(Dump(asmlib, sN), sA, "Contents")
end) end

for sW, bO in pairs({["line by line"] = false, ["at once"] = true}) do
Mode("Refresh "..sW, function(sMode)
  local asmlib = Load(sMode); asmlib.IsFlag("file_read_once", bO)
  for _, sN in ipairs(tNam) do local sA = Dump(asmlib, sN); asmlib.ExportDSV(sN, sP)
    S.Write(File(sN), S.Read(File(sN)).."\n") -- Blank line at the end
    S.True(asmlib.ImportDSV(sN, true, sP, nil, nil, true), "Import "..sN); S.Equal(Dump(asmlib, sN), sA, sN) end
end)
Test("Export and import categories "..sW, function() local asmlib = Load("LUA"); asmlib.IsFlag("file_read_once", bO)
  local sF = "function(m)\n  local r = m:gsub(\"models/\", \"\")\n  return r == \"a\" and {\"x\"} or nil\nend"
  local tC = {["Type A"] = {Txt = sF}, ["Type B"] = {Txt = "function(m) return m end"}}
  S.True(asmlib.ExportCategory(3, tC, sP), "Export")
  for _, vEq in ipairs({3, 0}) do -- The marker length is given or read from the file
    table.Empty(asmlib.TABLE_CATEGORIES); S.True(asmlib.ImportCategory(vEq, sP), "Import "..vEq)
    for k, v in pairs(tC) do local c = asmlib.TABLE_CATEGORIES[k]
      S.True(c, "Missing "..k.." "..vEq); S.Equal(c.Txt, v.Txt, k.." "..vEq); S.True(isfunction(c.Cmp), "Compiled "..k) end
    S.Equal(asmlib.TABLE_CATEGORIES["Type A"].Cmp("models/a")[1], "x", "Result")
  end end) end
Mode("Refresh updates the cached properties", function(sMode) local asmlib = Load(sMode)
  S.Equal(asmlib.CacheQueryProperty("Type B")[1], "ice", "Before"); S.Equal(asmlib.CacheQueryProperty().Size, 2, "Types"); asmlib.ExportDSV("PHYSPROPERTIES", sP)
  S.Write(File("PHYSPROPERTIES"), S.Read(File("PHYSPROPERTIES")):gsub("ice", "mud"))
  S.True(asmlib.ImportDSV("PHYSPROPERTIES", true, sP, nil, nil, true), "Import")
  S.Equal(asmlib.CacheQueryProperty("Type B")[1], "mud", "After"); S.Equal(asmlib.CacheQueryProperty().Size, 2, "Types after") end)

return {groupName = "Track Assembly database", cases = tCase, afterEach = S.Clean}
