-- The other log tests are in gluatest/logs.lua
local T = ...
local sName = "trackassembly/set/trackasmlib_slskip.txt"
T.Test("the skip list in the repository is readable", function()
  local asmlib = T.Library()
  T.GMod.FS[sName] = T.Read("data/"..sName)
  T.True(asmlib.SettingsLogs("SKIP")); T.True(asmlib.LOG_SKIP.Size > 0)
  for iD = 1, asmlib.LOG_SKIP.Size do local s = asmlib.LOG_SKIP[iD]
    T.True(s ~= "" and s == s:Trim(), "Bad pattern #"..iD); s.find("", s) end
end)
