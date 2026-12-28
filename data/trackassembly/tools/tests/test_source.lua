-- Syntax and names which are used, but never defined
local T = ...
local bc = require("jit.bc")
local tFile = {
  "lua/trackassembly/trackasmlib.lua",
  "lua/autorun/trackassembly_init.lua",
  "lua/weapons/gmod_tool/stools/trackassembly.lua",
  "lua/autorun/z_autorun_[shinji85_s_rails].lua",
  "lua/vgui/dasminsliderbutton.lua"
}
local function Globals(sN) -- Returns the global names being read and written
  local fN = assert(loadstring(T.Read(sN), "@"..sN)); local tR, tW, tO = {}, {}, {}
  bc.dump(fN, {write = function(_, ...) for _, s in ipairs({...}) do tO[#tO + 1] = s end end,
    flush = function() end, close = function() end}, true)
  for sL in table.concat(tO):gmatch("[^\n]+") do
    local sO, sG = sL:match("%s(G[GS]ET)%s.-;%s\"([%w_]+)\"")
    if(sO == "GGET") then tR[sG] = true elseif(sO == "GSET") then tW[sG] = true end
  end; return tR, tW
end
for _, sN in ipairs(tFile) do
  T.Test("syntax "..sN, function() assert(loadstring(T.Read(sN), "@"..sN)) end)
end
T.Test("library names are defined", function()
  local asmlib = T.Library(); local tR, tW = Globals(tFile[1]); local tB = {}
  local tK = {CPPI = true, CreateConVar = true, _G = true, module = true} -- Provided by the game
  for iD = 2, 3 do -- Library variables which are assigned by the other files
    for sG in T.Read(tFile[iD]):gmatch("asmlib%.([%w_]+)%s*=[^=]") do tK[sG] = true end end
  for sG in pairs(tR) do
    if(asmlib[sG] == nil and not (tW[sG] or tK[sG] or _G[sG] ~= nil)) then tB[#tB + 1] = sG end
  end; table.sort(tB); T.Equal(table.concat(tB, ", "), "", "undefined")
end)
for iD = 2, 3 do
  T.Test("library functions are called via asmlib in "..tFile[iD]:match("[^/]*$"), function()
    local asmlib = T.Library(); local tR, tW = Globals(tFile[iD]); local tB = {}
    for sG in pairs(tR) do -- `IsValid` and the others below are the ones from the game
      if(asmlib[sG] ~= nil and _G[sG] == nil and not tW[sG]) then tB[#tB + 1] = sG end
    end; table.sort(tB); T.Equal(table.concat(tB, ", "), "", "missing prefix")
  end)
  T.Test("prefixed locals are defined in "..tFile[iD]:match("[^/]*$"), function()
    local tR, tW = Globals(tFile[iD]); local tB = {}
    for sG in pairs(tR) do -- Names like `gsSymRev`, `gvVecZero`, `conWorkMode`
      if((sG:find("^g[satvn]%u") or sG:find("^con%u")) and not tW[sG]) then tB[#tB + 1] = sG end
    end; table.sort(tB); T.Equal(table.concat(tB, ", "), "", "undefined")
  end)
end
