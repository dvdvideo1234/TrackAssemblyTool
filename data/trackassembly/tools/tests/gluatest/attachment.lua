--[[
 * Track pieces which use model attachments for their active points
 * The origin and angle are written as `!name` in the database
 * The first cases use an imitation of a model and are executed also by
 * data/trackassembly/tools/tests/run.lua. The others need a real server
]]
local S = include("tests/trackassembly/sandbox.lua")
local tCase, sMod = {}, "models/gluatest/piece.mdl"
local sReal = "models/player/kleiner.mdl" -- Present in the game and has many attachments
local bReal = (SERVER and trackasmlib ~= nil and trackasmlib.GetAttachmentByID ~= nil
  and util.IsValidModel ~= nil and file.Exists(sReal, "GAME") and util.IsValidModel(sReal))
local tAtt = { -- Attachments in the imitated model
  {"front", Vector( 64, 0, 8), Angle(0,   0, 0)}, {"back" , Vector(-64, 0, 8), Angle(0, 180, 0)},
  {"copy" , Vector( 64, 0, 8), Angle(0,   0, 0)}, {"turn" , Vector( 64, 0, 8), Angle(0, 180, 0)}}

local function Entity(sModel) -- Has only the methods needed for reading the attachments
  local tE = setmetatable({}, {__index = function() return function() end end})
  tE.IsValid = function() return true end
  tE.EntIndex = function() return 1 end
  tE.SetModel = function(_, sM) sModel = sM end
  tE.GetModel = function() return sModel end
  tE.LookupAttachment = function(_, sID)
    for iD = 1, #tAtt do if(tAtt[iD][1] == sID) then return iD end end; return 0 end
  tE.GetAttachment = function(_, iD) local t = tAtt[iD]
    return (t and {Pos = Vector(t[2]), Ang = Angle(t[3])} or nil) end
  return tE
end
local function Load(sMode, ...) -- Every argument is a point having origin and angle
  local asmlib = S.Load(sMode); S.Env.ents.CreateClientProp = Entity
  local oB = asmlib.GetBuilderNick("PIECES")
  for iD, tP in ipairs({...}) do
    S.True(oB:Record({sMod, "Type", "Piece", iD, tP[3] or "", tP[1], tP[2], ""}), "Record "..iD) end
  return asmlib, asmlib.CacheQueryPiece(sMod)
end
local function Mode(...) S.Mode(tCase, ...) end

Mode("Origin and angle are read from the attachments", function(sMode)
  local asmlib, oRec = Load(sMode, {"!front", "!front"}, {"!back", "!back"})
  for iD = 1, 2 do local tP = asmlib.LocatePOA(oRec, iD)
    S.True(tP.O:Vector():Distance(tAtt[iD][2]) < 0.01, "Origin "..iD.." "..tP.O:String())
    S.True(tP.P:Vector():Distance(tAtt[iD][2]) < 0.01, "Point "..iD.." "..tP.P:String())
    S.True(tP.A:Angle():Forward():Dot(tAtt[iD][3]:Forward()) > 0.999, "Angle "..iD.." "..tP.A:String()) end
  S.Equal(S.Wrong(asmlib, sMod), nil, "Valid piece") end)
Mode("Attachment names are exported and not their coordinates", function(sMode)
  local asmlib, oRec = Load(sMode, {"!front", "!front"}, {"!back", "!back"})
  asmlib.LocatePOA(oRec, 1); local sR = S.Dump(asmlib, "PIECES")
  S.Equal(S.Count(sR, "\"!front\""), 2, "Front"); S.Equal(S.Count(sR, "\"!back\""), 2, "Back") end)
Mode("Two points on the same attachment are an error", function(sMode)
  S.Equal(S.Wrong(Load(sMode, {"!front", "!front"}, {"!front", "!front"}), sMod), "points 1 and 2 are the same") end)
Mode("Two attachments in the same place are an error", function(sMode)
  S.Equal(S.Wrong(Load(sMode, {"!front", "!front"}, {"!copy", "!copy"}), sMod), "points 1 and 2 are the same") end)
Mode("Same place with different direction is valid", function(sMode)
  S.Equal(S.Wrong(Load(sMode, {"!front", "!front"}, {"!turn", "!turn"}), sMod), nil) end)
Mode("Attachment and coordinates in the same place are an error", function(sMode)
  S.Equal(S.Wrong(Load(sMode, {"!front", "!front"}, {"64,0,8", ""}), sMod), "points 1 and 2 are the same") end)
Mode("Missing attachment is used as a vector and an angle", function(sMode)
  for sR, tV in pairs({["!1,2,3"] = {1, 2, 3}, ["!0,90,0"] = {0, 90, 0},
    ["!1"] = {1, 0, 0}, ["!2"] = {2, 0, 0}, ["!none"] = {0, 0, 0}}) do
    local asmlib, oRec = Load(sMode, {sR, sR}); local tP = asmlib.LocatePOA(oRec, 1)
    S.True(tP.O:IsSame(tV), "Origin "..sR.." "..tP.O:String())
    S.True(tP.A:IsSame(tV), "Angle "..sR.." "..tP.A:String())
    S.Equal(S.Wrong(asmlib, sMod), nil, "Valid piece "..sR) end end)
Mode("Missing attachments with the same value are an error", function(sMode)
  S.Equal(S.Wrong(Load(sMode, {"!none", "!none"}, {"!other", "!other"}), sMod), "points 1 and 2 are the same") end)

S.Test(tCase, "Attachments of a real model have different places", function() local asmlib = trackasmlib
  local tE, tP = {"lefteye", "righteye", "eyes"}, {}
  for _, sK in ipairs(tE) do -- The addition uses the same way of reading
    S.True(asmlib.GetAttachmentByID(sReal, sK), "Missing attachment "..sK)
    tP[sK] = asmlib.NewPOA():Decode("!"..sK, sReal, "Pos"):Vector()
    S.True(tP[sK]:Length() > 1, "Not decoded "..sK) end
  S.True(tP.lefteye:Distance(tP.righteye) > 0.1, "Both eyes are in the same place")
  local eM = asmlib.NewEntityNone(sReal); S.True(IsValid(eM), "Entity")
  local vE = asmlib.NewPOA():Decode("!lefteye", eM, "Pos"):Vector(); eM:Remove()
  S.True(vE:Distance(tP.lefteye) < 0.1, "Model and entity are different")
  S.Equal(asmlib.GetAttachmentByID(sReal, "gluatest"), nil, "Missing")
end, nil, bReal)

return {groupName = "Track Assembly attachments", cases = tCase, afterEach = S.Clean}
