--[[
 * Synchronizing and reading the files of a track pack
 * Executed by GLuaTest and by data/trackassembly/tools/tests/run.lua
 * Uses its own prefix and never writes to the database
]]
local asmlib = trackasmlib
local sP, sType = "gluatest_", "GLuaTest pack"
local tFlag = {"en_dsv_datalock", "file_read_once"}

local function Path() return asmlib.GetLibraryPath(asmlib.DIRPATH_DSV, sP, asmlib.TOOLNAME_PU.."PIECES") end

local function Pack(sName) return {
  ["models/gluatest/a.mdl"] = {
    {sType, sName, "#", "", "10,0,0", "", ""},
    {sType, sName, "#", "", "-10,0,0", "0,180,0", ""}},
  ["models/gluatest/b.mdl"] = {{sType, sName, 1, "", "", "", ""}}}
end

local function Rows() local t = {} -- The date in the header is different every time
  for sR in file.Read(Path(), "DATA"):gmatch("[^\r\n]+") do
    if(sR:sub(1, 1) ~= "#") then table.insert(t, sR) end end
  return table.concat(t, "\n"), #t
end

return {
  groupName = "Track Assembly pack authors",
  beforeEach = function(state) state.Flag = {}
    for _, sF in ipairs(tFlag) do state.Flag[sF] = tobool(asmlib.IsFlag(sF)) end
    asmlib.IsFlag("en_dsv_datalock", false); file.Delete(Path())
  end,
  afterEach = function(state) file.Delete(Path())
    for sF, bF in pairs(state.Flag) do asmlib.IsFlag(sF, bF) end
  end,
  cases = {
    { name = "Synchronizing creates the file of the pack",
      func = function()
        expect(asmlib.SynchronizeDSV("PIECES", Pack("One"), true, sP)).to.equal(true)
        expect(select(2, Rows())).to.equal(3)
      end },
    { name = "Synchronizing again gives the same file",
      func = function()
        asmlib.SynchronizeDSV("PIECES", Pack("One"), true, sP); local sR = Rows()
        expect(asmlib.SynchronizeDSV("PIECES", Pack("One"), true, sP)).to.equal(true)
        expect(Rows()).to.equal(sR)
      end },
    { name = "Existing pieces are changed only when replace is enabled",
      func = function()
        asmlib.SynchronizeDSV("PIECES", Pack("One"), true, sP); local sR = Rows()
        asmlib.SynchronizeDSV("PIECES", Pack("Two"), false, sP); expect(Rows()).to.equal(sR)
        asmlib.SynchronizeDSV("PIECES", Pack("Two"), true, sP)
        expect(Rows()).to.equal((sR:gsub("One", "Two")))
      end },
    { name = "Pack file is valid for both ways of reading and line endings",
      func = function()
        asmlib.SynchronizeDSV("PIECES", Pack("One"), true, sP)
        local sF = file.Read(Path(), "DATA").."\n" -- Having blank line at the end
        for _, sE in ipairs({"\n", "\r\n"}) do file.Write(Path(), (sF:gsub("\r?\n", sE)))
          for _, bO in ipairs({true, false}) do asmlib.IsFlag("file_read_once", bO)
            expect(asmlib.ImportDSV("PIECES", false, sP)).to.equal(true)
          end
        end
      end },
    { name = "Broken pack file is reported",
      func = function()
        file.Write(Path(), "TRACKASSEMBLY_PIECES\tmodels/gluatest/a.mdl\n")
        expect(asmlib.ImportDSV("PIECES", false, sP)).to.equal(false)
      end }
  }
}
