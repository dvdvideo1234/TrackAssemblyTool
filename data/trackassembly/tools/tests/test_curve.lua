-- Helix generation and snapping pieces to a curve
local T = ...
local asmlib = T.Library(); asmlib.LOG_CONFIG.Max = 0
local nID = 0
local function Helix(t) local oPly = T.GMod.Player()
  local tC = asmlib.CalculateHelixCurve(oPly, t.O or Vector(), t.A or Angle(), t.R or 400, t.N or 50,
    Vector(t.X or 0, t.Y or 0, t.Z or 300), Angle(t.Pitch or 0, (t.Turns or 2) * 360, t.Roll or 0))
  return tC, oPly
end
local function Snap(oPly, tC, nD) local tS = {}
  asmlib.ResetCurveSnap(oPly)
  for iD = 1, tC.CSize - 1 do asmlib.UpdateCurveSnap(oPly, iD, nD) end
  for iS = 1, tC.SSize do for iK = 1, tC.Snap[iS].Size do tS[#tS + 1] = tC.Snap[iS][iK] end end
  return tS
end
local function Lean(a, b) return math.deg(math.acos(math.Clamp(a:Dot(b), -1, 1))) end

T.Test("point is among line", function()
  local S, E = Vector(), Vector(10, 0, 0)
  T.Equal(asmlib.IsAmongLine(Vector(5, 0, 0), S, E), true, "inside")
  T.Equal(asmlib.IsAmongLine(Vector(15, 0, 0), S, E), false, "after")
  T.Equal(asmlib.IsAmongLine(Vector(-5, 0, 0), S, E), false, "before")
  T.Equal(asmlib.IsAmongLine(Vector(5, 3, 0), S, E), false, "aside")
end)
T.Test("helix starts at the origin and has all the points", function()
  local tC = Helix({O = Vector(10, 20, 30)})
  T.Near(tC.CNode[1]:Distance(Vector(10, 20, 30)), 0, 1e-6, "start")
  T.Equal(#tC.Node, 50, "nodes"); T.Equal(#tC.CNode, tC.CSize, "curve nodes"); T.Equal(#tC.CNorm, tC.CSize, "normals")
end)
T.Test("helix Z offset is for every full turn", function()
  for _, n in ipairs({20, 50, 200}) do for _, t in ipairs({1, 3, -3}) do for _, z in ipairs({20, -20}) do
    local tC = Helix({N = n, Turns = t, Z = z})
    T.Near(tC.CNode[tC.CSize].z, z * math.abs(t), 1e-3, ("samples %d turns %d"):format(n, t))
  end end end
end)
T.Test("helix yaw is the total angle", function()
  local tC = Helix({Turns = 1.25}); local v = tC.CNode[tC.CSize] -- Quarter after the first turn
  T.Near(v.x, 400, 0.01, "x"); T.Near(v.y, -400, 0.01, "y")
end)
T.Test("helix radius and yaw signs give four directions", function()
  for _, q in ipairs({{400, 2, 1, -1}, {400, -2, -1, -1}, {-400, 2, 1, 1}, {-400, -2, -1, 1}}) do
    local tC = Helix({R = q[1], Turns = q[2]}); local d, y = tC.CNode[2] - tC.CNode[1], 0
    for iD = 1, tC.CSize do if(math.abs(tC.CNode[iD].y) > math.abs(y)) then y = tC.CNode[iD].y end end
    local s = ("radius %d turns %d "):format(q[1], q[2])
    T.True(d.x * q[3] > 0, s.."goes the wrong way"); T.Near(y, 800 * q[4], 0.5, s.."side")
  end
end)
T.Test("helix bends its direction for every full turn", function()
  for _, n in ipairs({50, 100}) do
    for _, q in ipairs({{10, 0, -30, 0}, {-10, 0, 30, 0}, {0, 10, 0, 30}}) do
      local tC = Helix({Turns = 3, Pitch = q[1], Roll = q[2], N = n}); local u = tC.Info.Ore[2]:Up()
      T.Near(math.deg(math.asin(u.x)), q[3], 0.01, "forward"); T.Near(math.deg(math.asin(-u.y)), q[4], 0.01, "right")
      T.Near((tC.CNode[tC.CSize] - tC.Info.Ore[1]):Length(), 400, 0.01, "radius")
    end
  end
end)
T.Test("helix normals do not flip", function()
  for _, r in ipairs({400, -400}) do for _, t in ipairs({5, -5}) do
    local tC = Helix({R = r, Turns = t})
    for iD = 2, tC.CSize do
      T.Near(tC.CNorm[iD]:Length(), 1, 1e-6, "length"); T.True(tC.CNorm[iD].z > 0.9, "Flipped normal #"..iD) end
  end end
end)
T.Test("helix input without a result", function()
  T.Equal(Helix({R = 0}), nil, "zero radius"); T.Equal(Helix({Turns = 0}), nil, "zero turns")
end)
T.Test("pieces follow the helix without gaps", function()
  for _, nD in ipairs({32, 64, 128}) do for _, r in ipairs({400, -400}) do
    local tC, oPly = Helix({R = r, Turns = 3, Pitch = 10}); local tS = Snap(oPly, tC, nD)
    T.True(#tS > 20, "Few pieces "..#tS)
    for iD = 2, #tS do local a, b = tS[iD - 1], tS[iD]
      T.Near((a[1] + a[2]:Forward() * nD):Distance(b[1]), 0, 0.01, "gap at #"..iD)
      T.True(Lean(a[2]:Up(), b[2]:Up()) < 10, "Turned over at #"..iD)
    end
  end end
end)
T.Test("snapping again gives the same pieces", function()
  local tC, oPly = Helix({}); local n = #Snap(oPly, tC, 64)
  T.Equal(#Snap(oPly, tC, 64), n, "count"); T.True(#Snap(oPly, tC, 128) < n, "Old pieces are kept")
end)
for _, q in ipairs({{"CalculateRomCurve", 0.5}, {"CalculateBezierCurve"}}) do
  T.Test(q[1].." pieces have no gaps", function()
    local oPly = T.GMod.Player(); local tC = asmlib.GetCacheCurve(oPly)
    for _, v in ipairs({Vector(), Vector(500, 0, 0), Vector(900, 400, 50), Vector(900, 1000, 100)}) do
      table.insert(tC.Node, v); table.insert(tC.Norm, Vector(0, 0, 1)); table.insert(tC.Base, Vector(v)); tC.Size = tC.Size + 1 end
    T.True(asmlib[q[1]](oPly, 50, q[2]), "No curve"); local tS = {}
    for iD = 1, tC.CSize - 1 do asmlib.UpdateCurveSnap(oPly, iD, 64) end
    for iS = 1, tC.SSize do for iK = 1, tC.Snap[iS].Size do tS[#tS + 1] = tC.Snap[iS][iK] end end
    T.True(#tS > 15, "Few pieces "..#tS)
    for iD = 2, #tS do T.Near(tS[iD - 1][1]:Distance(tS[iD][1]), 64, 0.01, "spacing at #"..iD) end
  end)
end
