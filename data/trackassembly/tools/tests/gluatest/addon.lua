--[[
 * Checks whether the addon is loaded in the game correctly
 * Executed only by GLuaTest as it needs a real server
]]
local S = include("tests/trackassembly/sandbox.lua")

local function Models() local tMod = {} -- Every model in the database
  if(trackasmlib.MODE_DATABASE == "SQL") then
    local sTab = trackasmlib.GetBuilderNick("PIECES"):GetDefinition().Name
    for _, tR in ipairs(sql.Query("SELECT MODEL FROM "..sTab.." WHERE LINEID = 1;") or {}) do
      table.insert(tMod, tR.MODEL) end
  else local tCat = trackasmlib.TABLE_CATEGORIES -- Present only on the client
    trackasmlib.TABLE_CATEGORIES = (tCat or {})
    local tPan = trackasmlib.CacheQueryTree() or {Size = 0}; trackasmlib.TABLE_CATEGORIES = tCat
    for iD = 1, tPan.Size do table.insert(tMod, tPan[iD].M) end end
  return tMod
end

return {
  groupName = "Track Assembly addon",
  cases = {
    { name = "Library is loaded",
      func = function()
        expect(trackasmlib).to.exist()
        expect(trackasmlib.ARRAY_MODEDB[trackasmlib.MODE_DATABASE]).to.exist()
      end },
    { name = "Database tables are created",
      func = function()
        for _, sNick in ipairs({"PIECES", "ADDITIONS", "PHYSPROPERTIES"}) do
          expect(trackasmlib.GetBuilderNick(sNick)).to.exist()
        end
      end },
    { name = "Tool is registered in the tool gun",
      func = function()
        local tGun = weapons.GetStored("gmod_tool")
        expect(tGun).to.exist()
        expect(tGun.Tool["trackassembly"]).to.exist()
      end },
    { name = "Installed pieces have correct active points",
      func = function() -- The track packs which are not mounted are skipped
        local tWrong, nAll = {}, 0
        for _, sMod in ipairs(Models()) do if(trackasmlib.IsModel(sMod)) then
          local sE = S.Wrong(trackasmlib, sMod); nAll = nAll + 1
          if(sE) then table.insert(tWrong, sMod.." has "..sE) end end end
        expect(nAll).to.beGreaterThan(0)
        expect(table.concat(tWrong, "\n")).to.equal("")
      end }
  }
}
