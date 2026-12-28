--[[
 * Helix generation and snapping pieces to a curve
 * Executed by GLuaTest and by data/trackassembly/tools/tests/run.lua
 * The tolerance is chosen for the single precision vectors in the game
]]
local asmlib = trackasmlib

local function Helix(t) local oPly = {} -- Every curve has its own cache
  local tC = asmlib.CalculateHelixCurve(oPly, t.O or Vector(), Angle(), t.R or 400, t.N or 50,
    Vector(0, 0, t.Z or 300), Angle(t.Pitch or 0, (t.Turns or 2) * 360, t.Roll or 0))
  return tC, oPly
end

local function GetSnaps(tC) local tS = {}
  for iS = 1, tC.SSize do for iK = 1, tC.Snap[iS].Size do
    table.insert(tS, tC.Snap[iS][iK]) end end; return tS
end

local function Snap(oPly, tC, nD)
  asmlib.ResetCurveSnap(oPly)
  for iD = 1, tC.CSize - 1 do asmlib.UpdateCurveSnap(oPly, iD, nD) end
  return GetSnaps(tC)
end

-- Pieces along a curve calculated from nodes
local function Nodes(sFunc, ...) local oPly = {}
  local tC = asmlib.GetCacheCurve(oPly)
  for iD, vN in ipairs({Vector(), Vector(500, 0, 0), Vector(900, 400, 50), Vector(900, 1000, 100)}) do
    table.insert(tC.Node, vN); table.insert(tC.Base, Vector(vN))
    table.insert(tC.Norm, Vector(0, 0, 1)); tC.Size = iD end
  if(not asmlib[sFunc](oPly, 50, ...)) then return {}, 0 end
  for iD = 1, tC.CSize - 1 do asmlib.UpdateCurveSnap(oPly, iD, 64) end
  local tS, nE = GetSnaps(tC), 0
  for iD = 2, #tS do nE = math.max(nE, math.abs(tS[iD - 1][1]:Distance(tS[iD][1]) - 64)) end
  return tS, nE -- The biggest spacing error
end

return {
  groupName = "Track Assembly curves",
  beforeEach = function(state) -- There are no players on the test server
    state.IsPlayer = asmlib.IsPlayer
    asmlib.IsPlayer = function() return true end
  end,
  afterEach = function(state)
    asmlib.IsPlayer = state.IsPlayer
  end,
  cases = {
    { name = "Point is among line",
      func = function()
        local S, E = Vector(), Vector(10, 0, 0)
        expect(asmlib.IsAmongLine(Vector( 5, 0, 0), S, E)).to.equal(true)
        expect(asmlib.IsAmongLine(Vector(15, 0, 0), S, E)).to.equal(false)
        expect(asmlib.IsAmongLine(Vector(-5, 0, 0), S, E)).to.equal(false)
        expect(asmlib.IsAmongLine(Vector( 5, 3, 0), S, E)).to.equal(false)
      end },
    { name = "Helix starts at the origin and has all the points",
      func = function()
        local tC = Helix({O = Vector(10, 20, 30)})
        expect(tC.CNode[1]:Distance(Vector(10, 20, 30))).to.beLessThan(0.01)
        expect(#tC.Node).to.equal(50)
        expect(#tC.CNode).to.equal(tC.CSize)
        expect(#tC.CNorm).to.equal(tC.CSize)
      end },
    { name = "Helix Z offset is for every full turn",
      func = function()
        for _, nN in ipairs({20, 50, 200}) do for _, nT in ipairs({1, 3, -3}) do for _, nZ in ipairs({20, -20}) do
          local tC = Helix({N = nN, Turns = nT, Z = nZ})
          expect(tC.CNode[tC.CSize].z).to.aboutEqual(nZ * math.abs(nT), 0.5)
        end end end
      end },
    { name = "Helix yaw is the total angle",
      func = function()
        local tC = Helix({Turns = 1.25}); local vE = tC.CNode[tC.CSize]
        expect(vE.x).to.aboutEqual( 400, 0.5) -- Quarter after the first turn
        expect(vE.y).to.aboutEqual(-400, 0.5)
      end },
    { name = "Helix radius and yaw signs give four directions",
      func = function()
        for _, tQ in ipairs({{400, 2, 1, -1}, {400, -2, -1, -1}, {-400, 2, 1, 1}, {-400, -2, -1, 1}}) do
          local tC = Helix({R = tQ[1], Turns = tQ[2]}); local nY = 0
          for iD = 1, tC.CSize do local nV = tC.CNode[iD].y
            if(math.abs(nV) > math.abs(nY)) then nY = nV end end
          expect((tC.CNode[2] - tC.CNode[1]).x * tQ[3]).to.beGreaterThan(0)
          expect(nY).to.aboutEqual(800 * tQ[4], 1)
        end
      end },
    { name = "Helix bends its direction for every full turn",
      func = function()
        for _, nN in ipairs({50, 100}) do
          for _, tQ in ipairs({{10, 0, -30, 0}, {-10, 0, 30, 0}, {0, 10, 0, 30}}) do
            local tC = Helix({Turns = 3, Pitch = tQ[1], Roll = tQ[2], N = nN})
            local vU = tC.Info.Ore[2]:Up()
            expect(math.deg(math.asin( vU.x))).to.aboutEqual(tQ[3], 0.2) -- Forward
            expect(math.deg(math.asin(-vU.y))).to.aboutEqual(tQ[4], 0.2) -- Right
            expect(tC.CNode[tC.CSize]:Distance(tC.Info.Ore[1])).to.aboutEqual(400, 0.5)
          end
        end
      end },
    { name = "Helix normals do not flip",
      func = function()
        for _, nR in ipairs({400, -400}) do for _, nT in ipairs({5, -5}) do
          local tC, nM = Helix({R = nR, Turns = nT}), 1
          for iD = 2, tC.CSize do nM = math.min(nM, tC.CNorm[iD].z) end
          expect(nM).to.beGreaterThan(0.9)
        end end
      end },
    { name = "Helix without radius or turns is not created",
      func = function()
        expect((Helix({R = 0}))).to.beNil()
        expect((Helix({Turns = 0}))).to.beNil()
      end },
    { name = "Pieces follow the helix without gaps",
      func = function()
        for _, nD in ipairs({32, 64, 128}) do for _, nR in ipairs({400, -400}) do
          local tC, oPly = Helix({R = nR, Turns = 3, Pitch = 10})
          local tS, nG, nU = Snap(oPly, tC, nD), 0, 1
          for iD = 2, #tS do local tA, tB = tS[iD - 1], tS[iD]
            nG = math.max(nG, (tA[1] + tA[2]:Forward() * nD):Distance(tB[1]))
            nU = math.min(nU, tA[2]:Up():Dot(tB[2]:Up()))
          end
          expect(#tS).to.beGreaterThan(20)
          expect(nG).to.beLessThan(0.1) -- Gap between two pieces
          expect(nU).to.beGreaterThan(0.98) -- Pieces are not turned over
        end end
      end },
    { name = "Snapping again does not keep the old pieces",
      func = function()
        local tC, oPly = Helix({}); local nS = #Snap(oPly, tC, 64)
        expect(#Snap(oPly, tC, 64)).to.equal(nS)
        expect(#Snap(oPly, tC, 128)).to.beLessThan(nS)
      end },
    { name = "Catmull-Rom curve pieces have equal spacing",
      func = function()
        local tS, nE = Nodes("CalculateRomCurve", 0.5)
        expect(#tS).to.beGreaterThan(15)
        expect(nE).to.beLessThan(0.1)
      end },
    { name = "Bezier curve pieces have equal spacing",
      func = function()
        local tS, nE = Nodes("CalculateBezierCurve")
        expect(#tS).to.beGreaterThan(15)
        expect(nE).to.beLessThan(0.1)
      end }
  }
}
