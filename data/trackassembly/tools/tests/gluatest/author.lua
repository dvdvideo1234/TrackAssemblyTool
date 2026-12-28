--[[
 * Functions used by the track pack authors
 * Registration, loading, synchronization and script generation
 * Executed by GLuaTest and by data/trackassembly/tools/tests/run.lua
]]
local S = include("tests/trackassembly/sandbox.lua")
local tCase, tNam = {}, S.Nick
local sList, sTem = "set/gluatestasmlib_dsv.txt", "trackassembly/set/z_auto%s_[trackassembly].txt"
local tSrc = { -- The templates are copied in the data folder by the workflow
  ["shipped addon"] = {"autorun/z_autorun_[shinji85_s_rails].lua", "LUA"},
  ["autorun template"] = {sTem:format("run"), "DATA"},
  ["autoset template"] = {sTem:format("set"), "DATA"}}
local bTemp = (file.Exists(sTem:format("run"), "DATA") and file.Exists(sTem:format("set"), "DATA"))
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
local function Mode(...) S.Mode(tCase, ...) end
local function Pack(sMode) local asmlib = S.Load(sMode)
  asmlib.ComponentType(sTyp, sTwo); asmlib.WorkshopID(sTyp, "123456")
  asmlib.Categorize(sTyp, sCat); asmlib.Categorize(sTwo); S.Fill(asmlib, tRow)
  for _, sK in ipairs({"run", "set"}) do if(bTemp) then
    S.Write("set/z_auto"..sK.."_["..asmlib.TOOLNAME_NL.."].txt", file.Read(sTem:format(sK), "DATA")) end end
  return asmlib end
local function Exported(sSuf) for _, sF in ipairs(S.Files("exp/")) do
  if(sF:find("-"..sSuf.."]", 1, true)) then return S.Read(sF) end end end

for sN, tF in pairs(tSrc) do local bShip = (sN == "shipped addon")
  Mode("Run "..sN, function(sMode) local sC = file.Read(tF[1], tF[2])
    local asmlib = S.Load(sMode); S.Run(sC, "test"); S.True(asmlib.ProcessDSV(), "Process")
    local s, n = S.Dump(asmlib); S.Equal(n.PIECES, bShip and S.Count(sC, "\n    {myType,") or 4, "Pieces")
    S.Equal(n.ADDITIONS, bShip and 6 or 0, "Additions")
    asmlib = S.Load(sMode, true) -- Start the game again
    S.Run(sC, "test"); S.True(asmlib.ProcessDSV(), "Process again"); S.Equal(S.Dump(asmlib), s, "Second start")
    S.Equal(S.Count(S.Read(sList), "\n"), 1, "Registered once")
  end, file.Exists(tF[1], tF[2]))
end
for _, bSet in ipairs({false, true}) do local sSuf = bSet and "set" or "run"
  Mode("Generate and run auto"..sSuf, function(sMode)
    local asmlib = Pack(sMode); local sD = S.Dump(asmlib)
    asmlib.ExportTypeRUN(sTyp, bSet); local sF = Exported(sSuf); S.True(sF, "File: "..S.Logs[#S.Logs])
    for _, sOut in ipairs(sMode == "SQL" and {"SQL", "LUA"} or {"LUA"}) do
      asmlib = S.Load(sOut); S.Run(sF, "z_"..sSuf); S.True(asmlib.ProcessDSV(), "Process")
      S.Equal(S.Dump(asmlib), sD, sOut.." contents")
      S.Equal(asmlib.WorkshopID(sTyp), "123456", "Workshop")
      S.Equal(select(2, asmlib.ComponentType(sTyp))[1], sTwo, "Component")
      local c = asmlib.TABLE_CATEGORIES[sTyp]; S.True(c and isfunction(c.Cmp), "Category")
      local a, b = c.Cmp("models/pack/a.mdl"); S.Equal(a[1]..b, "aName", "Category result")
    end
  end, bTemp)
  Mode("Generate auto"..sSuf.." of type without records", function(sMode)
    local asmlib = Pack(sMode); asmlib.ExportTypeRUN("Empty type", bSet); local sF = Exported(sSuf)
    asmlib = S.Load(sMode); S.Run(sF, "z_"..sSuf); asmlib.ProcessDSV(); S.Equal(select(2, S.Dump(asmlib)).PIECES, 0, "Pieces")
  end, bTemp)
end

local function Entry(asmlib) local sP = "pack_"
  S.True(asmlib.SynchronizeDSV("PIECES", {["models/pack/a.mdl"] = {{"Pack", "A", 1, "", "", "", ""}}}, true, sP), "Synchronize")
  S.True(asmlib.RegisterDSV("@one.lua", sP), "Register"); return sP end
Mode("Register the same source twice", function(sMode) local asmlib = S.Load(sMode); local sP = Entry(asmlib)
  S.True(asmlib.RegisterDSV("@one.lua", sP), "Again"); S.Equal(S.Count(S.Read(sList), "\n"), 1, "Entries")
  S.True(asmlib.ProcessDSV(), "Process"); S.Equal(select(2, S.Dump(asmlib)).PIECES, 1, "Pieces") end)
for _, sP in ipairs({"*pack_", "my-pack_", "*My Pack_"}) do
  Mode("Register once the prefix "..sP, function(sMode) local asmlib = S.Load(sMode)
    for i = 1, 3 do S.True(asmlib.RegisterDSV("@one.lua", sP), "Register") end
    S.Equal(S.Count(S.Read(sList), "\n"), 1, "Entries")
    S.True(asmlib.RegisterDSV("@two.lua", sP), "Other"); S.Equal(S.Count(S.Read(sList), "\n"), 2, "Other source") end)
end
Mode("Two sources with the same prefix are refused", function(sMode) local asmlib = S.Load(sMode); local sP = Entry(asmlib)
  S.True(asmlib.RegisterDSV("@two.lua", sP), "Register"); S.Equal(S.Count(S.Read(sList), "\n"), 2, "Entries")
  S.True(asmlib.ProcessDSV(), "Process"); S.Equal(select(2, S.Dump(asmlib)).PIECES, 0, "Pieces") end)
Mode("Disabled entry stays disabled", function(sMode) local asmlib = S.Load(sMode); local sP = Entry(asmlib)
  S.Write(sList, "#"..S.Read(sList)); S.True(asmlib.RegisterDSV("@one.lua", sP), "Register")
  S.Equal(S.Count(S.Read(sList), "\n"), 1, "Entries")
  S.True(asmlib.ProcessDSV(), "Process"); S.Equal(select(2, S.Dump(asmlib)).PIECES, 0, "Pieces") end)
Mode("Broken pack does not stop the others", function(sMode) local asmlib = S.Load(sMode); Entry(asmlib)
  for i = 1, 5 do asmlib.RegisterDSV("@bad"..i, "bad"..i.."_")
    S.Write(S.Path("PIECES", "bad"..i.."_"), S.Row.."PIECES\tbroken\n") end
  S.True(asmlib.ProcessDSV(), "Process"); S.Equal(select(2, S.Dump(asmlib)).PIECES, 1, "Pieces") end)
local function Lines(sN, tID) local s = "" -- Records having the given line IDs
  for _, iD in ipairs(tID) do local t = {unpack(tRow[sN][1])}
    t[sN == "PHYSPROPERTIES" and 2 or 4] = iD; for i, v in ipairs(t) do t[i] = tostring(v) end
    s = s..S.Row..sN.."\t"..table.concat(t, "\t").."\n" end; return s end
for sW, tID in pairs({
  ["skipped"] = {1, 3, 4, Good = 1}, ["repeated"] = {1, 2, 2, 3, Good = 3}, ["reversed"] = {2, 1, Good = 1},
  ["zero"] = {0, 1, 2, Good = 2}, ["fractional"] = {1, 1.5, 2, Good = 2}, ["missing"] = {1, "", 2, Good = 2}}) do
  Mode("Import having "..sW.." line ID", function(sMode) for _, sN in ipairs(tNam) do
    local asmlib = S.Load(sMode); S.Write(S.Path(sN, "pack_"), Lines(sN, tID))
    S.Equal(asmlib.ImportDSV(sN, false, "pack_"), false, sN.." check")
    S.Equal(asmlib.ImportDSV(sN, true, "pack_"), false, sN.." import")
    S.Equal(select(2, S.Dump(asmlib))[sN], tID.Good, sN.." rows") end end)
end
Mode("Wrong line ID does not stop the other tables", function(sMode) local asmlib = S.Load(sMode); Entry(asmlib)
  S.Write(S.Path("PIECES", "pack_"), Lines("PIECES", {1, 3}))
  S.Write(S.Path("ADDITIONS", "pack_"), Lines("ADDITIONS", {1, 2})); S.True(asmlib.ProcessDSV(), "Process")
  local _, n = S.Dump(asmlib); S.Equal(n.PIECES, 1, "Pieces"); S.Equal(n.ADDITIONS, 2, "Additions")
  S.Equal(asmlib.CacheQueryPiece("models/pack/a.mdl").Size, 1, "Points") -- The model must be usable
  end)
for sW, bO in pairs({["line by line"] = false, ["at once"] = true}) do
  Mode("Windows line endings "..sW, function(sMode) local asmlib = S.Load(sMode)
    asmlib.IsFlag("file_read_once", bO); local sP = Entry(asmlib)
    S.True(asmlib.ExportCategory(3, {["Pack"] = {Txt = sCat}}, sP), "Category")
    for _, sD in ipairs({"dsv/", "set/"}) do for _, sF in ipairs(S.Files(sD)) do
      S.Write(sF, (S.Read(sF).."\n"):gsub("\n", "\r\n")) end end
    S.True(asmlib.ProcessDSV(), "Process"); S.Equal(select(2, S.Dump(asmlib)).PIECES, 1, "Pieces")
    S.True(asmlib.TABLE_CATEGORIES["Pack"], "Category missing"); S.True(asmlib.TABLE_CATEGORIES["Pack"].Cmp, "Compiled")
  end)
end
Mode("Export the list of all pieces", function(sMode) local asmlib = Pack(sMode)
  S.True(asmlib.ExportSyncDB(), "Export"); local s = S.Read("exp/"..asmlib.NAME_LIBRARY.."_db.txt")
  local r, n = S.Rows(s); S.Equal(n, 3, "One row for a piece"); S.True(s:find("Categorize(Bob's Pack): 123456", 1, true), "Workshop")
  S.Equal(S.Count(s, "# Categorize"), 2, "Types"); S.True(r:find("models/pack/c.mdl", 1, true), "Model") end)

local function Clean(sR) -- The enumerations are written either as names or numbers
  return (sR:gsub("[\" ]", ""):gsub("[MS]O[%u_]+", function(s) return _G[s] and tostring(_G[s]) end)) end
for _, bProp in ipairs({false, true}) do -- Exporting track type from the context menu
  Mode("ExportTypeDSV "..(bProp and "with" or "without").." physproperties", function(sMode)
    local asmlib, sT = S.Load(sMode), "Shinji85's Rails"
    S.Run(file.Read(tSrc["shipped addon"][1], "LUA"), "test"); S.True(asmlib.ProcessDSV(), "Process")
    if(bProp) then S.True(asmlib.GetBuilderNick("PHYSPROPERTIES"):Record({sT, 1, "metal"}), "Record") end
    asmlib.ExportTypeDSV(sT); local sL = S.Logs[#S.Logs]; S.True(sL:find("Success"), sL)
    local tO = {}; for _, sF in ipairs(S.Files("exp/")) do
      for _, sN in ipairs(tNam) do if(sF:find("-dsv]", 1, true) and sF:find(sN:lower(), 1, true)) then tO[sN] = S.Read(sF) end end end
    for _, sN in ipairs(tNam) do local t, a, n = {}, S.Rows(tO[sN]) -- The order of the rows is different
      for sR in a:gmatch("[^\n]+") do t[Clean(sR)] = true end
      local b, m = S.Rows(S.Read(S.Path(sN, asmlib.GetTypePrefix(sT))))
      if(sN == "PHYSPROPERTIES") then S.Equal(n, bProp and 1 or 0, sN) else S.Equal(n, m, sN)
        for sR in b:gmatch("[^\n]+") do S.True(t[Clean(sR)], "Missing "..sR) end end
    end
  end)
end

return {groupName = "Track Assembly pack authors", cases = tCase, afterEach = S.Clean}
