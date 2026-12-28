--[[
 * Hiding log messages via the skip list
 * Executed by GLuaTest and by data/trackassembly/tools/tests/run.lua
]]
local asmlib = trackasmlib
local sFile = "trackassembly_gluatest.txt" -- Do not touch the list of the user

local function Check(bOnce, tLogs)
  asmlib.IsFlag("file_read_once", bOnce)
  file.Write(sFile, "\n#LocateDisabled\nLocatePOA: Missing ID\nQuickSort\n")
  local bS = asmlib.SettingsLogs("SKIP"); table.Empty(tLogs)
  local vP = asmlib.LocatePOA({Slot = "a.mdl", Offs = {}}, 5); local nH = #tLogs
        vP = asmlib.LocatePOA({Slot = "a.mdl"}, 5) -- Has another message
  return bS, asmlib.LOG_SKIP.Size, nH, #tLogs, vP
end

return {
  groupName = "Track Assembly logs",
  beforeEach = function(state)
    state.Logs, state.Max = {}, asmlib.LOG_CONFIG.Max
    state.Log , state.Path = asmlib.Log, asmlib.GetLibraryPath
    state.Skip, state.Once = asmlib.LOG_SKIP, asmlib.IsFlag("file_read_once")
    asmlib.LOG_SKIP, asmlib.LOG_CONFIG.Max = {Size = 0}, 1000
    asmlib.Log = function(sMsg) table.insert(state.Logs, sMsg) end
    asmlib.GetLibraryPath = function() return sFile end
  end,
  afterEach = function(state)
    asmlib.LOG_SKIP, asmlib.LOG_CONFIG.Max = state.Skip, state.Max
    asmlib.Log, asmlib.GetLibraryPath = state.Log, state.Path
    asmlib.IsFlag("file_read_once", tobool(state.Once)); file.Delete(sFile)
  end,
  cases = {
    { name = "Skip list hides only its own messages line by line",
      func = function(state)
        local bS, nP, nH, nA = Check(false, state.Logs)
        expect(bS).to.equal(true); expect(nP).to.equal(2) -- Loaded patterns
        expect(nH).to.equal(0); expect(nA).to.equal(1) -- Hidden and shown messages
      end },
    { name = "Skip list hides only its own messages reading at once",
      func = function(state)
        local bS, nP, nH, nA = Check(true, state.Logs)
        expect(bS).to.equal(true); expect(nP).to.equal(2)
        expect(nH).to.equal(0); expect(nA).to.equal(1)
      end }
  }
}
