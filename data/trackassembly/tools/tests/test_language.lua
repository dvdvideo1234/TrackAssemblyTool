-- Every translation must have the same keys as the English one
local T = ...
local tLang = {"bg", "fr", "ja", "ru", "zh-cn"}
local function Load(sL)
  local t, d = {}, {}
  for sR in T.Read("resource/localization/"..sL.."/trackassembly.properties"):gsub("^\239\187\191", ""):gmatch("[^\n]+") do
    local k, v = sR:match("^([^=#][^=]*)=(.*)$")
    if(k) then if(t[k]) then d[#d + 1] = k end; t[k] = v end
  end; return t, d
end
local function List(t) table.sort(t); return table.concat(t, ", ") end
local tEn = Load("en")
T.Test("en has work mode texts", function()
  local n = select(2, T.Read("lua/autorun/trackassembly_init.lua"):gsub("conWorkMode:Push%(", ""))
  for iD = 1, n do for _, s in ipairs({"workmode", "info", "left", "right", "right_use", "reload"}) do
    T.True(tEn["tool.trackassembly."..s.."."..iD], "Missing "..s.."."..iD) end end
end)
for _, sL in ipairs(tLang) do
  T.Test(sL.." has the same keys", function()
    local t, d = Load(sL); local m, x = {}, {}
    for k in pairs(tEn) do if(not t[k]) then m[#m + 1] = k end end
    for k in pairs(t) do if(not tEn[k]) then x[#x + 1] = k end end
    T.Equal(List(m), "", "missing"); T.Equal(List(x), "", "extra"); T.Equal(List(d), "", "repeated")
  end)
end
