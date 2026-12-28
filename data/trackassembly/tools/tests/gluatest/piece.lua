--[[
 * Creates pieces on the server and snaps them to each other
 * Executed only by GLuaTest as it needs a real server
 * The cases are skipped when the models are not mounted
]]
local asmlib = trackasmlib
local sOne = "models/props_phx/trains/tracks/track_1x.mdl"
local sTwo = "models/props_phx/trains/tracks/track_2x.mdl"
local bModel = (util.IsValidModel(sOne) and util.IsValidModel(sTwo))

local function Player() -- There are no players on the test server. The game needs a real entity
  local eP = ents.Create("info_target")
  eP.CheckLimit = function() return true end
  eP.AddCount, eP.AddCleanup = function() end, function() end
  eP.Nick = function() return "GLuaTest" end; return eP end

local function Place() -- Somewhere in the air above the spawn point
  local eS = ents.FindByClass("info_player_start")[1]
  return (IsValid(eS) and eS:GetPos() or Vector()) + Vector(0, 0, 200) end

local function Point(ePiece, iD) -- World position and direction of an active point
  local tPOA = asmlib.LocatePOA(asmlib.CacheQueryPiece(ePiece:GetModel()), iD)
  local vPos, aAng = Vector(tPOA.O:Get()), Angle(tPOA.A:Get())
  return ePiece:LocalToWorld(vPos), ePiece:LocalToWorldAngles(aAng):Forward() end

local function Create(state, sModel, vPos, aAng)
  local ePiece = asmlib.NewPiece(state.Ply, sModel, vPos, aAng, 500, "0/0", nil, "OFF")
  table.insert(state.Ent, ePiece); return ePiece end

return {
  groupName = "Track Assembly pieces",
  beforeEach = function(state) state.Ply, state.Ent = Player(), {}
    state.IsPlayer = asmlib.IsPlayer
    state.Margin, asmlib.SPAWN_MARGIN = asmlib.SPAWN_MARGIN, 0
    asmlib.IsPlayer = function(oPly) return (oPly == state.Ply or state.IsPlayer(oPly)) end
  end,
  afterEach = function(state)
    asmlib.IsPlayer, asmlib.SPAWN_MARGIN = state.IsPlayer, state.Margin
    for _, ePiece in pairs(state.Ent) do if(IsValid(ePiece)) then ePiece:Remove() end end
    if(IsValid(state.Ply)) then state.Ply:Remove() end
  end,
  cases = {
    { name = "Piece is created frozen on the given location", when = bModel,
      func = function(state) local vPos = Place()
        local ePiece = Create(state, sOne, vPos, Angle(0, 30, 0))
        expect(IsValid(ePiece)).to.equal(true)
        expect(ePiece:GetModel()).to.equal(sOne)
        expect(ePiece:GetPos():Distance(vPos)).to.beLessThan(0.1)
        expect(ePiece:GetAngles().y).to.aboutEqual(30, 0.1)
        expect(ePiece:GetPhysicsObject():GetMass()).to.aboutEqual(500, 0.1)
        expect(ePiece:GetPhysicsObject():IsMotionEnabled()).to.equal(false)
      end },
    { name = "Piece is snapped to every point of another one", when = bModel,
      func = function(state)
        for iT = 1, 2 do for iH = 1, 2 do
          local eTrace = Create(state, sOne, Place(), Angle(10, 30, 20))
          local vT, vF = Point(eTrace, iT)
          local stSpawn = asmlib.GetEntitySpawn(state.Ply, eTrace, vT, sTwo, iH, 50, false, false, 0, 0, 0, 0, 0, 0, {})
          expect(stSpawn).to.exist()
          expect(stSpawn.TID).to.equal(iT)
          local eHold = Create(state, sTwo, stSpawn.SPos, stSpawn.SAng)
          expect(IsValid(eHold)).to.equal(true)
          local vH, vR = Point(eHold, iH) -- Same location and opposite directions
          expect(vH:Distance(vT)).to.beLessThan(0.1)
          expect(vF:Dot(vR)).to.beLessThan(-0.999)
        end end
      end },
    { name = "Piece is not snapped when the point is too far", when = bModel,
      func = function(state)
        local eTrace = Create(state, sOne, Place(), Angle())
        local vT = Point(eTrace, 1) + Vector(500, 0, 0)
        expect(asmlib.GetEntitySpawn(state.Ply, eTrace, vT, sTwo, 1, 50, false, false, 0, 0, 0, 0, 0, 0, {})).to.beNil()
      end }
  }
}
