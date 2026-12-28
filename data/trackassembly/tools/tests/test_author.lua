-- Functions used by the track pack authors. Registration, loading and script generation
local T = ...
local tNam = {"PIECES", "ADDITIONS", "PHYSPROPERTIES"}
local sSet, sDsv = "trackassembly/set/", "trackassembly/dsv/"
local sList = sSet.."trackasmlib_dsv.txt"
local tPat = {run = "z_autorun_[%s]", set = "z_autoset_[%s]"}
local tSrc = {["shipped addon"] = "lua/autorun/z_autorun_[shinji85_s_rails].lua",
  ["autorun template"] = "data/trackassembly/set/z_autorun_[trackassembly].txt",
  ["autoset template"] = "data/trackassembly/set/z_autoset_[trackassembly].txt"}
local tRow = { -- Pack having two types, special symbols, additions and properties
  PIECES = {
    {"models/pack/a.mdl", "Bob's Pack", "Piece A", 1, "10,0,0", "0,0,7.346", "0,90,0", ""},
    {"models/pack/a.mdl", "Bob's Pack", "Piece A", 2, "-10,0,0", "-128.5,0,7.346", "0,-90,0", ""},
    {"models/pack/b.mdl", "Bob's Pack", "Piece B", 1, "", "!start", "!start", "prop_dynamic"},
    {"models/pack/c.mdl", "Pack Two", "Piece C", 1, "", "1,2,3", "", ""}},
  ADDITIONS = {
    {"models/pack/a.mdl", "models/pack/x.mdl", "buttonx", 1, "0,0,1", "0,90,0", 6, 6, -1, -1, 1, 6},
    {"models/pack/a.mdl", "models/pack/y.mdl", "buttony", 2, "", "", -1, -1, 0, 0, 0, 0},
    {"models/pack/c.mdl", "models/pack/x.mdl", "buttonx", 1, "", "", 0, 0, 1, 1, 0, -1}},
  PHYSPROPERTIES = {{"Bob's Pack", 1, "metal"}, {"Bob's Pack", 2, "wood"}, {"Pack Two", 1, "ice"}}
}
local sTyp, sTwo = tRow.PIECES[1][2], "Pack Two"
local sCat = "function(m)\n  local r = m:gsub(\"models/pack/\", \"\")\n  return {r:sub(1, 1)}, \"Name\"\nend"
local function Rows(s) local t = {}
  for r in tostring(s or ""):gmatch("[^\n]+") do if(r:sub(1, 1) ~= "#") then t[#t + 1] = r end end
  return table.concat(t, "\n"), #t end
local function Dump(asmlib) local s, tN = "", {} -- Contents of the entire database
  for _, sN in ipairs(tNam) do local sF = sDsv.."dump_trackassembly_"..sN:lower()..".txt"
    T.GMod.FS[sF] = nil; asmlib.ExportDSV(sN, "dump_"); local r, n = Rows(T.GMod.FS[sF])
    T.GMod.FS[sF] = nil; s, tN[sN] = s.."["..sN.."]\n"..r.."\n", n end; return s, tN end
local tErr = {}; function ErrorNoHaltWithStack(s) tErr[#tErr + 1] = s end
local function Run(sF, sN) tErr = {} -- Execute an addon script just like the game
  local f, e = loadstring(sF, "@lua/autorun/"..sN..".lua"); T.True(f, e); f()
  T.Equal(#tErr, 0, "Errors: "..tostring(tErr[1])) end
local function Load(sMode) local asmlib, tLogs = T.Library(sMode); T.Tables(asmlib); return asmlib, tLogs end
local function Pack(sMode) local asmlib, tLogs = Load(sMode)
  asmlib.ComponentType(sTyp, sTwo); asmlib.WorkshopID(sTyp, "123456")
  asmlib.Categorize(sTyp, sCat); asmlib.Categorize(sTwo)
  for _, sN in ipairs(tNam) do for _, r in ipairs(tRow[sN]) do
    T.True(asmlib.GetBuilderNick(sN):Record({unpack(r)}), "Record") end end
  for _, sP in pairs(tPat) do local sN = sP:format("trackassembly")
    T.GMod.FS[sSet..sN..".txt"] = T.Read("data/trackassembly/set/"..sN..".txt") end
  return asmlib, tLogs end
local function Mode(sN, fT) for _, sMode in ipairs({"SQL", "LUA"}) do
  if(sMode == "SQL" and not T.HasSQL()) then T.Skip(sN.." "..sMode, "SQLite not found")
  else T.Test(sN.." "..sMode, function() fT(sMode) end) end
end end
local function Exported(sSuf) for k, v in pairs(T.GMod.FS) do
  if(k:find("/exp/", 1, true) and k:find("-"..sSuf.."]", 1, true)) then return v end end end
local function Count(s, p) return select(2, s:gsub(p, "")) end

for sN, sF in pairs(tSrc) do
  Mode("Run "..sN, function(sMode) local sC = T.Read(sF)
    local asmlib = Load(sMode); Run(sC, "test"); T.True(asmlib.ProcessDSV(), "Process")
    local s, n = Dump(asmlib); T.Equal(n.PIECES, sN == "shipped addon" and Count(sC, "\n    {myType,") or 4, "Pieces")
    T.Equal(n.ADDITIONS, sN == "shipped addon" and 6 or 0, "Additions")
    local tFS = table.Copy(T.GMod.FS); asmlib = Load(sMode) -- Start the game again
    for k, v in pairs(tFS) do T.GMod.FS[k] = v end
    Run(sC, "test"); T.True(asmlib.ProcessDSV(), "Process again"); T.Equal(Dump(asmlib), s, "Second start")
    T.Equal(Count(T.GMod.FS[sList], "\n"), 1, "Registered once")
  end)
end
for _, bSet in ipairs({false, true}) do local sSuf = bSet and "set" or "run"
  Mode("Generate and run auto"..sSuf, function(sMode)
    local asmlib, tLogs = Pack(sMode); local sD = Dump(asmlib)
    asmlib.ExportTypeRUN(sTyp, bSet); local sF = Exported(sSuf); T.True(sF, "File: "..tLogs[#tLogs])
    if(os.getenv("TA_SHOW")) then print(sF) end
    for _, sOut in ipairs(sMode == "SQL" and {"SQL", "LUA"} or {"LUA"}) do
      asmlib = Load(sOut); Run(sF, "z_"..sSuf); T.True(asmlib.ProcessDSV(), "Process")
      T.Equal(Dump(asmlib), sD, sOut.." contents")
      T.Equal(asmlib.WorkshopID(sTyp), "123456", "Workshop")
      T.Equal(select(2, asmlib.ComponentType(sTyp))[1], sTwo, "Component")
      local c = asmlib.TABLE_CATEGORIES[sTyp]; T.True(c and isfunction(c.Cmp), "Category")
      local a, b = c.Cmp("models/pack/a.mdl"); T.Equal(a[1]..b, "aName", "Category result")
    end
  end)
  Mode("Generate auto"..sSuf.." of type without records", function(sMode)
    local asmlib = Pack(sMode); asmlib.ExportTypeRUN("Empty type", bSet); local sF = Exported(sSuf)
    asmlib = Load(sMode); Run(sF, "z_"..sSuf); asmlib.ProcessDSV(); T.Equal(select(2, Dump(asmlib)).PIECES, 0, "Pieces")
  end)
end

local function Entry(asmlib) local sP = "pack_"
  T.True(asmlib.SynchronizeDSV("PIECES", {["models/pack/a.mdl"] = {{"Pack", "A", 1, "", "", "", ""}}}, true, sP), "Synchronize")
  T.True(asmlib.RegisterDSV("@one.lua", sP), "Register"); return sP end
Mode("Register the same source twice", function(sMode) local asmlib = Load(sMode); local sP = Entry(asmlib)
  T.True(asmlib.RegisterDSV("@one.lua", sP), "Again"); T.Equal(Count(T.GMod.FS[sList], "\n"), 1, "Entries")
  T.True(asmlib.ProcessDSV(), "Process"); T.Equal(select(2, Dump(asmlib)).PIECES, 1, "Pieces") end)
for _, sP in ipairs({"*pack_", "my-pack_", "*My Pack_"}) do
  Mode("Register once the prefix "..sP, function(sMode) local asmlib = Load(sMode)
    for i = 1, 3 do T.True(asmlib.RegisterDSV("@one.lua", sP), "Register") end
    T.Equal(Count(T.GMod.FS[sList], "\n"), 1, "Entries")
    T.True(asmlib.RegisterDSV("@two.lua", sP), "Other"); T.Equal(Count(T.GMod.FS[sList], "\n"), 2, "Other source") end)
end
Mode("Two sources with the same prefix are refused", function(sMode) local asmlib = Load(sMode); local sP = Entry(asmlib)
  T.True(asmlib.RegisterDSV("@two.lua", sP), "Register"); T.Equal(Count(T.GMod.FS[sList], "\n"), 2, "Entries")
  T.True(asmlib.ProcessDSV(), "Process"); T.Equal(select(2, Dump(asmlib)).PIECES, 0, "Pieces") end)
Mode("Disabled entry stays disabled", function(sMode) local asmlib = Load(sMode); local sP = Entry(asmlib)
  T.GMod.FS[sList] = "#"..T.GMod.FS[sList]; T.True(asmlib.RegisterDSV("@one.lua", sP), "Register")
  T.Equal(Count(T.GMod.FS[sList], "\n"), 1, "Entries")
  T.True(asmlib.ProcessDSV(), "Process"); T.Equal(select(2, Dump(asmlib)).PIECES, 0, "Pieces") end)
Mode("Broken pack does not stop the others", function(sMode) local asmlib = Load(sMode); Entry(asmlib)
  for i = 1, 5 do asmlib.RegisterDSV("@bad"..i, "bad"..i.."_")
    T.GMod.FS[sDsv.."bad"..i.."_trackassembly_pieces.txt"] = "TRACKASSEMBLY_PIECES\tbroken\n" end
  T.True(asmlib.ProcessDSV(), "Process"); T.Equal(select(2, Dump(asmlib)).PIECES, 1, "Pieces") end)
for sW, bO in pairs({["line by line"] = false, ["at once"] = true}) do
  Mode("Windows line endings "..sW, function(sMode) local asmlib = Load(sMode)
    asmlib.IsFlag("file_read_once", bO); local sP = Entry(asmlib)
    T.True(asmlib.ExportCategory(3, {["Pack"] = {Txt = sCat}}, sP), "Category")
    for k, v in pairs(T.GMod.FS) do T.GMod.FS[k] = (v.."\n"):gsub("\n", "\r\n") end
    T.True(asmlib.ProcessDSV(), "Process"); T.Equal(select(2, Dump(asmlib)).PIECES, 1, "Pieces")
    T.True(asmlib.TABLE_CATEGORIES["Pack"], "Category missing"); T.True(asmlib.TABLE_CATEGORIES["Pack"].Cmp, "Compiled")
  end)
end
Mode("Export the list of all pieces", function(sMode) local asmlib = Pack(sMode)
  T.True(asmlib.ExportSyncDB(), "Export"); local s = T.GMod.FS["trackassembly/exp/trackasmlib_db.txt"]
  local r, n = Rows(s); T.Equal(n, 3, "One row for a piece"); T.True(s:find("Categorize(Bob's Pack): 123456", 1, true), "Workshop")
  T.Equal(Count(s, "# Categorize"), 2, "Types"); T.True(r:find("models/pack/c.mdl", 1, true), "Model") end)
