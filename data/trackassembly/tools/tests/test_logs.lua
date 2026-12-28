-- Log skip list
local T = ...
local sName = "trackassembly/set/trackasmlib_slskip.txt"
for _, bOnce in ipairs({false, true}) do
  local sM = (bOnce and " ( file at once )" or " ( line by line )")
  T.Test("skip list hides only its own messages"..sM, function()
    local asmlib, tLogs = T.Library(); asmlib.IsFlag("file_read_once", bOnce)
    T.GMod.FS[sName] = "\n#LocateDisabled\nLocatePOA: Missing ID\nQuickSort\n"
    T.True(asmlib.SettingsLogs("SKIP"), "List not loaded")
    T.Equal(asmlib.LOG_SKIP.Size, 2, "patterns"); table.Empty(tLogs)
    local vP = asmlib.LocatePOA({Slot = "a.mdl", Offs = {}}, 5); T.Equal(vP, nil)
    T.Equal(#tLogs, 0, "hidden message")
    vP = asmlib.LocatePOA({Slot = "a.mdl"}, 5); T.Equal(vP, nil)
    T.Equal(#tLogs, 1, "other message")
  end)
end
T.Test("the list in the repository is readable", function()
  local asmlib = T.Library()
  T.GMod.FS[sName] = T.Read("data/"..sName)
  T.True(asmlib.SettingsLogs("SKIP")); T.True(asmlib.LOG_SKIP.Size > 0)
  for iD = 1, asmlib.LOG_SKIP.Size do local s = asmlib.LOG_SKIP[iD]
    T.True(s ~= "" and s == s:Trim(), "Bad pattern #"..iD); s.find("", s) end
end)
