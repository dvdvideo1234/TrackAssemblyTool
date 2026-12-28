-- Exporting, importing and synchronizing the database contents
local T = ...
local sP, sB = "test_", "trackassembly/dsv/test_trackassembly_"
local tRow = {
  PIECES = {
    {"models/test/a.mdl", "Type A", "Piece A", 1, "10,0,0", "", "0,90,0", ""},
    {"models/test/a.mdl", "Type A", "Piece A", 2, "-10,0,0", "", "0,-90,0", ""},
    {"models/test/b's.mdl", "Type B", "Bob's piece", 1, "", "1.5,2,-3", "", ""}},
  ADDITIONS = {
    {"models/test/a.mdl", "models/test/c.mdl", "buttonx", 1, "0,0,1", "0,90,0", 6, 6, -1, -1, 1, 6}},
  PHYSPROPERTIES = {{"Type A", 1, "metal"}, {"Type A", 2, "wood"}, {"Type B", 1, "ice"}}
}
local tNam = {"PIECES", "ADDITIONS", "PHYSPROPERTIES"}
local function File(sN, sF) return "trackassembly/dsv/"..(sF or sP).."trackassembly_"..sN:lower()..".txt" end
local function Rows(s) local t = {} -- Everything except the comments
  for r in tostring(s or ""):gmatch("[^\n]+") do if(r:sub(1, 1) ~= "#") then t[#t + 1] = r end end
  return table.concat(t, "\n"), #t end
local function Load(sMode, bEmpty) -- New library having the test records
  local asmlib, tLogs = T.Library(sMode); T.Tables(asmlib)
  if(not bEmpty) then for _, sN in ipairs(tNam) do for _, r in ipairs(tRow[sN]) do
    T.True(asmlib.GetBuilderNick(sN):Record({unpack(r)}), "Record "..sN) end end end
  return asmlib, tLogs
end
local function Dump(asmlib, sN) -- Database contents as text
  T.GMod.FS[File(sN, "dump_")] = nil; asmlib.ExportDSV(sN, "dump_")
  return Rows(T.GMod.FS[File(sN, "dump_")]) end
local function Mode(sN, fT) for _, sMode in ipairs({"SQL", "LUA"}) do
  if(sMode == "SQL" and not T.HasSQL()) then T.Skip(sN.." "..sMode, "SQLite not found")
  else T.Test(sN.." "..sMode, function() fT(sMode) end) end
end end

for _, sN in ipairs(tNam) do
  Mode("Export and import "..sN, function(sMode)
    local asmlib = Load(sMode)
    T.True(asmlib.ExportDSV(sN, sP), "Export"); local sF = T.GMod.FS[File(sN)]
    local sA, nA = Rows(sF); T.Equal(nA, #tRow[sN], "Rows")
    asmlib = Load(sMode, true); T.GMod.FS[File(sN)] = sF
    T.True(asmlib.ImportDSV(sN, true, sP), "Import")
    T.Equal(Dump(asmlib, sN), sA, "Contents")
  end)
end
Mode("Import with the settings in the file", function(sMode)
  local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP)
  local sF, sN = T.GMod.FS[File("PIECES")], "trackassembly/dsv/custom.txt"
  asmlib = Load(sMode, true); T.GMod.FS[sN] = sF
  T.True(asmlib.ImportDSV(sN, true), "Import"); T.Equal(Dump(asmlib, "PIECES"), Rows(sF), "Contents")
end)
Mode("Import without commit changes nothing", function(sMode)
  local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP); local sF = T.GMod.FS[File("PIECES")]
  asmlib = Load(sMode, true); T.GMod.FS[File("PIECES")] = sF
  T.True(asmlib.ImportDSV("PIECES", false, sP), "Import"); T.Equal(select(2, Dump(asmlib, "PIECES")), 0, "Rows")
end)
for sW, fB in pairs({
  ["other table"]    = function(s) return s.."TRACKASSEMBLY_OTHER\ta\tb\n" end,
  ["missing column"] = function(s) return s.."TRACKASSEMBLY_PIECES\tmodels/test/z.mdl\tType Z\n" end}) do
  Mode("Import having "..sW, function(sMode)
    local asmlib = Load(sMode); asmlib.ExportDSV("PIECES", sP); asmlib.ExportDSV("ADDITIONS", sP)
    local sF, sG = T.GMod.FS[File("PIECES")], T.GMod.FS[File("ADDITIONS")]
    asmlib = Load(sMode, true); T.GMod.FS[File("PIECES")], T.GMod.FS[File("ADDITIONS")] = fB(sF), sG
    T.Equal(asmlib.ImportDSV("PIECES", true, sP), false, "Import")
    if(sMode == "SQL") then -- Transaction must not be left open
      T.True(sql.Query("BEGIN;") ~= false, "Transaction left open: "..tostring(sql.LastError())); sql.Query("COMMIT;") end
    T.Equal(Dump(asmlib, "PIECES"), Rows(sF), "Rows before the wrong one")
    T.True(asmlib.ImportDSV("ADDITIONS", true, sP), "Next import")
  end)
end
Mode("Import of missing file", function(sMode)
  T.Equal(Load(sMode).ImportDSV("PIECES", true, "none_"), false, "Import") end)
for _, sN in ipairs(tNam) do
  T.Test("Failed export keeps the old "..sN.." file LUA", function()
    local asmlib = Load("LUA"); T.GMod.FS[File(sN)] = "old"
    asmlib.GetBuilderNick(sN):GetDefinition().Cache.ExportDSV = function() return false end
    T.Equal(asmlib.ExportDSV(sN, sP), false, "Export"); T.Equal(T.GMod.FS[File(sN)], "old", "File")
  end)
end
if(T.HasSQL()) then T.Test("Failed export keeps the old file SQL", function()
  local asmlib = Load("SQL", true); T.GMod.FS[File("PIECES")] = "old"
  T.Equal(asmlib.ExportDSV("PIECES", sP), false, "Empty"); T.Equal(T.GMod.FS[File("PIECES")], "old", "Empty")
  sql.Query("DROP TABLE TRACKASSEMBLY_PIECES;")
  T.Equal(asmlib.ExportDSV("PIECES", sP), false, "Error"); T.Equal(T.GMod.FS[File("PIECES")], "old", "Error")
end) end
for _, sN in ipairs(tNam) do
  Mode("Erase and record "..sN, function(sMode)
    local asmlib = Load(sMode); local oB = asmlib.GetBuilderNick(sN); local sA = Dump(asmlib, sN)
    T.True(oB:Erase(), "Erase"); T.Equal(select(2, Dump(asmlib, sN)), 0, "Rows")
    for _, r in ipairs(tRow[sN]) do T.True(oB:Record({unpack(r)}), "Record") end
    T.Equal(Dump(asmlib, sN), sA, "Contents")
  end)
end

local function Pack(sT) return {
  ["models/test/a.mdl"] = {{sT, "Piece A", 1, "1,0,0", "", "", ""}, {sT, "Piece A", 2, "2,0,0", "", "", ""}},
  ["models/test/n.mdl"] = {{sT, "New", "#", "3,0,0", "", "", ""}}} end
local function Sync(bRepl) local asmlib = Load("LUA")
  asmlib.ExportDSV("PIECES", sP)
  T.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), bRepl, sP), "Synchronize")
  return Rows(T.GMod.FS[File("PIECES")]) end
T.Test("Synchronize adds new and keeps the old records", function() local s, n = Sync(false)
  T.Equal(n, 4, "Rows"); T.True(s:find("n.mdl", 1, true), "New"); T.True(s:find("b's.mdl", 1, true), "Other")
  T.Equal(select(2, s:gsub("Mine", "")), 1, "Replaced") end)
T.Test("Synchronize replaces only the given records", function() local s, n = Sync(true)
  T.Equal(n, 4, "Rows"); T.True(s:find("b's.mdl", 1, true), "Other")
  T.Equal(select(2, s:gsub("Mine", "")), 3, "Replaced") end)
T.Test("Synchronize twice gives the same file", function() local asmlib = Load("LUA")
  asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP); local s = Rows(T.GMod.FS[File("PIECES")])
  T.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP), "Second")
  T.Equal(Rows(T.GMod.FS[File("PIECES")]), s, "Contents") end)
T.Test("Synchronize denies skipped line ID and keeps the file", function() local asmlib = Load("LUA")
  asmlib.ExportDSV("PIECES", sP); local s, t = T.GMod.FS[File("PIECES")], Pack("Mine")
  t["models/test/a.mdl"][2][3] = 3
  T.Equal(asmlib.SynchronizeDSV("PIECES", t, true, sP), false, "Synchronize")
  T.Equal(T.GMod.FS[File("PIECES")], s, "File") end)
Mode("Synchronized file is imported", function(sMode) local asmlib = Load(sMode, true)
  T.True(asmlib.SynchronizeDSV("PIECES", Pack("Mine"), true, sP), "Synchronize")
  T.True(asmlib.ImportDSV("PIECES", true, sP), "Import"); T.Equal(select(2, Dump(asmlib, "PIECES")), 3, "Rows") end)

for _, sN in ipairs(tNam) do T.Test("Translate "..sN.." to valid code", function()
  local asmlib = Load("LUA"); asmlib.ExportDSV(sN, sP); T.True(asmlib.TranslateDSV(sN, sP), "Translate")
  local sA, sC = Dump(asmlib, sN); for k, v in pairs(T.GMod.FS) do if(k:find("[lua-sv-tr]", 1, true)) then sC = v end end
  sC = Rows(sC); asmlib = Load("LUA", true); local fC, sE = loadstring(sC); T.True(fC, sE)
  setfenv(fC, setmetatable({[sN] = asmlib.GetBuilderNick(sN)}, {__index = _G}))(); T.Equal(Dump(asmlib, sN), sA, "Contents")
end) end

for sW, bO in pairs({["line by line"] = false, ["at once"] = true}) do
Mode("Refresh "..sW, function(sMode)
  local asmlib = Load(sMode); asmlib.IsFlag("file_read_once", bO)
  for _, sN in ipairs(tNam) do local sA = Dump(asmlib, sN); asmlib.ExportDSV(sN, sP)
    T.GMod.FS[File(sN)] = T.GMod.FS[File(sN)].."\n" -- Blank line at the end
    T.True(asmlib.ImportDSV(sN, true, sP, nil, nil, true), "Import "..sN); T.Equal(Dump(asmlib, sN), sA, sN) end
end)
T.Test("Export and import categories "..sW, function() local asmlib = Load("LUA"); asmlib.IsFlag("file_read_once", bO)
  local sF = "function(m)\n  local r = m:gsub(\"models/\", \"\")\n  return r == \"a\" and {\"x\"} or nil\nend"
  local tC = {["Type A"] = {Txt = sF}, ["Type B"] = {Txt = "function(m) return m end"}}
  T.True(asmlib.ExportCategory(3, tC, sP), "Export")
  for _, vEq in ipairs({3, 0}) do -- The marker length is given or read from the file
    table.Empty(asmlib.TABLE_CATEGORIES); T.True(asmlib.ImportCategory(vEq, sP), "Import "..vEq)
    for k, v in pairs(tC) do local c = asmlib.TABLE_CATEGORIES[k]
      T.True(c, "Missing "..k.." "..vEq); T.Equal(c.Txt, v.Txt, k.." "..vEq); T.True(isfunction(c.Cmp), "Compiled "..k) end
    T.Equal(asmlib.TABLE_CATEGORIES["Type A"].Cmp("models/a")[1], "x", "Result")
  end end) end
Mode("Refresh updates the cached properties", function(sMode) local asmlib = Load(sMode)
  T.Equal(asmlib.CacheQueryProperty("Type B")[1], "ice", "Before"); T.Equal(asmlib.CacheQueryProperty().Size, 2, "Types"); asmlib.ExportDSV("PHYSPROPERTIES", sP)
  T.GMod.FS[File("PHYSPROPERTIES")] = T.GMod.FS[File("PHYSPROPERTIES")]:gsub("ice", "mud")
  T.True(asmlib.ImportDSV("PHYSPROPERTIES", true, sP, nil, nil, true), "Import")
  T.Equal(asmlib.CacheQueryProperty("Type B")[1], "mud", "After"); T.Equal(asmlib.CacheQueryProperty().Size, 2, "Types after") end)
