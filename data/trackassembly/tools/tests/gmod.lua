--[[
 * Minimal Garry's Mod environment for running the library outside of the game
 * Only what the tested functions need is present. Everything else does nothing
]]
local M = {FS = {}} -- Virtual DATA folder

---------------- VECTOR ----------------
local V = {}; V.__index = V
local gF = require("ffi").new("float[1]") -- The game stores vectors and angles in single precision
local function flt(n) gF[0] = n; return tonumber(gF[0]) end
local function isv(v) return getmetatable(v) == V end
function Vector(x, y, z)
  if(isv(x)) then x, y, z = x.x, x.y, x.z end
  return setmetatable({x = flt(x or 0), y = flt(y or 0), z = flt(z or 0)}, V)
end
V.__add = function(a, b) return Vector(a.x + b.x, a.y + b.y, a.z + b.z) end
V.__sub = function(a, b) return Vector(a.x - b.x, a.y - b.y, a.z - b.z) end
V.__unm = function(a) return Vector(-a.x, -a.y, -a.z) end
V.__mul = function(a, b) if(not isv(a)) then a, b = b, a end
  return Vector(a.x * b, a.y * b, a.z * b) end
V.__div = function(a, n) return Vector(a.x / n, a.y / n, a.z / n) end
V.__eq = function(a, b) return a.x == b.x and a.y == b.y and a.z == b.z end
function V:Unpack() return self.x, self.y, self.z end
function V:SetUnpacked(x, y, z) self.x, self.y, self.z = flt(x), flt(y), flt(z) end
function V:Set(b) self:SetUnpacked(b.x, b.y, b.z) end
function V:Add(b) self:Set(self + b) end
function V:Sub(b) self:Set(self - b) end
function V:Mul(n) self:Set(self * n) end
function V:Div(n) self:Set(self / n) end
function V:Negate() self:Mul(-1) end
function V:Zero() self:Mul(0) end
function V:Dot(b) return self.x * b.x + self.y * b.y + self.z * b.z end
function V:Cross(b) return Vector(self.y * b.z - self.z * b.y,
  self.z * b.x - self.x * b.z, self.x * b.y - self.y * b.x) end
function V:LengthSqr() return self:Dot(self) end
function V:Length() return math.sqrt(self:LengthSqr()) end
function V:DistToSqr(b) return (self - b):LengthSqr() end
function V:Distance(b) return (self - b):Length() end
function V:Normalize() local n = self:Length(); self:Mul(n > 0 and 1 / n or 0); return n end
function V:GetNormalized() local v = Vector(self); v:Normalize(); return v end

---------------- ANGLE ----------------
local A = {}; A.__index = A
local function isa(a) return getmetatable(a) == A end
function Angle(p, y, r)
  if(isa(p)) then p, y, r = p.p, p.y, p.r end
  return setmetatable({p = flt(p or 0), y = flt(y or 0), r = flt(r or 0)}, A)
end
local function basis(a)
  local p, y, r = math.rad(a.p), math.rad(a.y), math.rad(a.r)
  local sp, cp, sy, cy = math.sin(p), math.cos(p), math.sin(y), math.cos(y)
  local sr, cr = math.sin(r), math.cos(r)
  return Vector(cp * cy, cp * sy, -sp),
         Vector(-sr * sp * cy + cr * sy, -sr * sp * sy - cr * cy, -sr * cp),
         Vector(cr * sp * cy + sr * sy, cr * sp * sy - sr * cy, cr * cp)
end
local function euler(f, g, u) -- Forward, right and up
  local n = math.sqrt(f.x * f.x + f.y * f.y)
  if(n > 1e-9) then
    return math.deg(math.atan2(-f.z, n)), math.deg(math.atan2(f.y, f.x)), math.deg(math.atan2(-g.z, u.z))
  end; return math.deg(math.atan2(-f.z, n)), math.deg(math.atan2(g.x, -g.y)), 0
end
function A:Forward() return (basis(self)) end
function A:Right() return (select(2, basis(self))) end
function A:Up() return (select(3, basis(self))) end
function A:Unpack() return self.p, self.y, self.r end
function A:SetUnpacked(p, y, r) self.p, self.y, self.r = flt(p), flt(y), flt(r) end
function A:Set(b) self:SetUnpacked(b.p, b.y, b.r) end
function A:Zero() self:SetUnpacked(0, 0, 0) end
local function turn(v, k, d) local c, s = math.cos(math.rad(d)), math.sin(math.rad(d))
  return v * c + k:Cross(v) * s + k * (k:Dot(v) * (1 - c)) end
function A:RotateAroundAxis(k, d) local f, g, u = basis(self)
  self:SetUnpacked(euler(turn(f, k, d), turn(g, k, d), turn(u, k, d))) end
function V:AngleEx(up) local f = self:GetNormalized()
  local g = f:Cross(up); if(g:Length() < 1e-9) then
    g = f:Cross(math.abs(f.z) < 0.9 and Vector(0, 0, 1) or Vector(-1, 0, 0)) end
  g:Normalize(); return Angle(euler(f, g, g:Cross(f))) end
function V:Angle() if(self:Length() == 0) then return Angle() end
  return self:AngleEx(Vector(0, 0, 1)) end
function V:Rotate(a) local f, g, u = basis(a); self:Set(f * self.x - g * self.y + u * self.z) end

---------------- TYPES ----------------
local P = {}; P.__index = P -- Player
function P:IsValid() return true end
function P:IsPlayer() return true end
function P:Nick() return "Tester" end
function M.Player() return setmetatable({}, P) end
local function istype(s) return function(v) return type(v) == s end end
isbool, isnumber, isstring, isfunction = istype("boolean"), istype("number"), istype("string"), istype("function")
isvector, isangle = isv, isa
function ismatrix() return false end
function isentity(v) return getmetatable(v) == P end
function istable(v) return type(v) == "table" and not (isv(v) or isa(v) or isentity(v)) end
function tobool(v) return not (v == nil or v == false or v == 0 or v == "0" or v == "false") end
function IsValid(v) return (v ~= nil and v ~= false and (not v.IsValid or v:IsValid())) end
function Color(r, g, b, a) return {r = r, g = g, b = b, a = a or 255} end
function CurTime() return 1 end
function ErrorNoHalt(...) print("ErrorNoHalt", ...) end
function IsUselessModel() return false end
function GetConVar() return nil end
SysTime, Matrix, PrintTable = os.clock, function() return {} end, print

for i, n in ipairs({"NONE", "ISOMETRIC", "WALK", "STEP", "FLY", "FLYGRAVITY", "VPHYSICS", "PUSH", "NOCLIP",
  "LADDER", "OBSERVER", "CUSTOM"}) do _G["MOVETYPE_"..n] = i - 1 end
for i, n in ipairs({"NONE", "BSP", "BBOX", "OBB", "OBB_YAW", "CUSTOM", "VPHYSICS"}) do _G["SOLID_"..n] = i - 1 end

---------------- EXTENSIONS ----------------
function string.Explode(sep, s, pat) local r, p = {}, 1
  for i = 1, #s do local a, b = s:find(sep, p, not pat); if(not a) then break end
    r[i] = s:sub(p, a - 1); p = b + 1 end
  r[#r + 1] = s:sub(p); return r end
function string.Trim(s, c) c = (c and (#c == 1 and "%"..c or c) or "%s")
  return s:match("^"..c.."*(.-)"..c.."*$") or s end
function string.GetFileFromFilename(s) return s:match("[^/]*$") end
function table.Empty(t) for k in pairs(t) do t[k] = nil end end
function table.GetKeys(t) local r = {}; for k in pairs(t) do r[#r + 1] = k end; return r end
function table.Copy(t) local r = {}
  for k, v in pairs(t) do r[k] = (istable(v) and table.Copy(v) or v) end; return r end
function math.Clamp(x, a, b) return math.max(a, math.min(b, x)) end
function math.Round(x, d) local m = 10 ^ (d or 0); return math.floor(x * m + 0.5) / m end
function math.NormalizeAngle(a) return (a + 180) % 360 - 180 end

---------------- FILES ----------------
local F = {}; F.__index = F
function F:Write(s) s = tostring(s); local d = M.FS[self.n]
  M.FS[self.n] = d:sub(1, self.p)..s..d:sub(self.p + #s + 1); self.p = self.p + #s end
function F:Read(n) local s = M.FS[self.n]:sub(self.p + 1, n and self.p + n or -1); self.p = self.p + #s; return s end
function F:ReadLine() -- The new line is a part of the result just like in the game
  local d = M.FS[self.n]; if(self.p >= #d) then return nil end
  local e = d:find("\n", self.p + 1, true) or #d
  local s = d:sub(self.p + 1, e); self.p = e; return s end
function F:EndOfFile() return self.p >= #M.FS[self.n] end
function F:Size() return #M.FS[self.n] end
function F:Tell() return self.p end
function F:Seek(p) self.p = p end
function F:Flush() end
function F:Close() end
file = {
  Exists = function(n, p) return file.Read(n, p) ~= nil end, IsDir = function() return true end, CreateDir = function() end,
  Open = function(n, m) if(m:sub(1, 1) == "r") then if(not M.FS[n]) then return nil end
    elseif(m:sub(1, 1) == "w" or not M.FS[n]) then M.FS[n] = "" end
    return setmetatable({n = n, p = (m:sub(1, 1) == "a" and #M.FS[n] or 0)}, F) end,
  Read = function(n, p) if(p ~= "LUA") then return M.FS[n] end
    local f = M.Root and io.open(M.Root..(n:gsub("^tests/trackassembly/", "../data/trackassembly/tools/tests/gluatest/")), "rb")
    if(f) then local s = f:read("*a"); f:close(); return s end end,
  Find = function(n) local t, d = {}, n:match("^(.*/)") -- Files in one folder
    for k in pairs(M.FS) do if(k:match("^(.*/)") == d) then t[#t + 1] = k:match("[^/]*$") end end
    table.sort(t); return t, {} end,
  Write = function(n, s) M.FS[n] = s end, Delete = function(n) M.FS[n] = nil end
}

---------------- EVERYTHING ELSE ----------------
local function none() end
for _, n in ipairs({"gui", "game", "ents", "draw", "vgui", "undo", "input", "timer", "render", "surface",
  "construct", "constraint", "duplicator"}) do _G[n] = setmetatable({}, {__index = function() return none end}) end
for _, n in ipairs({"Entity", "include", "Material", "DermaMenu", "RunString", "CompileFile", "WorldToLocal", "LocalToWorld",
  "SetClipboardText", "RunConsoleCommand", "SafeRemoveEntityDelayed"}) do _G[n] = none end
local oMe = M.Player(); function LocalPlayer() return oMe end
function CompileString(s, n) return loadstring(s, n) end
util = {IsValidModel = function() return true end, IsModelLoaded = function() return true end, PrecacheModel = none}
language = {GetPhrase = function(s) return s end}
bit = require("bit")
function M.Server(sR) M.Root = sR.."lua/" -- Files which are present on the test server
  for _, s in ipairs({"run", "set"}) do local n = "trackassembly/set/z_auto"..s.."_[trackassembly].txt"
    local f = io.open(sR.."data/"..n, "rb"); if(f) then M.FS[n] = f:read("*a"); f:close() end end
  function include(n) return assert(loadstring(file.Read(n, "LUA"), "@"..n))() end
end
return M
