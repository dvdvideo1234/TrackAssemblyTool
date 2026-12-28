--[[
 * Checks whether the addon is loaded in the game correctly
 * Executed only by GLuaTest as it needs a real server
]]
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
      end }
  }
}
