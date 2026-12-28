-- Exporting track type from the context menu
local T = ...
local sType, sPref = "Shinji85's Rails", "shinji85_s_rails"
local function Rows(sN) local t = {} -- Records from a DSV file
  for sR in sN:gmatch("[^\n]+") do if(sR:find("^TRACKASSEMBLY_")) then t[#t + 1] = sR end end; return t end
local function Clean(sR) -- The enumerations are written using their names
  return (sR:gsub("[\" ]", ""):gsub("[MS]O[%u_]+", function(s) return _G[s] and tostring(_G[s]) end)) end
local function Source(sN) return Rows(T.Read("data/trackassembly/dsv/"..sPref.."trackassembly_"..sN..".txt")) end
local function Fill(asmlib, sN)
  for _, sR in ipairs(Source(sN)) do local t = {}
    for _, v in ipairs(string.Explode("\t", sR)) do t[#t + 1] = asmlib.GetStrip(v) end; table.remove(t, 1)
    local bS = asmlib.GetBuilderNick(sN:upper()):Record(t); T.True(bS, "Record "..sR)
  end
end
local function Export(sMode, bProp)
  local asmlib, tLogs = T.Library(sMode); T.Tables(asmlib)
  Fill(asmlib, "pieces"); Fill(asmlib, "additions")
  if(bProp) then local bS = asmlib.GetBuilderNick("PHYSPROPERTIES"):Record({sType, 1, "metal"}); T.True(bS) end
  table.Empty(T.GMod.FS); table.Empty(tLogs); asmlib.ExportTypeDSV(sType)
  local sF = "trackassembly/exp/["..sMode:lower().."-dsv]"..sPref.."trackassembly_%s.txt"
  return function(sN) return Rows(T.GMod.FS[sF:format(sN)] or "") end, tLogs
end
for _, sMode in ipairs({"SQL", "LUA"}) do for _, bProp in ipairs({false, true}) do
  local sN = "ExportTypeDSV "..sMode..(bProp and " with" or " without").." physproperties"
  if(sMode == "SQL" and not T.HasSQL()) then T.Skip(sN, "SQLite not found") else
    T.Test(sN, function()
      local fRows, tLogs = Export(sMode, bProp)
      for _, sT in ipairs({"pieces", "additions"}) do local a, b = fRows(sT), Source(sT)
        T.Equal(#a, #b, sT); for i = 1, #a do a[i], b[i] = Clean(a[i]), Clean(b[i]) end
        table.sort(a); table.sort(b); for i = 1, #a do T.Equal(a[i], b[i], sT.." row") end
      end
      T.Equal(#fRows("physproperties"), bProp and 1 or 0, "physproperties")
      T.True(tLogs[#tLogs]:find("Success"), tLogs[#tLogs])
    end)
  end
end end
