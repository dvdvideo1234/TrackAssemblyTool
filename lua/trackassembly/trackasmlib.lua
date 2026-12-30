local GENV = _G

local SERVER = SERVER
local CLIENT = CLIENT

---------------- Localizing needed libraries ----------------

local os         = os
local sql        = sql
local bit        = bit
local gui        = gui
local game       = game
local util       = util
local ents       = ents
local file       = file
local math       = math
local draw       = draw
local vgui       = vgui
local undo       = undo
local input      = input
local timer      = timer
local table      = table
local debug      = debug
local render     = render
local string     = string
local surface    = surface
local language   = language
local construct  = construct
local constraint = constraint
local duplicator = duplicator

---------------- Localizing needed functions ----------------

local next                    = next
local type                    = type
local print                   = print
local pcall                   = pcall
local Angle                   = Angle
local Color                   = Color
local pairs                   = pairs
local select                  = select
local tobool                  = tobool
local isbool                  = isbool
local Vector                  = Vector
local Matrix                  = Matrix
local unpack                  = unpack
local Entity                  = Entity
local istable                 = istable
local isangle                 = isangle
local include                 = include
local require                 = require
local CurTime                 = CurTime
local SysTime                 = SysTime
local IsValid                 = IsValid
local getfenv                 = getfenv
local isnumber                = isnumber
local isstring                = isstring
local isvector                = isvector
local ismatrix                = ismatrix
local isentity                = isentity
local Material                = Material
local tonumber                = tonumber
local tostring                = tostring
local GetConVar               = GetConVar
local DermaMenu               = DermaMenu
local RunString               = RunString
local isfunction              = isfunction
local PrintTable              = PrintTable
local LocalPlayer             = LocalPlayer
local ErrorNoHalt             = ErrorNoHalt
local CompileFile             = CompileFile
local WorldToLocal            = WorldToLocal
local LocalToWorld            = LocalToWorld
local CreateConVar            = CreateConVar
local getmetatable            = getmetatable
local setmetatable            = setmetatable
local LocalToWorld            = LocalToWorld
local CompileString           = CompileString
local collectgarbage          = collectgarbage
local IsUselessModel          = IsUselessModel
local SetClipboardText        = SetClipboardText
local RunConsoleCommand       = RunConsoleCommand
local SafeRemoveEntityDelayed = SafeRemoveEntityDelayed

---------------- CACHES SPACE --------------------

local libCache  = {} -- Used to cache stuff in a pool
local libAction = {} -- Used to attach external function to the lib
local libPlayer = {} -- Used to allocate personal space for players
local libQTable = {} -- Used to allocate SQL table builder objects
local libModel  = {} -- Used to store the the valid models status
local libConcat = {} -- Used to store concatenation strings

module("trackasmlib")

local MENV = getfenv()

---------------------------- COMPATIBILITY ----------------------------

function GetOpVar(sK)
  if(not IsHere(sK)) then return end
  if(not isstring(sK)) then return end
  return MENV[sK:upper()]
end

function SetOpVar(sK, vV)
  if(not IsHere(sK)) then return end
  if(not isstring(sK)) then return end
  MENV[sK:upper()] = vV
end

---------------------------- PRIMITIVES ----------------------------

function IsHere(vV)
  return (vV ~= nil)
end

function SetConcat(...)
  local nC, iC = select("#", ...), nil
  for iC = 1, nC do -- Read params count
    local vC = select(iC, ...)
    iC = table.insert(libConcat, tostring(vC))
  end; return iC
end

function GetConcat(...)
  local iC = SetConcat(...)
  local cC = table.concat(libConcat)
  table.Empty(libConcat); return cC
end

function GetInstPrefix()
  local sS = (SERVER and "sv" or "na")
  local sP = (CLIENT and "cl" or sS)
  return sP..OPSYM_DIVIDER
end

function GetTypePrefix(sT)
  local tS = TYPEN_SUBSTR.P
  local sT = tostring(sT or ""):Trim()
  return sT:gsub(unpack(tS)):lower()
end

function GetTypeNormal(sT)
  local tS = TYPEN_SUBSTR.N
  local sT = tostring(sT or ""):Trim()
  return sT:gsub(unpack(tS))
end

function GetTypeConfig(sT)
  local sT = GetTypeNormal(sT)
  local sP = GetTypePrefix(sT)
  local tW = TABLE_WSIDADDON
  if(sT == sP) then
    sT = tostring(tW.Type[sP] or "")
  end; return sT, sP
end

function IsInit()
  return IsHere(TIME_INIT)
end

function IsBlank(vV)
  if(not isstring(vV)) then return false end
  return (vV == "")
end

function IsNull(vV)
  if(not isstring(vV)) then return false end
  return (vV == MISS_NOSQL)
end

function IsDisable(vV)
  if(not isstring(vV)) then return false end
  return (vV:sub(1,1) == OPSYM_DISABLE)
end

function IsEmpty(tV)
  return (istable(tV) and not next(tV))
end

function IsExact(vV)
  if(not isstring(vV)) then return false end
  return (vV:sub(1,1) == "*")
end

function GetNameExp(vV)
  local sPrf, bExa = TOOLNAME_PL, IsExact(vV)
  local sNam = (bExa and vV:sub(2, -1) or vV)
  local sKey = (bExa and vV:sub(2, -1) or (sPrf..vV))
  return sKey:lower(), sNam:lower(), bExa -- Extracted convar name
end

function IsPlayer(oPly)
  if(not IsHere(oPly))    then return false end
  if(not isentity(oPly))  then return false end
  if(not oPly:IsValid())  then return false end
  if(not oPly:IsPlayer()) then return false end
  return true
end

function IsOther(oEnt)
  if(not IsHere(oEnt))   then return true end
  if(not isentity(oEnt)) then return true end
  if(not oEnt:IsValid()) then return true end
  if(oEnt:IsPlayer())    then return true end
  if(oEnt:IsVehicle())   then return true end
  if(oEnt:IsNPC())       then return true end
  if(oEnt:IsRagdoll())   then return true end
  if(oEnt:IsWeapon())    then return true end
  if(oEnt:IsWidget())    then return true end
  return false
end

--[[
 * Reports the type and actual value for one argument
 * Reports vararg containing many values concatenated
 * The return value must always return a string
 * Vararg: ()             > |
 * Vararg: (66)           > {number}|66|
 * Vararg: (66,nil,"asd") > |66|nil|asd|
]]
function GetReport(...)
  local sD = (OPSYM_VERTDIV or "|")
  local nV = select("#", ...) -- Read report count
  if(nV == 0) then return sD end -- Nothing to report
  if(nV == 1) then local sV = select(1, ...)
    return GetConcat("{",type(sV),"}",sD,sV,sD)
  end; table.insert(libConcat, sD)
  for iV = 1, nV do local sV = tostring(select(iV,...))
    table.insert(libConcat,sV); table.insert(libConcat,sD) end
  local sV = table.concat(libConcat); table.Empty(libConcat)
  return sV -- Concatenate vararg and return a string
end

-- Returns the sign of a number [-1,0,1]
function GetSign(nVal)
  return (nVal / math.abs(nVal))
end

-- Gets the date according to the specified format
function GetDate(vD, fD)
  return os.date(fD or FORMAT_DATE, vD)
end

-- Gets the time according to the specified format
function GetTime(vT, fT)
  return os.date(fT or FORMAT_TIME, vT)
end

-- Gets the date and time according to the specified format
function GetDateTime(vS, fS)
  return os.date(fS or FORMAT_DTTM, vS)
end

function TimeTic(sN, bC)
  local sNa, tTm, tLc = MISS_NOAV, TIME_BENCH, LOG_CONFIG
  tTm.Nam, tTm.Now = tostring(sN or sNa), (SysTime() * 1000)
  tTm.Bns, tTm.Cur, tTm.Con = tTm.Now, tTm.Now, tobool(bC)
  Log(tTm.Ftc:format(tTm.Nam, tTm.Now), tTm.Con)
end

function TimeLap(sN)
  local sNa, tTm, tLc = MISS_NOAV, TIME_BENCH, LOG_CONFIG
  tTm.Nsn, tTm.Now = tostring(sN or sNa), (SysTime() * 1000)
  tTm.Lpc, tTm.Lps = (tTm.Now - tTm.Cur), (tTm.Now - tTm.Bns); tTm.Cur = tTm.Now
  Log(tTm.Flp:format(tTm.Nam, tTm.Nsn, tTm.Bns, tTm.Cur, tTm.Lps, tTm.Lpc), tTm.Con)
end

-- Uses a custom model check to remove the pre-caching overhead
libModel.Skip = {} -- General disabled models for spawning
libModel.Skip[""] = true -- Empty string
libModel.Skip["models/error.mdl"] = true
libModel.File = {} -- When the file is available
libModel.Deep = {} -- When the model is spawned
function IsModel(sModel, bDeep)
  if(not IsHere(sModel)) then
    LogInstance("Missing "..GetReport(sModel)); return false end
  if(not isstring(sModel)) then
    LogInstance("Mismatch "..GetReport(sModel)); return false end
  if(libModel.Skip[sModel]) then
    LogInstance("Skipped "..GetReport(sModel)); return false end
  local vDeep = libModel.Deep[sModel] -- Read model validation status
  if(SERVER and bDeep and IsHere(vDeep)) then return vDeep end -- Will spawn
  local vFile = libModel.File[sModel] -- File current status
  if(IsHere(vFile)) then -- File validation status is present
    if(not vFile) then -- File is validated as invalid path
      LogInstance("Invalid file "..GetReport(sModel)); return vFile end
  else  -- File validation status update. Status is missing. Calculate.
    vFile = false; libModel.File[sModel] = vFile -- Assume being invalid
    if(IsUselessModel(sModel)) then --Check model being Aqua from Konosuba
      LogInstance("File useless "..GetReport(sModel)); return vFile end
    if(not file.Exists(sModel, "GAME")) then -- Check model being a unicorn
      LogInstance("File missing "..GetReport(sModel)); return vFile end
    vFile = true; libModel.File[sModel] = vFile -- The file validated
    LogInstance("File >> "..GetReport(vDeep, vFile, sModel))
  end -- At this point the file path is valid. Have to validate the model
  if(CLIENT or not bDeep) then return vFile end -- File is validated
  util.PrecacheModel(sModel); vDeep = util.IsValidModel(sModel)
  libModel.Deep[sModel] = vDeep -- Store deep validation
  LogInstance("Deep >> "..GetReport(vDeep, vFile, sModel))
  return vDeep -- Gonna spawn on the server. Must validate.
end

--[[
 * Maps enums names to their values and back
 * sT > Enum set to use [value to name]. Disable for using [name to value]
 * vI > Key to search for in the set to map the value
 Returns: The mapped value
]]
function GetEnumMap(sT, vI)
  local sT = tostring(sT or OPSYM_DISABLE)
  local tE = TABLE_MAPENUM[sT]
  if(not tE) then return nil end
  if(IsDisable(sT)) then return tE[vI] else
    local sE = tE[tostring(vI)]
    if(not sE) then return nil end
    return tE.Fme:format(sT, sE)
  end
end

-- Strips a string from quotes
function GetStrip(vV, vQ)
  local sV = tostring(vV or ""):Trim()
  local sQ = tostring(vQ or "\""):sub(1,1)
  if(sV:sub( 1, 1) == sQ) then sV = sV:sub(2,-1) end
  if(sV:sub(-1,-1) == sQ) then sV = sV:sub(1,-2) end
  return sV:Trim()
end

function GetSnap(nV, aV)
  local aV = tonumber(aV)
  if(not aV) then return nV end
  local mV = math.abs(aV)
  local cV = math.Round(nV / mV) * mV
  if(aV > 0 and cV > nV) then return cV end
  if(aV > 0 and cV < nV) then return (cV + mV) end
  if(aV < 0 and cV > nV) then return (cV - mV) end
  if(aV < 0 and cV < nV) then return cV end
  return (nV + aV)
end

function GetGrid(nV, aV)
  local aV = tonumber(aV)
  if(not aV) then return nV end
  local nA = GetSnap(nV,  aV)
  local nB = GetSnap(nV, -aV)
  local vA = math.abs(nV - nA)
  local vB = math.abs(nV - nB)
  if(vA < vB and nV > 0) then
    return math.ceil(nA)
  elseif(vA < vB and nV < 0) then
    return math.floor(nA)
  elseif(vA > vB and nV > 0) then
    return math.floor(nB)
  elseif(vA > vB and nV < 0) then
    return math.ceil(nB)
  end; return nV
end

function GetOwner(oEnt)
  if(not (oEnt and oEnt:IsValid())) then return nil end
  local tSet, eOwn = oEnt.OnDieFunctions
  -- Use CPPI first when installed. If fails search down
  eOwn = ((CPPI and oEnt.CPPIGetOwner) and oEnt:CPPIGetOwner() or nil)
  if(IsPlayer(eOwn)) then return eOwn end
  -- Try the direct entity methods. Extract owner from functions
  eOwn = (oEnt.GetOwner and oEnt:GetOwner() or nil)
  if(IsPlayer(eOwn)) then return eOwn end
  eOwn = (oEnt.GetCreator and oEnt:GetCreator() or nil)
  if(IsPlayer(eOwn)) then return eOwn end
  -- Try various entity internal key values
  eOwn = oEnt.player; if(IsPlayer(eOwn)) then return eOwn end
  eOwn = oEnt.Owner; if(IsPlayer(eOwn)) then return eOwn end
  eOwn = oEnt.owner; if(IsPlayer(eOwn)) then return eOwn end
  if(tSet) then -- Duplicator the functions are registered
    tSet = tSet.GetCountUpdate; eOwn = (tSet.Args and tSet.Args[1] or nil)
    if(IsPlayer(eOwn)) then return eOwn end
    tSet = tSet.undo1; eOwn = (tSet.Args and tSet.Args[1] or nil)
    if(IsPlayer(eOwn)) then return eOwn end
  end; return eOwn -- No owner is found. Nothing is returned
end

function GetIdentity(vIn, sMo)
  local nD = tonumber(vIn)
  local sI, sM = MISS_NOID, MISS_NOMD
  if(nD) then
    local nF = math.floor(nD)
    local vE = Entity(nF)
    if(vE and vE:IsValid()) then
      sI = tostring(vE:EntIndex())
      sM = string.GetFileFromFilename(vE:GetModel())
    else -- Entity is invalid but number is valid
      sI, sM = tostring(nF or sI), tostring(sMo or sM)
    end -- String assumes second argument is model
  elseif(isstring(vIn)) then
    sI, sM = tostring(vIn or sI), tostring(sMo or sM)
  elseif(vIn and vIn:IsValid()) then
    sI = tostring(vIn:EntIndex())
    sM = string.GetFileFromFilename(vIn:GetModel())
  else -- By default default to missing
    sI, sM = tostring(vIn or sI), tostring(sMo or sM)
  end; return PATTEM_NOPIECE:format(sI, sM)
end

------------------ LOGS ------------------------
--[[
  sMsg > Message being displayed
  bCon > Force output in the console
]]
function Log(vMsg, bCon)
  local tLoc = LOG_CONFIG
  if(not (tLoc and tLoc.Max > 0)) then return end
  tLoc.Cur = ((tLoc.Cur >= tLoc.Max) and 1 or (tLoc.Cur + 1))
  local sInst = (SERVER and "SERVER" or (CLIENT and "CLIENT" or "NOINST"))
  local sMoDB, sToMD = MODE_DATABASE, TOOLNAME_NU
  local sMsg = tLoc.Fmt:format(tLoc.Cur, GetDateTime(), sMoDB, sInst, sToMD, tostring(vMsg))
  if(tLoc.Brs > 0 and not bCon) then -- We still have burst rate rows
    local tTbr, sLn = tLoc.Tbr, ("\n") -- Index burst table and new line
    tTbr.Size = ((tonumber(tTbr.Size) or 0) + 1) --Read current size
    table.insert(tTbr, sMsg) -- Write to the table. Dump the table in the file
    if(tTbr.Size >= tLoc.Brs) then -- Pending lines count equal to burst rate
      local fLog = file.Open(tLoc.Nam, "ab", "DATA"); if(not fLog) then
        ErrorNoHalt("Open fail "..GetReport(tLoc.Brs, tLoc.Nam)); return end
      for iL = 1, tTbr.Size do fLog:Write(GetConcat(tTbr[iL],sLn)) end
      fLog:Flush(); fLog:Close(); table.Empty(tTbr); tTbr.Size = 0
    end -- Burst mode is not activated. Open the file for every line
  else -- The current has values 1..nMaxLogs(0)
    print(sMsg) -- Write the log in the console
  end
end

--[[
  sMsg > Message being displayed
  sKey > SKIP / ONLY
  Return: setting exist, message found
]]
function IsLogHere(sMsg, sKey)
  local sKey = tostring(sKey or "")
  if(IsBlank(sKey)) then return nil end
  local sMsg = tostring(sMsg or "")
  local tLog = MENV["LOG_"..sKey]
  if(istable(tLog) and tLog[1]) then
    for iL = 1, tLog.Size do
      local sM = tostring(tLog[iL])
      local nS = sMsg:find(sM)
      if(nS) then return true, true end
    end; return true, false
  else return false, false end
end

function LogSource(tInfo, tLoc)
  local sN, sX = tInfo.name, MISS_NOID
  if(sN and not tLoc.Dbg) then return sN end
  local iD, iC = tostring(tInfo.linedefined or sX), tostring(tInfo.currentline or sX)
  local sS = (tInfo.source and string.GetFileFromFilename(tInfo.source) or sX)
  return tLoc.Fdg:format(iD, sS, iC)
end

--[[
  vMsg > Message being displayed
  vSrc > Name of the sub-routine call (string) or parameter stack (table)
  bCon > Force output in console flag
  iDbg > Debug table override depth
  tDbg > Debug table override
  bNso > Force disable skip and only
]]
function LogInstance(vMsg, vSrc, bCon, iDbg, tDbg, bNso)
  local tLoc = LOG_CONFIG
  if(not (tLoc and tLoc.Max > 0)) then return end
  local vSrc, bCon, iDbg, tDbg, bNso = vSrc, bCon, iDbg, tDbg, bNso
  if(vSrc and istable(vSrc)) then -- Receive the stack as table
    vSrc, bCon, iDbg, tDbg, bNso = unpack(vSrc) end -- Source is table
  iDbg = math.floor(tonumber(iDbg) or 0); iDbg = ((iDbg > 0) and iDbg or nil)
  local tInfo = (iDbg and debug.getinfo(iDbg) or nil) -- Pass stack index
        tInfo = (tInfo or (tDbg and tDbg or nil))     -- Override debug information
        tInfo = (tInfo or debug.getinfo(2))           -- Default value
  local sFunc = LogSource(tInfo, tLoc)
  local sSrc, bF, bL = tostring(vSrc or ""), nil, nil
  if(IsExact(sSrc)) then sSrc = sSrc:sub(2,-1); sFunc = "" else
    if(not IsBlank(sSrc)) then sSrc = sSrc.."." end end
  local sData = GetConcat(sSrc, sFunc, ": ", vMsg)
  if(not tobool(bNso)) then -- Do not calculate skip/only when disabled
    bF, bL = IsLogHere(sData, "SKIP"); if(bF and bL) then return end
    bF, bL = IsLogHere(sData, "ONLY"); if(bF and not bL) then return end
  end; Log(sData, bCon)
end

function LogCeption(tT,sS,tP)
  local tLoc = LOG_CONFIG
  if(not (tLoc and tLoc.Max > 0)) then return end
  local sS, sQ, tFrc = tostring(sS or "Data"), "\"", tLoc.Frc
  if(not istable(tT)) then
    LogInstance(tFrc.VV:format(type(tT),sS,tostring(tT)),tP); return
  end; LogInstance(tFrc.EM:format(sS),tP)
  if(not IsHere(next(tT))) then return end
  local tK = table.GetKeys(tT); table.sort(tK, VCOMPARE_STYP)
  for iK = 1, #tK do --Number key is different than string key
    local cK = tK[iK] -- Retrieve the ordered key from the set
    local cV = tT[cK] -- Index the table value being extracted
    local sK = (isstring(cK) and GetConcat(sQ,cK,sQ) or tostring(cK))
    local sF = tFrc.KV:format(sS,tostring(sK))
    if(not istable(cV)) then -- Not a table so convert and display
      local sV = (isstring(cV) and GetConcat(sQ,cV,sQ) or tostring(cV))
      LogInstance(tFrc.EQ:format(sF,sV),tP)
    else -- Check if a value is equal to source table
      if(cV == tT) then LogInstance(tFrc.EQ:format(sF,sS),tP)
      else LogCeption(cV,sF,tP) end
    end
  end
end

function LogTable(tT, sS, vSrc, bCon, iDbg, tDbg)
  local vSrc, bCon, iDbg, tDbg = vSrc, bCon, iDbg, tDbg
  if(vSrc and istable(vSrc)) then -- Receive the stack as table
    vSrc, bCon, iDbg, tDbg = unpack(vSrc) end
  local bNso = (tT == LOG_SKIP or tT == LOG_ONLY)
  local tP = {vSrc, bCon, iDbg, tDbg, bNso} -- Normalize parameters
  tP[1], tP[2] = tostring(vSrc or ""), tobool(bCon)
  tP[3], tP[4] = (nil), debug.getinfo(2); LogCeption(tT,sS,tP)
end

------------- VALUE ---------------

--[[
 * Applies border if exists to the input value
 * according to the given border name. Basically
 * custom version of a clamp with vararg border limits
]]
function BorderValue(nsVal, vKey)
  if(not IsHere(vKey)) then return nsVal end
  if(not (isstring(nsVal) or isnumber(nsVal))) then
    LogInstance("Value not comparable "..GetReport(nsVal)); return nsVal end
  local tB = TABLE_BORDERS[vKey]; if(not IsHere(tB)) then
    LogInstance("Missing "..GetReport(vKey)); return nsVal end
  if(tB[1] and nsVal < tB[1]) then return tB[1] end
  if(tB[2] and nsVal > tB[2]) then return tB[2] end
  return nsVal
end

function SetBorder(vKey, vLow, vHig)
  if(not IsHere(vKey)) then
    LogInstance("Key missing"); return false end
  local tB = TABLE_BORDERS; if(not IsHere(tB)) then
    LogInstance("List missing"); return false end
  local tU = tB[vKey]; if(IsHere(tU)) then
    LogInstance("Exists "..GetReport(vKey, tU[1], tU[2]))
  end; tB[vKey] = {vLow, vHig} -- Write the border in the list
  LogInstance("Apply "..GetReport(vKey, vLow, vHig)); return true
end

function GetBorder(vKey)
  if(not IsHere(vKey)) then
    LogInstance("Key missing"); return nil end
  local tB = TABLE_BORDERS; if(not IsHere(tB)) then
    LogInstance("List missing"); return nil end
  local tU = tB[vKey]; if(not IsHere(tU)) then
    LogInstance("Entry missing "..GetReport(vKey)); return nil end
  return unpack(tU)
end

--[[
 * Used for scaling distant circles for player perspective
 * oPly > Player the radius is scaled for
 * vPos > Position of the distance scale
 * nMul > Radius scale resize multiplier
]]
function GetViewRadius(oPly, vPos, nMul)
  local nM = 5000 * (GOLDEN_RATIO - 1)
  local nS = math.Clamp(tonumber(nMul or 1), 0, 1000)
  local nD = oPly:GetPos():Distance(vPos)
  return nS * math.Clamp(nM / nD, 0, 5000)
end

--[[
 * Formats a given string to icon image path
 *  vKey > Key to retrieve/store the icon for
 *  vV   > Icon base image being stored
 * Returns line contents and reaching EOF flag
 *  sIco > The consolidated icon image path
]]
function ToIcon(vKey, vV)
  if(SERVER) then return nil end
  local tIcon = TABLE_SKILLICON; if(not IsHere(vKey)) then
    LogInstance("Invalid "..GetReport(vKey)); return nil end
  if(IsHere(vV)) then tIcon[vKey] = tostring(vV) end
  local sIcon = tIcon[vKey]; if(not IsHere(sIcon)) then
    LogInstance("Missing "..GetReport(vKey)); return nil end
  return FORM_ICONS:format(tostring(sIcon))
end

--[[
 * Registers the workshop ID for the given addon name
 * sType > The addon name to register ID for
 *   sID > Workshop ID being registered to the addon
 * Returns line contents and reaching EOF flag
 *   sWP > The stored workshop ID based on the prefix
]]
function WorkshopID(sType, sID)
  if(SERVER) then return nil end
  local tID = TABLE_WSIDADDON; if(not isstring(sType)) then
    LogInstance("Invalid "..GetReport(sType)); return nil end
  local sType = GetTypeNormal(sType) -- Trim extra and border spaces
  local sPref = GetTypePrefix(sType) -- Convert the type to a prefix
  local sWP = tID.Data[sPref] -- Read the value under the key
  if(not sID) then return sWP end -- Return the WSID under the prefix
  -- Workshop ID is provided as second argument. Try to store it
  local sW = tostring(sID or ""):Trim() -- Convert argument
  local nS, nE = sW:find(tID.ID) -- Check ID containing digits
  if(not (nS and nE)) then -- The number does not meet the format
    LogInstance("Mismatch "..GetReport(sType, sPref, sWP, sID)); return sWP end
  if(sWP) then -- The WSID key already exists in the database so cancel storage
    LogInstance("Exists "..GetReport(sType, sPref, sWP, sID)); return sWP end
  local sWP = sW:sub(nS, nE) -- One is not present and contain only digits
  tID.Data[sPref] = sWP -- Index by prefix and store the WSID
  tID.Type[sPref] = sType; return sWP -- Store the original type
end

--[[
 * Used to register multiple track types for single addon
 * Addon units are registered based on where and what is called
 * Can also be used to translate one type to another (nT == 1)
 * sType > The addon name that contains multiple track types
 * [...] > The internal track types being registered
]]
function ComponentType(sType, ...)
  local tU = TABLE_COMPONENTS.Data
  local lU = TABLE_COMPONENTS.Type
  local nT = select("#", ...)
  local sU = GetTypeNormal(sType)
  local tA = tU[sU] -- Index the component array
  if(not tA) then tA = {}; tU[sU] = tA end
  local nA = #tA -- Current data length
  if(nT <= 0) then -- No components specified
    return sU, tA, nA -- Return type info
  end -- There are multiple type components
  for iT = 1, nT do -- Process the parameters
    local vT = select(iT, ...) -- Read params
    local sT = GetTypeNormal(vT) -- Normal
    if(sT ~= sU) then -- Do not register itself
      if(not tA[sT]) then -- Does not exist
        table.insert(tA, sT) -- Store it
        lU[sT] = sU
        nA = nA + 1 -- Increment current size
        tA[sT] = nA -- Reverse indexed
      else LogInstance("Exists "..GetReport(sU, iT, sT)) end
    else LogInstance("Origin "..GetReport(sU, iT)) end
  end; return sU, tA, nA
end

function ComponentTypeID(sType)
  local tU = TABLE_COMPONENTS.Data
  local lU = TABLE_COMPONENTS.Type
  local sT = GetStrip(sType)
  local sU = GetTypeNormal(sT)
  local sK, iT = lU[sU], 0
  if(sK) then iT = tU[sK][sU] end
  return iT
end

function IsFlag(vKey, vVal)
  local tFlag = TABLE_FLAGS
  if(not IsHere(tFlag)) then LogInstance("Missing "..GetReport(tFlag)); return nil end
  if(not IsHere(vKey)) then LogInstance("Invalid "..GetReport(vKey)); return nil end
  if(IsHere(vVal)) then tFlag[vKey] = tobool(vVal) end
  local bFlag = tFlag[vKey]; if(not IsHere(bFlag)) then
    LogInstance("Missing "..GetReport(vKey)); return nil end
  return tFlag[vKey] -- Return the flag status
end

----------------- INITAIALIZATION -----------------

function SetLogControl(nLines, nBurs)
  local tLoc = LOG_CONFIG
        tLoc.Max = (tonumber(nLines) or 0); tLoc.Cur = 0
        tLoc.Max = math.floor((tLoc.Max > 0) and tLoc.Max or 0)
        tLoc.Fmt = GetConcat("%", (tostring(tLoc.Max)):len(), "d [%s][%s][%s][%s] %s")
        tLoc.Brs = (tonumber(nBurs) or 0); tLoc.Tbr.Size = 0
  LogInstance(GetConcat("(", tLoc.Max, ",",tLoc.Brs, ")"))
end

function SettingsLogs(sHash)
  local sKey = tostring(sHash or ""):upper():Trim()
  if(not (sKey == "SKIP" or sKey == "ONLY")) then
    LogInstance("Invalid "..GetReport(sKey)); return false end
  local tLogs, lbNam = MENV["LOG_"..sKey], NAME_LIBRARY
  if(not tLogs) then LogInstance("Missing "..GetReport(sKey)); return false end
  table.Empty(tLogs); tLogs.Size = 0 -- Initialize the valid log type
  local fName = GetLibraryPath(DIRPATH_SET, GetConcat(lbNam, "_sl", sKey:lower()))
  if(not file.Exists(fName, "DATA")) then
    LogInstance("Discard "..GetReport(sKey, fName)); return false end
  local sFunc = debug.getinfo(1).name
  local S = GetReader(GetConcat(sKey,".",sFunc))
  if(S:Open(fName):IsDeny()) then return false end
  local sRow = S:GetLine()
  while(not S:IsDone()) do
    sRow = sRow:Trim() -- The whole row is one pattern. Remove the new line
    if(not (IsBlank(sRow) or IsDisable(sRow))) then
      tLogs.Size = tLogs.Size + 1
      table.insert(tLogs, sRow)
    end; sRow = S:GetLine()
  end; if(S:Finish():IsDeny()) then return false end
  LogInstance("Success "..GetReport(sKey, fName)); return true
end

function InitBase(sName, sPurp)
  if(not isstring(sName)) then
    LogInstance("Name not string "..GetReport(sName), true); return false end
  if(not isstring(sPurp)) then
    LogInstance("Purpose not string "..GetReport(sPurp), true); return false end
  if(IsBlank(sName) or tonumber(sName:sub(1,1))) then
    LogInstance("Name invalid "..GetReport(sName), true); return false end
  if(IsBlank(sPurp) or tonumber(sPurp:sub(1,1))) then
    LogInstance("Purpose invalid "..GetReport(sPurp), true); return false end
  TIME_INIT = CurTime()
  DELAY_ACTION = 0.01
  DELAY_REMOVE = 0.2
  MAX_ROTATION = 360
  ANG_ZERO = Angle()
  VEC_ZERO = Vector()
  ANG_REV = Angle(0,180,0)
  VEC_FW = Vector(1, 0, 0)
  VEC_RG = Vector(0,-1, 1)
  VEC_UP = Vector(0, 0, 1)
  VEC_DW = Vector(0, 0,-1)
  TOKEN_COMMENT = {"--", "--[[", "]]"}
  OPSYM_DISABLE = "#"
  OPSYM_DIVIDER = "_"
  OPSYM_DELIMIT = "\t"
  OPSYM_VERTDIV = "|"
  OPSYM_REVISION = "@"
  OPSYM_DIRECTORY = "/"
  OPSYM_SEPARATOR = ","
  OPSYM_ENTPOSANG = "!"
  EPSILON_ZERO = 1e-5
  CURVE_MARGIN = 15
  CURVE_NODEMR = 0.1
  COLOR_CLAMP = {0, 255}
  GOLDEN_RATIO = 1.61803398875
  FULL_SLOPEDG = 45
  FORMAT_DATE = "%y-%m-%d"
  FORMAT_TIME = "%H:%M:%S"
  FORMAT_DTTM = "%y-%m-%d %H:%M:%S"
  NAME_INIT = sName:lower()
  NAME_PERP = sPurp:lower()
  NAME_LIBSUFX = "asmlib"
  UNDO_PERFIX = NAME_INIT:gsub("^%l", string.upper)..": "
  NAME_LIBRARY = NAME_INIT..NAME_LIBSUFX
  TOOLNAME_NL = (NAME_INIT..NAME_PERP):lower()
  TOOLNAME_NU = (NAME_INIT..NAME_PERP):upper()
  TOOLNAME_PL = TOOLNAME_NL..OPSYM_DIVIDER
  TOOLNAME_PU = TOOLNAME_NU..OPSYM_DIVIDER
  DIRPATH_BAS = TOOLNAME_NL..OPSYM_DIRECTORY
  DIRPATH_EXP = "exp"..OPSYM_DIRECTORY
  DIRPATH_DSV = "dsv"..OPSYM_DIRECTORY
  DIRPATH_SET = "set"..OPSYM_DIRECTORY
  TYPEN_SUBSTR = {
    N = {"%s+", " "},
    P = {"[^%w]", OPSYM_DIVIDER}
  }
  LOG_SKIP = {Size = 0}
  LOG_ONLY = {Size = 0}
  LOG_CONFIG = {
    Max = 0, -- Maximum allowed amount of logging lines
    Brs = 0, -- File I/O burst rate. Write that amount of lines
    Tbr = {}, -- Table to store burst rate log lines
    Cur = 0, -- Current logging line ID
    Fmt = "", -- Log message ID format. Log file name
    Fdg = "[%s]%s[%s]", -- Use function location if name is missing
    Dbg = false, -- Force stack trace debugging only
    Nam = DIRPATH_BAS..NAME_LIBRARY.."_log.txt",
    Frc = {KV = "%s[%s]", EQ = "%s = %s", VV = "{%s}[%s] = <%s>", EM = "%s = {}"}
  }
  TIME_BENCH = {
    Bns = 0,  -- Time at the start of the benchmark
    Now = 0,  -- Time place holder for `SysTime` value
    Cur = 0,  -- Time at the previous `Now` moment
    Lps = 0,  -- Lap time relative to Now
    Lpc = 0,  -- Lap time relative to Cur
    Con = false, -- Sent the benchmark logs in the console
    Nam = "", -- Benchmark name. begin a new benchmark
    Nsn = "", -- Snapshot name as a lap marker
    Ftc = "TIC[%s]: |%f|", -- Benchmark start format
    Flp = "LAP[%s][%s]: |%f|%f|%f|%f|"
  }
  MISS_NOMD = "X"      -- No model
  MISS_NOID = "N"      -- No ID selected
  MISS_NOAV = "N/A"    -- Not Available
  MISS_NOTP = "TYPE"   -- No track type
  MISS_NOBS = "0/0"    -- No Bodygroup skin
  MISS_NOSQL = "NULL"  -- No SQL value
  FORM_PROGRESS = "%5.2f%%"
  FORM_CONCMD = "%s \"%s\"\n"
  FORM_INTEGER = "[%d]"
  FORM_STRING = "[%s]"
  FORM_KEYSTMT = "%s(%s)"
  FORM_PREFIXFMT = "[%s-%s]%s"
  FORM_HEADEREXP = {
    Src = "# %s:(%s) %s [%s]\n",
    Tco = "# %s:(%s)\n",
    Das = "# Source:[%s]\n",
    Qry = "# Query(%d):[[%s]]\n",
    Cax = "# Categorize(%s): %s\n"
  }
  FORM_METHCALLS = "%s:%s(%s)"
  FORM_PREFIXDSV = "%s%s.txt"
  FORM_GITWIKI = "https://github.com/dvdvideo1234/TrackAssemblyTool/wiki/%s"
  FORM_SNAPSND = "physics/metal/metal_canister_impact_hard%d.wav"
  FORM_NTFGAME = "notification.AddLegacy(\"%s\", NOTIFY_%s, 6)"
  FORM_NTFPLAY = "surface.PlaySound(\"ambient/water/drip%d.wav\")"
  MODELNAM_FILE = "%.mdl"
  DBEXP_PREFGEN = "[generic]"..OPSYM_DIVIDER
  VCOMPARE_SPAN = function(u, v)
    if(u.T ~= v.T) then return u.T < v.T end
    local uC, vC = (u.C or {}), (v.C or {})
    for i = 1, math.max(#uC, #vC) do
      local uS, vS = uC[i], vC[i]
      if(uS ~= vS) then -- No category must fall behind
        if(not vS or vS == "") then return true end
        if(not uS or uS == "") then return false end
        return uS < vS
      end
    end
    if(u.N ~= v.N) then return u.N < v.N end
    if(u.M ~= v.M) then return u.M < v.M end
    return false end
  VCOMPARE_SDAT = function(u, v, c)
    for iD = 1, c.Size do
      local iR = c[iD]
      local uR, vR = u.Rec, v.Rec
      local uV, vV = uR[iR], vR[iR]
      if(uV ~= vV) then -- Nil is considered less
        if(not uV or uV == "") then return true end
        if(not vV or vV == "") then return false end
        return uV < vV
      end
    end; return false; end
  VCOMPARE_STYT = {["number"] = 1, ["string"] = 2}
  VCOMPARE_STYP = function(u, v)
    local cu, cv = type(u), type(v)
    local ou = VCOMPARE_STYT[cu]
    local ov = VCOMPARE_STYT[cv]
    if(ou and not ov) then return true end
    if(ov and not ou) then return false end
    if(not ou and not ov) then return true end
    if(cu == cv) then return u < v else return ou < ov end; end
  NAVIGATE_HERE = function(t, k) return t[k] end
  VCOMPARE_SKEY = function(u, v) return (u.Key < v.Key) end
  VCOMPARE_SREC = function(u, v) return (u.Rec < v.Rec) end
  MODELNAM_FUNC = function(x) return " "..x:sub(2,2):upper() end
  EMPTYSTR_BLNU = function(x) return (IsBlank(x) or IsNull(x)) end
  EMPTYSTR_BLDS = function(x) return (IsBlank(x) or IsDisable(x)) end
  EMPTYSTR_BNDX = function(x) return (IsBlank(x) or IsNull(x) or IsDisable(x)) end
  QUERY_STORE = {}
  TABLE_FLAGS = {}
  TABLE_BORDERS = {}
  TYPEMT_POA = {__type = "POA"}
  TYPEMT_QUEUE = {__type = "QUEUE" , __here = {}}
  TYPEMT_SCREEN = {__type = "SCREEN", __here = {}}
  TYPEMT_BEAUTY = {__type = "BEAUTY", __here = nil}
  TYPEMT_READER = {__type = "READER", __here = nil}
  TYPEMT_CONTAINER = {__type = "CONTAINER", __here = {}}
  ARRAY_BNDERRMOD = {"OFF", "LOG", "HINT", "GENERIC", "ERROR"}
  ARRAY_MODEDB = {"LUA", "SQL", ["LUA"] = true, ["SQL"] = true}
  ARRAY_MODETM = {"CQT", "OBJ", ["CQT"] = true, ["OBJ"] = true}
  TABLE_FREQUENTS = {}
  ENTITY_DEFCLASS = "prop_physics"
  KEY_DEFAULT = "(!@<#_$|%^|&>*)DEFKEY(*>&|^%|$_#<@!)"
  KEY_FLIPOVER = "FLIPOVER"
  CVAR_LIMITNAME = "asm"..NAME_INIT.."s"
  MODE_DATABASE = MISS_NOAV
  HASH_USER_PANEL = TOOLNAME_PU.."USER_PANEL"
  HASH_PROPERTY = {Name = "NAMES", Type = "TYPES"}
  TRACE_CLASS = {[ENTITY_DEFCLASS]=true}
  TRACE_DATA = { -- Used for general trace result storage
    length = 0, -- Will store the trace length when needed
    start  = Vector(),    -- Start position of the trace
    endpos = Vector(),    -- End position of the trace
    mask   = GENV . MASK_SOLID,  -- Mask telling it what to hit
    filter = function(oEnt) -- Valid but not the main entity, world or TRACE_FILTER
      if(oEnt and oEnt:IsValid() and oEnt ~= TRACE_FILTER and
        TRACE_CLASS[oEnt:GetClass()]) then return true end end
  }
  PATTEM_NOPIECE = GetConcat("%s", OPSYM_REVISION, "%s")
  PATTEM_EXDSVHED = {
    Sym = OPSYM_REVISION,
    Fmt = table.concat({"(%s","%s","%s)"}, OPSYM_REVISION),
    Hdr = "^#.*DSV.*%(.+%)", Par = "%(.+%)"
  }
  HOVER_TRIGGER = {}
  TABLE_COMPONENTS = {Data = {}, Type = {}}
  TABLE_MAPENUM = {
    ["MOVETYPE"] = { Fme = "%s_%s", Fmt = "%-19s",
      [tostring(GENV . MOVETYPE_NONE      )] = "NONE",
      [tostring(GENV . MOVETYPE_ISOMETRIC )] = "ISOMETRIC",
      [tostring(GENV . MOVETYPE_WALK      )] = "WALK",
      [tostring(GENV . MOVETYPE_STEP      )] = "STEP",
      [tostring(GENV . MOVETYPE_FLY       )] = "FLY",
      [tostring(GENV . MOVETYPE_FLYGRAVITY)] = "FLYGRAVITY",
      [tostring(GENV . MOVETYPE_VPHYSICS  )] = "VPHYSICS",
      [tostring(GENV . MOVETYPE_PUSH      )] = "PUSH",
      [tostring(GENV . MOVETYPE_NOCLIP    )] = "NOCLIP",
      [tostring(GENV . MOVETYPE_LADDER    )] = "LADDER",
      [tostring(GENV . MOVETYPE_OBSERVER  )] = "OBSERVER",
      [tostring(GENV . MOVETYPE_CUSTOM    )] = "CUSTOM"
    },
    ["SOLID"] = { Fme = "%s_%s", Fmt = "%-14s",
      [tostring(GENV . SOLID_NONE    )] = "NONE",
      [tostring(GENV . SOLID_BSP     )] = "BSP",
      [tostring(GENV . SOLID_BBOX    )] = "BBOX",
      [tostring(GENV . SOLID_OBB     )] = "OBB",
      [tostring(GENV . SOLID_OBB_YAW )] = "OBB_YAW",
      [tostring(GENV . SOLID_CUSTOM  )] = "CUSTOM",
      [tostring(GENV . SOLID_VPHYSICS)] = "VPHYSICS"
    },
    ["#"] = {
      ["MOVETYPE_NONE"      ] = GENV . MOVETYPE_NONE,
      ["MOVETYPE_ISOMETRIC" ] = GENV . MOVETYPE_ISOMETRIC,
      ["MOVETYPE_WALK"      ] = GENV . MOVETYPE_WALK,
      ["MOVETYPE_STEP"      ] = GENV . MOVETYPE_STEP,
      ["MOVETYPE_FLY"       ] = GENV . MOVETYPE_FLY,
      ["MOVETYPE_FLYGRAVITY"] = GENV . MOVETYPE_FLYGRAVITY,
      ["MOVETYPE_VPHYSICS"  ] = GENV . MOVETYPE_VPHYSICS,
      ["MOVETYPE_PUSH"      ] = GENV . MOVETYPE_PUSH,
      ["MOVETYPE_NOCLIP"    ] = GENV . MOVETYPE_NOCLIP,
      ["MOVETYPE_LADDER"    ] = GENV . MOVETYPE_LADDER,
      ["MOVETYPE_OBSERVER"  ] = GENV . MOVETYPE_OBSERVER,
      ["MOVETYPE_CUSTOM"    ] = GENV . MOVETYPE_CUSTOM,
      ["SOLID_NONE"         ] = GENV . SOLID_NONE,
      ["SOLID_BSP"          ] = GENV . SOLID_BSP,
      ["SOLID_BBOX"         ] = GENV . SOLID_BBOX,
      ["SOLID_OBB"          ] = GENV . SOLID_OBB,
      ["SOLID_OBB_YAW"      ] = GENV . SOLID_OBB_YAW,
      ["SOLID_CUSTOM"       ] = GENV . SOLID_CUSTOM,
      ["SOLID_VPHYSICS"     ] = GENV . SOLID_VPHYSICS
    }
  }
  if(CLIENT) then
    PATTEM_EXCATHED = {
      Sym = OPSYM_REVISION,
      Fmt = table.concat({"(%s","%d)"}, OPSYM_REVISION),
      Hdr = "^#.*Category.*%(.+%)", Par = "%(.+%)"
    }
    PATTEX_SQLTRG = "if(gsModeDB == \"SQL\") then sql.%s() end\n"
    PATTEX_AUTORUN = {
      Suf = "run", Exp = "z_autorun_[%s]",
      Var = "%s*local%s+myAddon.*%s*=%s*",
      Typ = "%s*local%s+myType.*%s*=%s*",
      Cax = "%s*local%s+myCategory.*%s*=%s*",
      Tar = "%s*local%s+my[A-Z][a-z]+%s*=%s*{",
      Con = " * Configuration: [%s]\n",
      Inf = " * Generator: [%s] on [%s] by [%s]\n",
      Wrs = GetConcat("%s*",NAME_LIBSUFX,"%.WorkshopID%s*")
    }
    PATTEX_AUTOSET = {
      Suf = "set", Exp = "z_autoset_[%s]",
      Var = "%s*local%s+myAddon.*%s*=%s*",
      Typ = "%s*local%s+myType.*%s*=%s*",
      Tas = "%s*if%(not file%.Exists%(myPath%.",
      Con = " * Configuration: [%s]\n",
      Inf = " * Generator: [%s] on [%s] by [%s]\n",
      Wrs = GetConcat("%s*",NAME_LIBSUFX,"%.WorkshopID%s*"),
      Fmk = GetConcat("local %s = ", NAME_LIBSUFX, ".GetBuilderNick(\"%s\")")
    }
    TABLE_IHEADER = {name = "", stage = 0, op = 0, icon = "", icon2 = ""}
    TABLE_TOOLINF = {
      {name = "workmode"} ,
      {name = "info"      , icon = "gui/info"   },
      {name = "left"      , icon = "gui/lmb.png"},
      {name = "right"     , icon = "gui/rmb.png"},
      {name = "right_use" , icon = "gui/rmb.png" , icon2 = "gui/e.png"},
      {name = "reload"    , icon = "gui/r.png"  }
    }
    TOOL_DEFMODE = "gmod_tool"
    FORM_DRAWDBG = "%s{%s}: %s > %s"
    FORM_DRWSPKY = "%+6s"
    FORM_ICONS = "icon16/%s.png"
    FORM_URLADDON = "https://steamcommunity.com/sharedfiles/filedetails/?id=%s"
    TABLE_SKILLICON = {}
    TABLE_WSIDADDON = {ID = "^%d+$", Data = {}, Type = {}}
    ARRAY_GHOST = {Size=0, Slot=MISS_NOMD}
    TABLE_CATEGORIES = {}
    CLIPBOARD_TEXT = ""
    FMNODE_PATH = "%s>%s"
  end; LogInstance("Success"); return true
end

------------- COLOR ---------------

function ToColor(nC)
  local nC, tC = (tonumber(nC) or 0), COLOR_CLAMP
  return math.floor(math.Clamp(nC, tC[1], tC[2]))
end

function GetColor(xR, xG, xB, xA)
  local nR, nG = ToColor(xR), ToColor(xG)
  local nB, nA = ToColor(xB), ToColor(xA)
  return Color(nR, nG, nB, nA)
end

function UpdateColor(oEnt, sVar, sCol, bSet)
  if(IsOther(oEnt)) then return nil end
  local cPal = GetContainer("COLORS_LIST")
  local sPrf = TOOLNAME_PL..sVar
  if(IsHere(bSet)) then
    if(bSet) then
      oEnt:SetRenderMode(GENV . RENDERMODE_TRANSALPHA)
      oEnt:SetColor(cPal:Select(sCol))
      oEnt:SetNWBool(sPrf, true)
    else
      oEnt:SetRenderMode(GENV . RENDERMODE_TRANSALPHA)
      oEnt:SetColor(cPal:Select("w"))
      oEnt:SetNWBool(sPrf, false)
    end
  else
    local bNow = oEnt:GetNWBool(sPrf, false)
    if(bNow) then
      oEnt:SetRenderMode(GENV . RENDERMODE_TRANSALPHA)
      oEnt:SetColor(cPal:Select(sCol))
    end
  end
end

------------- ANGLE ---------------

function SnapAngle(aBase, nvDec)
  if(not aBase) then LogInstance("Base invalid"); return nil end
  local R, D = MAX_ROTATION, (tonumber(nvDec) or 0)
  if(D <= 0 or D >= R) then return aBase end
  aBase:SnapTo("pitch", D):SnapTo("yaw", D):SnapTo("roll", D)
  return aBase
end

function GridAngle(aBase, nvDec)
  if(not aBase) then LogInstance("Base invalid"); return nil end
  local D = tonumber(nvDec or 0); if(D == 0) then return aBase end
  local P, Y, R = aBase:Unpack()
  if(P == 0 and R == 0 and D > 0) then Y = GetGrid(Y, D) end
  aBase:SetUnpacked(P, Y, R) return aBase
end

------------- VECTOR ---------------

function BasisVector(vBase, aUnit)
  if(not vBase) then LogInstance("Base invalid"); return nil end
  if(not aUnit) then LogInstance("Unit invalid"); return nil end
  local X = vBase:Dot(aUnit:Forward())
  local Y = vBase:Dot(aUnit:Right())
  local Z = vBase:Dot(aUnit:Up())
  vBase:SetUnpacked(X, Y, Z); return vBase
end

-------------- 2DVECTOR ----------------

function NewXY(nX, nY)
  return {x=(tonumber(nX) or 0), y=(tonumber(nY) or 0)}
end

function SetXY(xyR, vA, vB) local xA, yA
  if(not xyR) then LogInstance("Base R invalid"); return nil end
  if(not vA ) then LogInstance("Base A invalid"); return nil end
  if(vB) then xA, yA = (tonumber(vA) or 0), (tonumber(vB) or 0)
  else xA, yA = (tonumber(vA.x) or 0), (tonumber(vA.y) or 0) end
  xyR.x, xyR.y = xA, yA; return xyR
end

function NegXY(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  xyR.x, xyR.y = -xyR.x, -xyR.y; return xyR
end

function NegX(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  xyR.x = -xyR.x; return xyR
end

function NegY(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  xyR.y = -xyR.y; return xyR
end

function MulXY(xyR, vM)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  local nM = (tonumber(vM) or 0)
  xyR.x, xyR.y = (xyR.x * nM), (xyR.y * nM); return xyR
end

function DivXY(xyR, vM)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  local nM = (tonumber(vM) or 0)
  xyR.x, xyR.y = (xyR.x / nM), (xyR.y / nM); return xyR
end

function AddXY(xyR, xyA, xyB)
  if(not xyR) then LogInstance("Base R invalid"); return nil end
  if(not xyA) then LogInstance("Base A invalid"); return nil end
  if(not xyB) then LogInstance("Base B invalid"); return nil end
  local xA, yA = (tonumber(xyA.x) or 0), (tonumber(xyA.y) or 0)
  local xB, yB = (tonumber(xyB.x) or 0), (tonumber(xyB.y) or 0)
  xyR.x, xyR.y = (xA + xB), (yA + yB); return xyR
end

function SubXY(xyR, xyA, xyB)
  if(not xyR) then LogInstance("Base R invalid"); return nil end
  if(not xyA) then LogInstance("Base A invalid"); return nil end
  if(not xyB) then LogInstance("Base B invalid"); return nil end
  local xA, yA = (tonumber(xyA.x) or 0), (tonumber(xyA.y) or 0)
  local xB, yB = (tonumber(xyB.x) or 0), (tonumber(xyB.y) or 0)
  xyR.x, xyR.y = (xA - xB), (yA - yB); return xyR
end

function LenXY(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  local xA, yA = (tonumber(xyR.x) or 0), (tonumber(xyR.y) or 0)
  return math.sqrt(xA * xA + yA * yA)
end

function ExpXY(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  return (tonumber(xyR.x) or 0), (tonumber(xyR.y) or 0)
end

function UnitXY(xyR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  local nL = LenXY(xyR); if(nL == nL ) then
    LogInstance("Length A invalid"); return nil end
  xyR.xm, xyR.y = (tonumber(xyR.x) / nL), (tonumber(xyR.y) / nL)
  return xyR -- Return scaled unit vector
end

function MidXY(xyR, xyA, xyB)
  if(not xyR) then LogInstance("Base R invalid"); return nil end
  if(not xyA) then LogInstance("Base A invalid"); return nil end
  if(not xyB) then LogInstance("Base B invalid"); return nil end
  local xA, yA = (tonumber(xyA.x) or 0), (tonumber(xyA.y) or 0)
  local xB, yB = (tonumber(xyB.x) or 0), (tonumber(xyB.y) or 0)
  xyR.x, xyR.y = ((xA + xB) / 2), ((yA + yB) / 2); return xyR
end

function RotateXY(xyR, nR)
  if(not xyR) then LogInstance("Base invalid"); return nil end
  local nA = (tonumber(nR) or 0)
  if(nA == 0) then return xyR end
  local nX = (tonumber(xyR.x) or 0)
  local nY = (tonumber(xyR.y) or 0)
  local nS, nC = math.sin(nA), math.cos(nA)
  xyR.x = (nX * nC - nY * nS)
  xyR.y = (nX * nS + nY * nC); return xyR
end

----------------- OOP ------------------

-- https://github.com/GitSparTV/cavefight/blob/master/gamemodes/cavefight/gamemode/init.lua#L115
function GetQueue(sKey)
  local mHash = TYPEMT_QUEUE.__here
  local mKey = tostring(sKey or "QUEUE")
  local oQue = mHash[mKey]
  if(oQue) then return oQue end
   -- Allocate closure variables
  local self, mBusy, mS, mE = {}, {}, nil, nil
  -- Store the current state
  LogInstance("Register "..GetReport(mKey))
  -- Returns the queue member key
  function self:GetKey() return mKey end
  -- Returns the last item in the queue
  function self:GetHead() return mS end
  -- Returns the first item in the queue
  function self:GetTail() return mE end
  -- Yo sexy ladies want par with us
  function self:GetBusy() return mBusy end
  -- Checks when the queue is empty
  function self:IsEmpty()
    return (not (IsHere(mS) and IsHere(mE)))
  end
  function self:GetStruct(oP, oA, oM, oD, oN, oS, oE)
    if(not (oP and oP:IsValid() and oP:IsPlayer())) then -- There is no valid player
      LogInstance("Player invalid "..GetReport(oD, oP), mKey); return nil end
    if(not istable(oA)) then -- There is no valid routine arguments for the task
      LogInstance("Arguments invalid "..GetReport(oD, oA), mKey); return nil end
    if(not isfunction(oM)) then -- There is no valid routine function for the task
      LogInstance("Routine invalid "..GetReport(oD, oM), mKey); return nil end
    if(oS ~= nil and not isfunction(oS)) then
      LogInstance("Start routine invalid "..GetReport(oD, oS), mKey); return nil end
    if(oE ~= nil and not isfunction(oE)) then
      LogInstance("End routine invalid "..GetReport(oD, oE), mKey); return nil end
    return {  -- Create task main routine structures
      P = oP, -- Current task player ( mandatory )
      A = oA, -- Current task arguments ( mandatory )
      M = oM, -- Current task main routine ( mandatory )
      S = oS, -- Current task start routine ( optional )
      E = oE, -- Current task end routine ( optional )
      D = tostring(oD or MISS_NOAV), -- Description ( optional )
      N = oN  -- Current task sequential pointer ( optional )
    }
  end
  -- Checks whenever the queue is busy for that player
  function self:IsBusy(oPly)
    if(not IsHere(oPly)) then return true end
    local bB = mBusy[oPly]; return (bB and isbool(bB))
  end
  -- Setups a task to be called in the queue
  function self:Attach(oPly, tArg, fFoo, aDsc)
    local tD = self:GetStruct(oPly, tArg, fFoo, aDsc); if(not tD) then
      LogInstance("Invalid: "..GetReport(aDsc, oPly), mKey); return self end
    if(self:IsEmpty()) then mS, mE = tD, tD else mE.N = tD; mE = tD end
    LogInstance("Create "..GetReport(mS.D, mS.P:Nick()), mKey)
    mBusy[oPly] = true; return self -- Mark as busy
  end
  -- Calls a function before the task starts processing
  function self:OnActive(oPly, fFoo)
    if(not IsHere(mE)) then -- No data to setup the pre-run for just exit
      LogInstance("Configuration missing", mKey); return self end
    if(not (mE.P and mE.P:IsValid())) then -- There is no valid player for task
      LogInstance("Player invalid "..GetReport(mE.D, mE.P), mKey); return self end
    if(fFoo ~= nil and not isfunction(fFoo)) then
      LogInstance("Start routine invalid "..GetReport(mE.D, fFoo), mKey); return self end
    mE.S = fFoo; return self
  end
  -- Calls a function when the task finishes processing
  function self:OnFinish(oPly, fFoo)
    if(not IsHere(mE)) then -- No data to setup the post-run for just exit
      LogInstance("Configuration missing", mKey); return self end
    if(not (mE.P and mE.P:IsValid())) then -- There is no valid player for task
      LogInstance("Player invalid "..GetReport(mE.D, mE.P), mKey); return self end
    if(fFoo ~= nil and not isfunction(fFoo)) then
      LogInstance("Start routine invalid "..GetReport(mE.D, fFoo), mKey); return self end
    mE.E = fFoo; return self
  end
  -- Execute the current task at the queue beginning
  function self:Work()
    if(self:IsEmpty()) then return self end
    if(mS.S) then -- Pre-processing. Return value is ignored
      local bOK, bErr = pcall(mS.S, mS.P, mS.A); if(not bOK) then
        LogInstance("Error "..GetReport(mS.D, mS.P:Nick(), bErr), mKey)
      else LogInstance("Active "..GetReport(mS.D, mS.P:Nick()), mKey) end
      mS.S = nil -- Remove the pre-processing function for other iterations
    end
    local bOK, bBsy = pcall(mS.M, mS.P, mS.A) -- Execute the main routine
    if(not bOK) then mBusy[mS.P] = false -- Error in the routine function
      LogInstance("Error "..GetReport(mS.D, mS.P:Nick(), bBsy), mKey)
    else
      if(bBsy) then -- No error in the routine function and not busy
        LogInstance("Pass "..GetReport(mS.D, mS.P:Nick(), bBsy), mKey)
      else -- The main routine is done and the player is not busy
        LogInstance("Done "..GetReport(mS.D, mS.P:Nick(), bBsy), mKey)
      end -- Update the player busy status according to the execution
    end; mBusy[mS.P] = bBsy; return self
  end
  -- Switch to the next tasks in the list
  function self:Next(bMen) -- Crack open a cold one with!
    if(self:IsEmpty()) then return self end -- List empty
    if(self:IsBusy(mS.P)) then -- Task running. We are busy
      if(not bMen) then return self end -- Multitasking disabled
      if(mS == mE) then return self end -- Only one list element
      mE.N = mS; mE = mS; mS = mE.N; mE.N = nil -- Move entry
      return self -- Moves only busy tasks with work remaining
    else -- Task has been done. Run post processing and clear
      if(mS.E) then -- Post-processing. Return value is ignored
        local bOK, bErr = pcall(mS.E, mS.P, mS.A); if(not bOK) then
          LogInstance("Error "..GetReport(mS.D, mS.P:Nick(), bErr), mKey)
        else LogInstance("Finish "..GetReport(mS.D, mS.P:Nick()), mKey) end
        mS.E = nil -- Remove the post-processing function for memory leaks
      end -- Wipe all the columns in the item and go to the next item
      LogInstance("Clear "..GetReport(mS.D, mS.P:Nick()), mKey)
      local tD = mS.N; table.Empty(mS); mS = tD; return self -- Wipe entry
    end
  end -- Register the class under the key
  LogInstance("Registered "..GetReport(mKey))
  setmetatable(self, TYPEMT_QUEUE)
  mHash[mKey] = self; return self
end

function GetContainer(sKey, sDef)
  local mHash = TYPEMT_CONTAINER.__here
  local mKey = tostring(sKey or "CONTAINER")
  local oCon = mHash[mKey]
  if(oCon) then return oCon end
  local mData, mID, self = {}, {}, {}
  local mDef = (sDef or KEY_DEFAULT)
  local miTop, miAll, mhCnt = 0, 0, 0
  -- Register the created class
  LogInstance("Registered "..GetReport(mKey))
  -- Returns the container name information
  function self:GetKey() return mKey end
  -- Returns the largest index in the array part
  function self:GetSize() return miTop end
  -- Returns the actual populated slots less or equal to [miTop]
  function self:GetCount() return miAll end
  -- The hash part slots maximum count
  function self:GetKept() return mhCnt end
  -- Returns the container data reference
  function self:GetData() return mData end
  -- Returns the container hash ID reference
  function self:GetHashID() return mID end
  -- Calls a manual collect garbage
  function self:Collect() collectgarbage(); return self end
  -- Checks whenever there are wholes in the array part
  function self:IsRagged() return (miAll ~= miTop) end
  -- Reads the data from the container
  function self:Select(nsKey)
    local iK = (nsKey or mDef); return mData[iK]
  end
  -- Retrieves hash ID by a given key
  function self:GetKeyID(nsKey)
    local iK = (nsKey or mDef); return mID[iK]
  end
  -- Refreshes the top populated index
  function self:Refresh()
    while(not IsHere(mData[miTop]) and miTop > 0) do
      miTop = (miTop - 1) end; return self
  end
  -- Finds a value in the container
  function self:Find(vV, vK)
    for iK, iV in pairs(mData) do
      local bT = (vK and istable(iV))
      if(bT) then
        if(iV[vK] == vV) then
          return iK, (isstring(iK) and mID[iK] or nil)
        end
      else
        if(iV == vV) then
          return iK, (isstring(iK) and mID[iK] or nil)
        end
      end
    end; return nil, nil
  end
  -- Arranges the container data
  function self:Arrange(nKey, bExp)
    if(nKey > 0 and nKey <= miTop) then
      local nStp = (bExp and -1 or 1)
      if(bExp) then
        for iD = miTop, nKey, nStp do mData[iD + 1] = mData[iD] end
      else -- Contract values
        for iD = nKey, miTop, nStp do mData[iD] = mData[iD + 1] end
        mData[miTop] = nil
      end
      miTop = (miTop - nStp)
    end; return self:Refresh()
  end
  -- Wipes all the container elements
  function self:Clear()
    table.Empty(self:GetData())
    table.Empty(self:GetHashID())
    miTop, miAll, mhCnt = 0, 0, 0
    return self
  end
  -- Records an element from the container
  function self:Record(nsKey, vV)
    local iK, bK = (nsKey or mDef), IsHere(nsKey)
    if(isnumber(iK) or not bK) then
      if(not bK) then iK = (miTop + 1) end
      if(iK > miTop) then miTop = iK end
      if(not IsHere(mData[iK]) and IsHere(vV)) then
        miAll = (miAll + 1); end; mData[iK] = vV
    else
      if(not IsHere(mData[iK])) then
        mhCnt = (mhCnt + 1)
        mID[mhCnt] = iK
        mID[iK] = mhCnt
        mData[iK] = vV
      else mData[iK] = vV end
    end; return self:Refresh()
  end
  -- Deletes an element from the container
  function self:Delete(nsKey)
    local iK, bK = (nsKey or mDef), IsHere(nsKey)
    if(bK and not IsHere(mData[iK])) then return self end
    if(isnumber(iK) or not bK) then
      if(not bK) then iK = miTop end
      if(iK > miTop) then return self end
      if(0 == miTop) then return self end
      miAll, mData[iK] = (miAll - 1), nil
    else local iD = mID[iK]
      for iC = iD, mhCnt do
        local vK = mID[iC]
        mID[vK] = mID[vK] - 1
      end
      table.remove(mID, iD)
      mData[iK], mID[iK] = nil, nil
    end; return self:Refresh()
  end
  -- Pulls an element from the container-stack
  function self:Pull(nKey)
    if(nKey) then local nKey = tonumber(nKey)
      if(nKey and nKey > 0 and nKey <= miTop) then
        local vV = mData[nKey]
        local bV = IsHere(vV)
        if(bV) then miAll = miAll - 1 end
        self:Arrange(nKey, false); return vV
      end; return nil
    else
      local vV = mData[miTop]
      self:Delete(); return vV
    end
  end
  -- Pushes an element to the container-stack
  function self:Push(vV, nKey)
    if(nKey) then
      local bV = IsHere(vV)
      local nKey = tonumber(nKey)
      if(not nKey) then return self end
      if(nKey > 0 and nKey <= miTop) then
        if(bV) then miAll = miAll + 1 end
        self:Arrange(nKey, true)
        mData[nKey] = vV
      elseif(nKey > miTop) then
        if(bV) then miAll = miAll + 1 end
        mData[nKey], miTop = vV, nKey
      end; return self
    else
      return self:Record(nil, vV)
    end
  end -- Register the class under the key
  LogInstance("Registered "..GetReport(mKey))
  setmetatable(self, TYPEMT_CONTAINER)
  mHash[mKey] = self; return self
end

--[[
 * Creates a screen object better user API for drawing on the gmod screens
 * sW     -> Start screen width
 * sH     -> Start screen height
 * eW     -> End screen width
 * eH     -> End screen height
 * conClr -> Screen color container
 * sKey   -> Screen cache storage key
 * The drawing methods are the following:
 * SURF - Uses the surface library to draw directly
 * SEGM - Uses the surface library to draw line segment interpolations
 * CAM3 - Uses the render  library to draw shapes in 3D space
 * Operation keys for storing initial arguments are the following:
 * TXT - Drawing text
 * LIN - Drawing lines
 * REC - Drawing a rectangle
 * CIR - Drawing a circle
 * UCS - Drawing a coordinate system
 * PLY - Drawing a polygon
]]
function GetScreen(sW, sH, eW, eH, conClr, sKey)
  if(SERVER) then return nil end
  local mHash = TYPEMT_SCREEN.__here
  local mKey = tostring(sKey or "SCREEN")
  local oMon, tLogs = mHash[mKey], {"GetScreen"}
  if(oMon) then oMon:GetColor(); return oMon end
  local sW, sH = (tonumber(sW) or 0), (tonumber(sH) or 0)
  local eW, eH = (tonumber(eW) or 0), (tonumber(eH) or 0)
  if(sW < 0 or sH < 0) then return nil end
  if(eW < 0 or eH < 0) then return nil end
  local sKeyD, cColD = KEY_DEFAULT, GetColor(255,255,255,255)
  local xyS, xyE, self = NewXY(sW, sH), NewXY(eW, eH), {}
  local Colors = {List = conClr, Key = sKeyD, Default = cColD}
  if(Colors.List) then -- Container check. Check if palette is present
    if(getmetatable(Colors.List) ~= TYPEMT_CONTAINER) then return nil end
  else -- Color list is not present then create one
    Colors.List = GetContainer("COLORS_LIST") -- Default color container
  end
  local Text, TxID = {}, {[sKeyD] = "vgui/white"}
  local DrawMeth, DrawArgs = {}, {}
  Text.DrwX, Text.DrwY, Text.DrxC, Text.DryC = 0, 0, 0, 0
  Text.ScrW, Text.ScrH, Text.LstW, Text.LstH = 0, 0, 0, 0
  function self:GetKey() return mKey end
  function self:GetCorners() return xyS, xyE end
  function self:GetSize() return (eW - sW), (eH - sH) end
  function self:GetCenter(nX, nY)
    local nW, nH = self:GetSize()
    local nX = (nW / 2) + (tonumber(nX) or 0)
    local nY = (nH / 2) + (tonumber(nY) or 0)
    return nX, nY
  end
  function self:GetMaterial(fC, sP)
    local tM, bP = TxID[fC], IsBlank(tostring(sP or ""))
    if(not tM) then TxID[fC] = {}; tM = TxID[fC] end
    local vP = tostring(bP and TxID[sKeyD] or sP)
    if(not tM[vP]) then bS, vV = pcall(fC, vP)
      if(not bS) then -- Report the error in the log
        LogInstance("Error: "..vV, tLogs); return nil end
      tM[vP] = vV -- Store the value in the cache
    end; return tM[vP] -- Return cached material or texture
  end
  function self:GetColor(keyCl, sMeth)
    if(not IsHere(keyCl) and not IsHere(sMeth)) then
      Colors.Key = KEY_DEFAULT ; return self end
    local keyCl = (keyCl or Colors.Key) -- Color key
    if(not IsHere(keyCl)) then return self end -- Present
    if(not isstring(sMeth)) then return self end -- Method
    local rgbCl = Colors.List:Select(keyCl)
    if(not IsHere(rgbCl)) then rgbCl = Colors.Default end
    if(tostring(Colors.Key) ~= tostring(keyCl)) then -- Update the color only on change
      surface.SetDrawColor(rgbCl.r, rgbCl.g, rgbCl.b, rgbCl.a)
      surface.SetTextColor(rgbCl.r, rgbCl.g, rgbCl.b, rgbCl.a)
      Colors.Key = keyCl; -- The drawing color for these two methods uses surface library
    end; return rgbCl, keyCl
  end
  function self:GetDrawParam(sMeth, tArgs, sKey)
    local sMeth = tostring(sMeth or DrawMeth[sKey])
    if(not DrawArgs[sMeth]) then DrawArgs[sMeth] = {} end
    local tArgs = (tArgs or DrawArgs[sMeth][sKey])
    if(sMeth == "SURF") then
      if(sKey == "TXT" and tArgs ~= DrawArgs[sKey]) then
        surface.SetFont(tostring(tArgs[1] or "Default")) end -- Time to set the font again
    end
    DrawMeth[sKey] = sMeth
    DrawArgs[sMeth][sKey] = tArgs; return sMeth, tArgs
  end
  function self:SetTextOrigin(nX, nY)
    Text.ScrW, Text.ScrH = 0, 0 -- Rectangle where the text is drawn
    Text.LstW, Text.LstH = 0, 0 -- The size of the last text drawn
    Text.DrwX = (tonumber(nX) or 0) -- The location of the last text
    Text.DrwY = (tonumber(nY) or 0) -- Write draw position to center
    Text.DrcX, Text.DrcY = Text.DrwX, Text.DrwY; return self
  end
  function self:GetTextDraw(nX, nY)
    return (Text.DrwX + (tonumber(nX) or 0)), (Text.DrwY + (tonumber(nY) or 0))
  end
  function self:GetTextScreen(nW, nH)
    return (Text.ScrW + (tonumber(nW) or 0)), (Text.ScrH + (tonumber(nH) or 0))
  end
  function self:GetTextLast(nX, nY)
    return (Text.LstW + (tonumber(nX) or 0)), (Text.LstH + (tonumber(nY) or 0))
  end
  function self:GetTextCenter(nX, nY)
    return (Text.DrxC + (tonumber(nX) or 0)), (Text.DryC + (tonumber(nY) or 0))
  end
  function self:DrawText(sText, keyCl, sMeth, tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"TXT")
    local rgbCl, keyCl = self:GetColor(keyCl, sMeth)
    local bCen = tobool(tArgs[2]); self:GetColor(keyCl, sMeth)
    if(sMeth == "SURF") then
      Text.LstW, Text.LstH = surface.GetTextSize(sText)
      if(bCen) then
        Text.DrwX = Text.DrcX - (Text.LstW / 2)
        Text.DrwY = Text.DrcY - (Text.LstH / 2)
        Text.DrcY = Text.DrcY + Text.LstH
      end
      surface.SetTextPos(Text.DrwX, Text.DrwY)
      surface.DrawText(sText)
      Text.DrwY = Text.DrwY + Text.LstH; Text.ScrH = Text.DrwY
      if(Text.LstW > Text.ScrW) then Text.ScrW = Text.LstW end
    else
      LogInstance("Draw method invalid "..GetReport(sMeth), tLogs)
    end; return self
  end
  function self:DrawTextMore(sText, keyCl, sMeth, tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"TXT")
    local rgbCl, keyCl = self:GetColor(keyCl, sMeth)
    local bCen = tobool(tArgs[2]); self:GetColor(keyCl, sMeth)
    if(sMeth == "SURF") then
      surface.SetTextPos(Text.DrwX + Text.LstW,Text.DrwY - Text.LstH)
      surface.DrawText(sText)
      local txW, txH = surface.GetTextSize(sText)
      Text.LstW, Text.LstH = (Text.LstW + txW), txH
      if(Text.LstW > Text.ScrW) then Text.ScrW = Text.LstW end
      Text.ScrH = Text.DrwY
    else
      LogInstance("Draw method invalid "..GetReport(sMeth), tLogs)
    end; return self
  end
  function self:Enclose(xyP)
    if(xyP.x < sW) then return -1 end
    if(xyP.x > eW) then return -1 end
    if(xyP.y < sH) then return -1 end
    if(xyP.y > eH) then return -1 end; return 1
  end
  function self:GetDistance(pS, pE)
    if(self:Enclose(pS) == -1) then return nil end
    if(self:Enclose(pE) == -1) then return nil end
    return math.sqrt((pE.x - pS.x)^2 + (pE.y - pS.y)^2)
  end
  function self:DrawLine(pS,pE,keyCl,sMeth,tArgs)
    if(not (pS and pE)) then return self end
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"LIN")
    local rgbCl, keyCl = self:GetColor(keyCl, sMeth)
    if(sMeth == "SURF") then
      if(self:Enclose(pS) == -1) then return self end
      if(self:Enclose(pE) == -1) then return self end
      surface.DrawLine(pS.x,pS.y,pE.x,pE.y)
    elseif(sMeth == "SEGM") then
      local nItr = math.Clamp((tonumber(tArgs[1]) or 1),1,200)
      if(nItr <= 0) then return self end
      local xyD = NewXY((pE.x - pS.x) / nItr, (pE.y - pS.y) / nItr)
      local xyOld, xyNew = NewXY(pS.x, pS.y), NewXY()
      while(nItr > 0) do AddXY(xyNew, xyOld, xyD)
        if((self:Enclose(xyOld) ~= -1) and (self:Enclose(xyNew) ~= -1)) then
          surface.DrawLine(xyOld.x, xyOld.y, xyNew.x, xyNew.y)
        end; SetXY(xyOld, xyNew); nItr = nItr - 1
      end
    elseif(sMeth == "CAM3") then
      render.DrawLine(pS,pE,rgbCl,(tArgs[1] and true or false))
    else LogInstance("Draw method invalid "..GetReport(sMeth), tLogs); return self end
  end
  function self:DrawRect(pO,pS,keyCl,sMeth,tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"REC")
    local rgbCl, keyCl = self:GetColor(keyCl, sMeth)
    if(sMeth == "SURF") then
      if(self:Enclose(pO) == -1) then return self end
      if(self:Enclose(pS) == -1) then return self end
      local nD, nC = tonumber(tArgs[2]), (tonumber(tArgs[3]) or 0)
      surface.SetTexture(self:GetMaterial(surface.GetTextureID, tArgs[1]))
      if(nD and nD ~= 0) then
        surface.DrawTexturedRectRotated(pO.x,pO.y,pS.x,pS.y,nD)
      else -- Use the regular rectangle function without sin/cos rotation
        if(nC and nC > 0) then
          draw.RoundedBox(nC, pO.x, pO.y, pS.x, pS.y, rgbCl)
        else
          surface.DrawTexturedRect(pO.x, pO.y, pS.x, pS.y)
        end
      end
    else -- Unsupported method
      LogInstance("Draw method invalid "..GetReport(sMeth), tLogs)
    end; return self
  end
  function self:DrawPoly(tV,keyCl,sMeth,tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"PLY")
    local rgbCl, keyCl = self:GetColor(keyCl,sMeth)
    surface.SetTexture(self:GetMaterial(surface.GetTextureID, tArgs[1]))
    if(sMeth == "SURF") then surface.DrawPoly(tV) end; return self
  end
  function self:DrawCircle(pC,nRad,keyCl,sMeth,tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"CIR")
    local rgbCl, keyCl = self:GetColor(keyCl,sMeth)
    if(sMeth == "SURF") then surface.DrawCircle(pC.x, pC.y, nRad, rgbCl)
    elseif(sMeth == "SEGM") then
      local nMax = math.rad(MAX_ROTATION)
      local nItr = math.Clamp((tonumber(tArgs[1]) or 1),1,200)
      local xyOld, xyNew, xyRad = NewXY(), NewXY(), NewXY(nRad, 0)
      local nStp, nAng = (nMax / nItr), 0; AddXY(xyOld, xyRad, pC)
      while(nItr > 0) do nAng = nAng + nStp
        SetXY(xyNew, xyRad); RotateXY(xyNew, nAng); AddXY(xyNew, xyNew, pC)
        surface.DrawLine(xyOld.x,xyOld.y,xyNew.x,xyNew.y)
        SetXY(xyOld, xyNew); nItr = (nItr - 1)
      end
    elseif(sMeth == "CAM3") then -- It is a projection of a sphere
      render.SetMaterial(self:GetMaterial(Material, tArgs[1]))
      render.DrawSphere (pC,nRad,math.Clamp(tArgs[2] or 1,1,200),
                                math.Clamp(tArgs[3] or 1,1,200),rgbCl)
    else LogInstance("Draw method invalid "..GetReport(sMeth), tLogs); return nil end
  end
  function self:DrawUCS(oPly,vO,aO,sMeth,tArgs)
    local sMeth, tArgs = self:GetDrawParam(sMeth,tArgs,"UCS")
    local nSiz = BorderValue(tonumber(tArgs[1]) or 0, "non-neg")
    local xyO, nRad = vO:ToScreen(), GetViewRadius(oPly, vO)
    self:DrawCircle(xyO, nRad, "y", sMeth, tArgs)
    if(nSiz > 0) then
      if(sMeth == "SURF") then
        local xyZ = (vO + nSiz * aO:Up()):ToScreen()
        local xyY = (vO + nSiz * aO:Right()):ToScreen()
        local xyX = (vO + nSiz * aO:Forward()):ToScreen()
        self:DrawLine(xyO,xyX,"r",sMeth)
        self:DrawLine(xyO,xyY,"g")
        self:DrawLine(xyO,xyZ,"b"); return xyO, xyX, xyY, xyZ
      else LogInstance("Draw method invalid "..GetReport(sMeth), tLogs); return nil end
    end; return xyO -- Do not draw the rays when the size is zero
  end
  function self:DrawPOA(oPly,ePOA,stPOA,iIdx,nAct,bNoO)
    if(not (ePOA and ePOA:IsValid())) then
      LogInstance("Entity invalid", tLogs); return nil end
    if(not IsPlayer(oPly)) then
      LogInstance("Player invalid", tLogs); return nil end
    local nAct = BorderValue(tonumber(nAct) or 0, "non-neg")
    local eP, eA = ePOA:GetPos(), ePOA:GetAngles()
    local vO, vP = Vector(), Vector()
    vO:SetUnpacked(stPOA.O:Get())
    vP:SetUnpacked(stPOA.P:Get())
    vO:Rotate(eA); vO:Add(eP)
    vP:Rotate(eA); vP:Add(eP)
    local Op, Pp = vO:ToScreen(), vP:ToScreen()
    local Rv = GetViewRadius(oPly, vP, nAct / 5)
    if(not bNoO) then
      local nR = GetViewRadius(oPly, vO)
      self:DrawCircle(Op, nR,"y","SURF")
    end
    if(iIdx) then local nO = Rv / 5
      if(not stPOA.P:IsSame()) then
        self:SetTextOrigin(Pp.x + nO, Pp.y - 24 - nO)
      else self:SetTextOrigin(Op.x + nO, Op.y - 24 - nO) end
      self:DrawText(tostring(iIdx),"g","SURF",{"Trebuchet24"})
    end
    self:DrawCircle(Pp, Rv, "r","SEGM",{35})
    self:DrawLine(Op, Pp)
  end -- Register the class under the key
  LogInstance("Registered "..GetReport(mKey))
  setmetatable(self, TYPEMT_SCREEN);
  mHash[mKey] = self; return self
end

--[[
 * Creates a point of attachment object (point/origin/angle)
 * This is used to process attachment point parameters in the DB
]]
function NewPOA(vA, vB, vC)
  local self = {0, 0, 0}
  local mtPOA = TYPEMT_POA
  setmetatable(self, mtPOA)
  if(not mtPOA.__index) then
    mtPOA.__index = mtPOA
    mtPOA.__fraw  = "%s+"
    mtPOA.__fnum  = "%10.3f"
    mtPOA.__mis   = MISS_NOSQL
    mtPOA.__eoa   = OPSYM_ENTPOSANG
    mtPOA.__sep   = OPSYM_SEPARATOR
    mtPOA.__form  = GetConcat(
      mtPOA.__type,"{", mtPOA.__fnum,",",
      mtPOA.__fnum,",",mtPOA.__fnum,"}","[%s]")
    function mtPOA:Get() return unpack(self) end
    function mtPOA:Array() return {self:Get()} end
    function mtPOA:Angle() return Angle(self:Get()) end
    function mtPOA:Vector() return Vector(self:Get()) end
    function mtPOA:String(sS)
      local sS = (IsHere(sS) and tostring(sS) or mtPOA.__sep)
      return table.concat(self, sS) -- Custom separator
    end
    function mtPOA:Set(vA, vB, vC)
      if(istable(vA)) then
        self[1] = (tonumber(vA[1]) or 0)
        self[2] = (tonumber(vA[2]) or 0)
        self[3] = (tonumber(vA[3]) or 0)
      else
        self[1] = (tonumber(vA) or 0)
        self[2] = (tonumber(vB) or 0)
        self[3] = (tonumber(vC) or 0)
      end; return self
    end
    function mtPOA:IsZero()
      for iD = 1, 3 do
        if(self[iD] ~= 0) then return false end
      end; return true
    end
    function mtPOA:IsSame(vA, vB, vC)
      if(istable(vA)) then
        for iD = 1, 3 do
          local nP = (tonumber(vA[iD]) or 0)
          if(nP ~= self[iD]) then return false end
        end -- Compare with a array of values
      else -- Try to convert to number
        local vA = (tonumber(vA) or 0)
        if(vA ~= self[1]) then return false end
        local vB = (tonumber(vB) or 0)
        if(vB ~= self[2]) then return false end
        local vC = (tonumber(vC) or 0)
        if(vC ~= self[3]) then return false end
      end; return true
    end
    function mtPOA:Raw(sR)
      if(IsHere(sR)) then -- Remove spaces
        self.__raw = tostring(sR):gsub(mtPOA.__fraw, "") end
      return self.__raw -- Source data manager
    end
    function mtPOA:Export(vA, vB, vC)
      local sS, bE = self:String()
      if(vA) then -- Must compare
        bE = self:IsSame(vA, vB, vC)
      else bE = self:IsSame() end
      return (self:Raw() or (bE and mtPOA.__mis or sS))
    end
    function mtPOA:Import(sB, ...)
      local bE, sB = GetEmpty(sB) -- Default to string
      if(bE) then -- Check when entry data is vacant
        self:Set(...) -- Override with the default value provided
      else -- Entry data is missing use default otherwise decode the value
        local tPOA = mtPOA.__sep:Explode(sB)  -- Read the components
        for iD = 1, 3 do                 -- Apply on all components
          local nC = tonumber(tPOA[iD])  -- Is the data really a number
          if(not IsHere(nC)) then nC = 0 -- If not write zero and report it
            LogInstance("Mismatch "..GetReport(sB, iD)) end; self[iD] = nC
        end -- Try to decode the entry when present
      end; return self
    end
    function mtPOA:Decode(sB, vS, sT, ...)
      local bE, sB = GetEmpty(sB) -- Default to string
      if(bE) then -- Check when entry data is vacant
        self:Set(...) -- Override with the default value provided
      else -- Entry data is missing use default otherwise decode the value
        if(sB:sub(1,1) == mtPOA.__eoa) then -- POA key must extracted from the model
          local sT = tostring(sT or "") -- Default the type index to string
          local sK = sB:sub(2, -1) -- Read key transform ID and try to index
          local tT, sM = GetAttachmentByID(vS, sK) -- Read transform key
          if(IsHere(tT)) then -- Attachment is found. Try to process it
            local uT = tT[sT] -- Extract transform value for the type
            if(IsHere(uT)) then self:Set(uT:Unpack()) -- Load key into POA
            else -- Try decoding the transform key when not applicable
              self:Import(sK, ...) -- Try to process the key when present
              LogInstance("Mismatch "..GetReport(sB, sM, sT)) -- Report mismatch
            end -- Decode the transformation when is not null or empty string
          else -- Try decoding the transform key when not applicable
            self:Import(sK, ...) -- Try to process the key when present
            LogInstance("Missing "..GetReport(sB, sM, sT)) -- Report mismatch
          end -- Decode the transformation when is not null or empty string
        else -- When the value is empty use zero otherwise process the value
          self:Import(sB, ...) -- Try to process the value when present
          LogInstance("Regular "..GetReport(sB, vS, sT)) -- No Attachment call
        end -- Try to decode the entry when present
      end; return self
    end
    function mtPOA.__tostring(self)
      local sR, nA, nB, nC = self:Raw(), self:Get()
      return mtPOA.__form:format(nA, nB, nC, sR)
    end
  end; if(vA or vB or vC) then self:Set(vA, vB, vC) end
  return self
end

--[[
 * Returns a shared reader configuration
 * sS/sM > Reader source identifier
 * iD    > Current line row index
 * bO    > The file is read at once
 * bE    > Reading process is denied
 * rS    > Current row string returned
 * tC    > Table to store the read lines
 * sN    > New line local reference
 * sF/pF > Current file name/reference
 * https://en.wikipedia.org/wiki/Reader_Rabbit_(video_game)
 * Oh, for shame! Just look at your fingernails!
]]
function GetReader(sS)
  local oRea = TYPEMT_READER.__here
  if(oRea) then return oRea:Reset(sS) end
  local iD, bO = 0, IsFlag("file_read_once")
  local bE, sM, rS, tC = false, tostring(sS or ""), nil, nil
  local sN, sF, pF = "\n", nil, nil
  local self = {}; setmetatable(self, TYPEMT_READER)
  TYPEMT_READER.__here = self
  -- Returns the current line row index
  function self:GetID() return iD end
  -- Is this file configured to be read at once
  function self:IsOnce() return bO end
  -- Returns the current read file path
  function self:GetPath() return sF end
  -- Raise an error flag in the reading loop
  function self:GetRow() return rS end
  -- Return the current line pointer
  function self:IsDeny() return bE end
  -- Check if the file is still open
  function self:IsOpen() return IsHere(pF) end
  -- Reading has ended due to error or no more content
  function self:IsDone() return (bE or not rS) end
  -- Error is raised in the reading loop
  function self:Deny() bE = true; return self end
  -- Returns the file pointer
  function self:GetFile()
    return (self:IsOpen() and pF or nil)
  end
  -- Force closing the file pointer
  function self:Close()
    if(self:IsOpen()) then pF:Close(); pF = nil end
    return self
  end
  -- Perform an open file request with a source
  function self:Open(sS) -- Close previous
    sF = tostring(sS or sF); self:Close()
    pF = file.Open(sF, "rb", "DATA"); if(not pF) then
    bE = true; LogInstance("Error "..GetReport(bO, iD, sF), sM); end
    return self
  end
  -- Finish the reading and report if any errors are present
  function self:Finish()
    if(bE) then if(not bO) then self:Close() end
      LogInstance("Error "..GetReport(bO, iD, sF), sM)
    end; return self
  end
  -- Prepares the object for another read
  function self:Reset(sS)
    self:Close(); sF, pF = nil, nil
    iD, rS, tC = 0, nil, nil
    bO = IsFlag("file_read_once")
    bE, sM = false, tostring(sS or "")
    return self
  end
  -- Scan ahead for one row and rewind
  function self:GetScan()
    if(not IsHere(pF)) then return end
    local iF = pF:Tell() -- Save current pointer
    local sR = pF:ReadLine(); pF:Seek(iF)
    return sR -- The scanned line
  end
  -- Request a single line. Returns nil when no file is open
  function self:GetLine()
    if(iD > 0) then iD = (iD + 1)
      if(bO) then rS = tC[iD] else
        if(not IsHere(pF)) then return nil end
        local bR = (not pF:EndOfFile())
        rS = bR and pF:ReadLine() or nil -- Read
        if(not IsHere(rS)) then self:Close() end
      end
    else -- Allocate file read configuration
      if(not IsHere(pF)) then return nil end
      if(bO) then -- File at once fast I/O
        tC = sN:Explode(pF:Read(), true); self:Close()
        iD = 1; rS = tC[iD] -- Index the next row
      else -- Read it line by line less memory
        local bR = (not pF:EndOfFile()); iD = 1
        rS = bR and pF:ReadLine() or nil -- Read
        if(not IsHere(rS)) then self:Close() end
      end -- Read line by line and close on EOF
    end -- The new line symbols are not part of the row
    rS = rS and rS:match("^[^\r\n]*"); return rS
  end; return self
end

--[[
 * A beautifier object. Shared for everybody
]]
function GetBeautify()
  local oBau = TYPEMT_BEAUTY.__here
  if(oBau) then return oBau end
  local msName, msConv, self = "", "", {}
  local msLogs = "BEAUTY"; setmetatable(self, TYPEMT_BEAUTY)
  local msExt, mfCon = MODELNAM_FILE, MODELNAM_FUNC
  local msDiv, msDir = OPSYM_DIVIDER, OPSYM_DIRECTORY
  local mtSUB = {{msDiv.."+" , msDiv}, {msDiv.."$" , ""   },
                 {msDiv.."%w", mfCon}, {msExt      , ""   }}
  local mtCut, mtSub, mtApp; TYPEMT_BEAUTY.__here = self
  function self:Get()
    return msName
  end
  function self:Set(sIn)
    msName = tostring(sIn or "")
    return self
  end
  function self:GetRule()
    return mtCut, mtSub, mtApp
  end
  function self:SetRule(gCut, gSub, gApp)
    mtCut = ((gCut and gCut[1]) and gCut or nil)
    mtSub = ((gSub and gSub[1]) and gSub or nil)
    mtApp = ((gApp and gApp[1]) and gApp or nil)
    return self
  end
  function self:Apply()
    -- Apply the general rules on the conversion
    if(mtCut) then local iC, iN = 1, 2
      while(mtCut[iC] and mtCut[iN]) do
        local fNu, bNu = tonumber(mtCut[iC]), tonumber(mtCut[iN])
        if(IsHere(fNu) and IsHere(bNu)) then
          LogInstance("Cut "..GetReport(fNu, bNu, msConv), msLogs)
          msConv = msConv:gsub(msConv:sub(fNu, bNu), "", 1)
        else LogInstance("Cut mismatch "..GetReport(fNu, bNu, msConv), msLogs); end
        iC, iN = (iC + 2), (iN + 2)
      end
    end -- Replace the unneeded parts by finding an in-string msConv
    if(mtSub) then local iC, iN = 1, 2
      while(mtSub[iC]) do
        local fCh, bCh = tostring(mtSub[iC] or ""), tostring(mtSub[iN] or "")
        msConv = msConv:gsub(fCh, bCh); LogInstance("Sub "..GetReport(fCh, bCh, msConv), msLogs)
        iC, iN = (iC + 2), (iN + 2)
      end
    end -- Append something if needed
    if(mtApp) then
      local fCh, bCh = tostring(mtApp[1] or ""), tostring(mtApp[2] or "")
      msConv = GetConcat(fCh, msConv, bCh); LogInstance("App "..GetReport(fCh, bCh, msConv), msLogs)
    end; return self:Set(msConv)
  end
  function self:Beautify(sIn)
    local tA, tB, tC, tD = unpack(mtSUB)
    msConv = tostring(sIn or msName):lower():Trim()
    msConv = msConv:gsub(tA[1], tA[2]):gsub(tB[1], tB[2])
    if(msConv:sub(1,1) ~= msDiv) then msConv = msDiv..msConv end
    return self:Set(msConv:gsub(tC[1], tC[2]):sub(2,-1))
  end
  function self:Convert(sIn, bNo) -- ModelToName
    local tA, tB, tC, tD = unpack(mtSUB)
    local sIn = tostring(sIn or ""):lower():Trim()
    if(IsBlank(sIn)) then return self:Set() end
    sIn = (sIn:sub(1, 1) ~= msDir) and GetConcat(msDir, sIn) or sIn
    sIn = (string.GetFileFromFilename(sIn):gsub(tD[1], tD[2]))
    msConv = sIn:rep(1) -- Create a copy so we can select cut-off parts later
    if(not bNo) then self:Apply() end -- Apply rules in the conversion
    -- Trigger the capital spacing using the divider ( _aaaaa_bbbb_ccccc )
    return self:Beautify(msConv:Trim(msDiv))
  end; return self
end

----------------- ACTION ------------------

function SetAction(sKey, fAct, tDat)
  if(not (sKey and isstring(sKey))) then
    LogInstance("Key mismatch "..GetReport(sKey)); return nil end
  if(not (fAct and type(fAct) == "function")) then
    LogInstance("Action mismatch "..GetReport(fAct)); return nil end
  if(not libAction[sKey]) then libAction[sKey] = {} end
  local tAct = libAction[sKey]; tAct.Act, tAct.Dat = fAct, {}
  if(istable(tDat)) then -- Must support vectors and angles
    for key, val in pairs(tDat) do tAct.Dat[key] = tDat[key] end
  else tAct.Dat = {tDat} end -- Shared data must always be table
  tAct.Dat.Slot = sKey; return true
end

function GetActionCode(sKey)
  if(not (sKey and isstring(sKey))) then
    LogInstance("Key mismatch "..GetReport(sKey)); return nil end
  if(not (libAction and libAction[sKey])) then
    LogInstance("Missing key "..GetReport(sKey)); return nil end
  return libAction[sKey].Act
end

function GetActionData(sKey)
  if(not (sKey and isstring(sKey))) then
    LogInstance("Key mismatch "..GetReport(sKey)); return nil end
  if(not (libAction and libAction[sKey])) then
    LogInstance("Missing key "..GetReport(sKey)); return nil end
  return libAction[sKey].Dat
end

function DoAction(sKey, ...)
  if(not (sKey and isstring(sKey))) then
    LogInstance("Key mismatch "..GetReport(sKey)); return nil end
  local tAct = libAction[sKey]; if(not IsHere(tAct)) then
    LogInstance("Missing key "..GetReport(sKey)); return nil end
  return pcall(tAct.Act, tAct.Dat, ...)
end

--[[
 * Updates a VGUI pnListView with a search preformed in the already generated
 * frequently used pieces "frUsed" for the pattern "sPa" given by the user
 * and a column name selected `sCol`.
 * On success populates `pnListView` with the search preformed
 * On fail a parameter is not valid or missing and returns non-success
 * pnListView  > The panel which must be updated
 * frUsed      > The list of the frequently used tracks
 * nID         > The index of the column it preforms search by
 * sPa         > Search pattern to preform the search with
]]
function UpdateListView(pnListView,frUsed,nID,sPa)
  if(not (IsHere(frUsed) and IsHere(frUsed[1]))) then
    LogInstance("Missing data"); return false end
  if(not IsHere(pnListView)) then
    LogInstance("Missing ListView"); return false end
  if(not IsValid(pnListView)) then
    LogInstance("Invalid ListView"); return false end
  local makTab = GetBuilderNick("PIECES"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder"); return nil end
  pnListView:SetVisible(false); pnListView:Clear()
  local nID, sPa = (tonumber(nID) or 0), tostring(sPa or "")
  for iCnt = 1, frUsed.Size do
    local tInfo = frUsed[iCnt]; if(not IsHere(tInfo)) then
      LogInstance("Missing data on index "..GetReport(iCnt)); return false end
    local nUsed  = math.Round(tInfo.Time, 3)
    local sModel, sType, sName, nAct = unpack(tInfo.Data)
    if(IsBlank(sPa)) then
      local pnLine = pnListView:AddLine(nUsed,nAct,sType,sName,sModel); if(not IsValid(pnLine)) then
        LogInstance("Line invalid "..GetReport(iCnt)); return false end
      pnLine:SetTooltip(sModel)
    else
      local sDa = tostring(frUsed[iCnt].Data[nID] or "")
      if(sDa:find(sPa)) then
        local pnLine = pnListView:AddLine(nUsed,nAct,sType,sName,sModel); if(not IsValid(pnLine)) then
          LogInstance("Line invalid "..GetReport(iCnt,sDa,sPa,nID)); return false end
        pnLine:SetTooltip(sModel)
      end
    end
  end; pnListView:SetVisible(true)
  LogInstance("Processed "..GetReport(frUsed.Size, frUsed.Need)); return true
end

function GetNodeTypeRoot(pnBase, iRep, sSym)
  if(not IsValid(pnBase)) then
    LogInstance("Base panel invalid"); return nil end
  local sFmp, pC, tP, pT = FMNODE_PATH, pnBase, {}
  local sSym = tostring(sSym or " "):sub(1,1)
  local sRep = sSym:rep(tonumber(iRep) or 0)
  local sD = sFmp:format(sRep, sRep)
  while(not pC:IsRootNode()) do
    table.insert(tP, sD)
    table.insert(tP, pC:GetText())
    pT = pC; pC = pC:GetParentNode()
  end; return pT, table.concat(tP):sub(sD:len()+1, -1)
end

function ExportAttachToMenu(pnMenu, sType, bDisp)
  local bEx = GetAsmConvar("exportdb", "BUL")
  if(not bEx) then LogInstance("Export disabled"); return end
  if(not bDisp) then LogInstance("Export hidden"); return end
  local oPly = LocalPlayer(); if(not IsPlayer(oPly)) then
    LogInstance("Player invalid"); return end
  local sM, sI = TOOLNAME_NL, "pn_contextm_"
  local sT, pSe = GetConcat("tool.", sM, ".", sI)
  local pIn, pOp = pnMenu:AddSubMenu(language.GetPhrase(sT.."ex"))
  if(not (IsValid(pIn) and IsValid(pOp))) then
    LogInstance("Base export invalid"); return end
  pOp:SetIcon(ToIcon(sI.."ex"))
  pOp:SetTooltip(language.GetPhrase(sT.."ex_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."exdv"),
    function() ExportTypeDSV(sType) end)
  pSe:SetIcon(ToIcon(sI.."exdv"))
  pSe:SetTooltip(language.GetPhrase(sT.."exdv_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."exru"),
    function() ExportTypeRUN(sType, input.IsKeyDown(GENV . KEY_LSHIFT)) end)
  pSe:SetIcon(ToIcon(sI.."exru"))
  pSe:SetTooltip(language.GetPhrase(sT.."exru_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."extr"),
    function() ExportTypeTRN(sType, input.IsKeyDown(GENV . KEY_LSHIFT)) end)
  pSe:SetIcon(ToIcon(sI.."extr"))
  pSe:SetTooltip(language.GetPhrase(sT.."extr_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."catg"),
    function() ExportTypeCAT(sType) end)
  pSe:SetIcon(ToIcon(sI.."catg"))
  pSe:SetTooltip(language.GetPhrase(sT.."catg_tp"))
end

function WorkshopAttachToMenu(pnMenu, sType)
  local sID = WorkshopID(sType); if(not sID) then
    LogInstance("Missing ID: "..GetReport(sType)); return end
  local sUR, sM, sI = FORM_URLADDON, TOOLNAME_NL, "pn_contextm_"
  local sT, pSe = GetConcat("tool.", sM, ".", sI)
  local pIn, pOp = pnMenu:AddSubMenu(language.GetPhrase(sT.."ws"))
  if(not (IsValid(pIn) and IsValid(pOp))) then
    LogInstance("Base WS invalid"); return end
  pOp:SetIcon(ToIcon(sI.."ws"))
  pOp:SetTooltip(language.GetPhrase(sT.."ws_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."wsid"),
    function() SetClipboardText(sID) end)
  pSe:SetIcon(ToIcon(sI.."wsid"))
  pSe:SetTooltip(language.GetPhrase(sT.."wsid_tp"))
  pSe = pIn:AddOption(language.GetPhrase(sT.."wsop"),
    function() gui.OpenURL(sUR:format(sID)) end)
  pSe:SetIcon(ToIcon(sI.."wsop"))
  pSe:SetTooltip(language.GetPhrase(sT.."wsop_tp"))
end

function OpenNodeMenu(pnBase)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(pnBase)) then
    LogInstance("Base panel invalid"); return end
  local pMenu = DermaMenu(false, pnBase)
  if(not IsValid(pMenu)) then
    LogInstance("Base menu invalid"); return end
  local pT, sP = GetNodeTypeRoot(pnBase, 1)
  if(not IsValid(pT)) then
    LogInstance("Base root invalid"); return end
  local sM, sI = TOOLNAME_NL, "pn_contextm_"
  local sT, pSe = GetConcat("tool.", sM, ".", sI)
  -- Copy node information
  local pIn, pOp = pMenu:AddSubMenu(language.GetPhrase(sT.."cp"))
  if(not (IsValid(pIn) and IsValid(pOp))) then
    LogInstance("Base copy invalid"); return end
  -- Copy various strings
  pOp:SetIcon(ToIcon(sI.."cp"))
  if(pnBase.Content) then
    pIn:AddOption(language.GetPhrase(sT.."cpmd"),
      function() SetClipboardText(pnBase.Content) end):SetIcon(ToIcon(sI.."cpmd"))
  end
  pIn:AddOption(language.GetPhrase(sT.."cpty"),
    function() SetClipboardText(pT:GetText()) end):SetIcon(ToIcon(sI.."cpty"))
  pIn:AddOption(language.GetPhrase(sT.."cpnm"),
    function() SetClipboardText(pnBase:GetText()) end):SetIcon(ToIcon(sI.."cpnm"))
  pIn:AddOption(language.GetPhrase(sT.."cpth"),
    function() SetClipboardText(sP) end):SetIcon(ToIcon(sI.."cpth"))
  -- Handle workshop
  WorkshopAttachToMenu(pMenu, pT:GetText())
  -- Panel handling
  if(not pnBase.Content) then
    pMenu:AddOption(language.GetPhrase(sT.."ep"),
      function() SetNodeExpand(pnBase) end):SetIcon(ToIcon(sI.."ep"))
  end
   -- Export database contents by type/prefix
  ExportAttachToMenu(pMenu, pT:GetText(), (pnBase == pT))
  pMenu:Open()
end

function SetNodeExpand(pnBase)
  if(SERVER) then
    LogInstance("Base panel server"); return nil end
  if(not IsValid(pnBase)) then
    LogInstance("Base panel invalid"); return nil end
  local bEx = pnBase:GetExpanded()
  if(input.IsKeyDown(GENV . KEY_LSHIFT)) then
    pnBase:ExpandRecurse(not bEx)
  else
    pnBase:SetExpanded(not bEx)
  end
end

function SetNodeDirectory(pnBase, sName)
  if(SERVER) then LogInstance("Base panel server "
    ..GetReport(pnBase, sName)); return nil end
  if(not IsValid(pnBase)) then LogInstance("Base panel invalid "
    ..GetReport(pnBase, sName)); return nil end
  local sName = tostring(sName or "")
        sName = (IsBlank(sName) and "Other" or sName)
  local pNode = pnBase:AddNode(sName)
  if(not IsValid(pNode)) then LogInstance("Node invalid "
    ..GetReport(pnBase:GetText(), sName)); return nil end
  local tSkin, sTool = pnBase:GetSkin(), TOOLNAME_NL
  local pRoot, sPath = GetNodeTypeRoot(pNode, 1)
  local sCatC = language.GetPhrase("tool."..sTool..".subfolder_con")
  pNode:SetTooltip(sCatC.." "..sPath)
  pNode.Icon:SetImage(ToIcon("subfolder_item"))
  pNode.DoClick = function() SetNodeExpand(pNode) end
  pNode.Expander.DoClick = function() SetNodeExpand(pNode) end
  pNode.Expander:SetTooltip(language.GetPhrase("tool."..sTool..".subfolder"))
  pNode.DoRightClick = function() OpenNodeMenu(pNode) end
  pNode:UpdateColours(tSkin)
  return pNode
end

function SetNodeContent(pnBase, sName, sModel)
  if(SERVER) then LogInstance("Base panel server "
    ..GetReport(pnBase, sName, sModel)); return nil end
  if(not IsValid(pnBase)) then LogInstance("Base panel invalid "
    ..GetReport(pnBase, sName, sModel)); return nil end
  local pNode = pnBase:AddNode(sName)
  if(not IsValid(pNode)) then LogInstance("Node invalid "
    ..GetReport(pnBase:GetText(), sName, sModel)); return nil end
  local tSkin, sTool = pnBase:GetSkin(), TOOLNAME_NL
  local sModC = language.GetPhrase("tool."..sTool..".model_con")
  pNode.DoRightClick = function() OpenNodeMenu(pNode) end
  pNode.Content = sModel
  pNode:SetTooltip(sModC.." "..sModel)
  pNode.Icon:SetImage(ToIcon("model"))
  pNode.DoClick = function(pnSelf)
    local pnP = pnSelf:GetParent()
    local tpC = pnP:GetSelectedChildren()
    for key, val in pairs(tpC) do
      val:UpdateColours(tSkin) end
    SetAsmConvar(nil, "model"  , sModel)
    SetAsmConvar(nil, "pointid", 1)
    SetAsmConvar(nil, "pnextid", 2)
  end
  pNode:UpdateColours(tSkin)
  return pNode
end

function GetFrequentPieces(vCnt)
  local iCnt = (tonumber(vCnt) or 0); if(iCnt < 1) then
    LogInstance("Count invalid "..GetReport(iCnt,vCnt)); return nil end
  local makTab = GetBuilderNick("PIECES"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(iCnt,vCnt)); return nil end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition "..GetReport(iCnt,vCnt)); return nil end
  local tCache = libCache[defTab.Name]; if(not IsHere(tCache)) then
    LogInstance("Missing cache space "..GetReport(iCnt,vCnt)); return nil end
  local tmNow, frUsed = CurTime(), TABLE_FREQUENTS
  local tSort = Arrange(tCache, "Used"); if(not tSort) then
    LogInstance("Arrange cache mismatch "..GetReport(iCnt,vCnt)); return nil end
  table.Empty(frUsed); frUsed.Size = 0; frUsed.Need = iCnt
  for iD = tSort.Size, (tSort.Size - iCnt + 1), -1 do
    local oRec = tSort[iD] -- Index arranged record ID
    if(oRec) then oRec = oRec.Rec -- Jump over to the record
      if(istable(oRec)) then
        if(oRec and oRec.Size and oRec.Size > 0) then
          if(not oRec.Post) then -- Initialized. Not yet picked
            local nT = (tmNow - (tonumber(oRec.Used) or 0))
            local tD = {oRec.Slot, oRec.Type, oRec.Name, oRec.Size}
            frUsed.Size = (frUsed.Size + 1) -- Increment size
            table.insert(frUsed, {Time = nT, Data = tD})
          end -- Time and panel data has been stored and passed
        else LogInstance("Piece slot missing "..GetReport(iCnt, vCnt, oRec.Slot)) end
      else LogInstance("Space type mismatch "..GetReport(iCnt, vCnt, type(oRec))) end
    else break end -- Nothing else left to process
  end -- Return only when at least one record is found
  if(frUsed.Size > 0) then return frUsed end
  LogInstance("Array not available "..GetReport(iCnt,vCnt)); return nil
end

function SetListViewRowClipboard(pnListView)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(pnListView)) then
    LogInstance("Base panel invalid"); return end
  local nID, pnRow = pnListView:GetSelectedLine()
  if(not (nID and nID > 0 and pnRow)) then return "" end
  local sD = (OPSYM_VERTDIV or "|")
        sD = tostring(sD):sub(1, 1) -- First symbol
  local iSize, tP = #pnListView.Columns, {}
  for iD = 1, iSize do
    table.insert(tP, pnRow:GetColumnText(iD))
    if(iD < iSize) then table.insert(tP, sD) end
  end; SetClipboardText(table.concat(tP))
end

function SetListViewBoxClipboard(pnListView, nX, nY)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(pnListView)) then
    LogInstance("Base panel invalid"); return end
  local nID, pnRow = pnListView:GetSelectedLine()
  if(not (nID and nID > 0 and pnRow)) then return "" end
  local cC, mX, mY = 0, input.GetCursorPos()
  local nX, nY = (tonumber(nX) or mX), (tonumber(nY) or mY)
  local cX, cY = pnListView:ScreenToLocal(nX, nY)
  while(cX > 0) do cC = (cC + 1)
    cX = (cX - pnListView:ColumnWidth(cC)) end
  SetClipboardText(pnRow:GetColumnText(cC))
end

function SetComboBoxClipboard(pnCombo)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(pnCombo)) then
    LogInstance("Base panel invalid"); return end
  local sV = pnCombo:GetValue()
  local iD = pnCombo:GetSelectedID()
  local sT = pnCombo:GetOptionText(iD)
  local sS = GetEmpty(sT, nil, sV, MISS_NOAV)
  SetClipboardText(sS)
end

function SetComboBoxList(cPanel, sVar)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  local tSet = MENV["ARRAY_"..sVar:upper()]
  if(IsHere(tSet)) then
    local tSkin, sTool = cPanel:GetSkin(), TOOLNAME_NL
    local sKey, sNam, bExa = GetNameExp(sVar)
    local sBase = (bExa and sNam or ("tool."..sTool.."."..sNam))
    local sName, sDiv = GetAsmConvar(sVar, "NAM"), OPSYM_DIVIDER
    local sMenu, sTtip = language.GetPhrase(sBase.."_con"), language.GetPhrase(sBase)
    pItem = cPanel:ComboBox(sMenu, sName)
    pItem:SetSortItems(false); pItem:Dock(GENV . TOP); pItem:SetTall(25)
    pItem:SetTooltip(sTtip); pItem:UpdateColours(tSkin)
    pItem:SetValue(GetAsmConvar(sVar, "STR"))
    pItem.DoRightClick = function(pnSelf)
      SetComboBoxClipboard(pnSelf)
    end -- Copy the combo box content shown
    pItem.OnSelect = function(pnSelf, nInd, sVal, anyData)
      SetAsmConvar(nil, sVar, anyData)
    end -- Apply the setting to the specified variable
    for iD = 1, #tSet do local sI = tSet[iD]
      local sIco = ToIcon(sNam..sDiv..sI:lower())
      local sPrv = (sBase..sDiv..sI:lower())
      pItem:AddChoice(language.GetPhrase(sPrv), sI, false, sIco)
    end
  else LogInstance("Missing "..GetReport(sVar)) end
end

function SetButton(cPanel, sVar)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  local tConv, sTool = STORE_CONVARS, TOOLNAME_NL
  local sKey, sNam, bExa = GetNameExp(sVar)
  local sBase = (bExa and sNam or ("tool."..sTool.."."..sNam))
  local sMenu, sTtip = language.GetPhrase(sBase.."_con"), language.GetPhrase(sBase)
  local pItem = cPanel:Button(sMenu, sKey); pItem:SetTooltip(sTtip)
  return pItem
end

function SetNumSlider(cPanel, sVar, vDig, vMin, vMax, vDev)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  local nMin, nMax, nDev = tonumber(vMin), tonumber(vMax), tonumber(vDev)
  local sTool, tConv = TOOLNAME_NL, STORE_CONVARS
  local sKey, sNam, bExa, nDum = GetNameExp(sVar)
  local sBase = (bExa and sNam or ("tool."..sTool.."."..sNam))
  local iDig = math.floor(math.max(tonumber(vDig) or 0, 0))
  -- Read minimum value form the first available
  if(not IsHere(nMin)) then nMin, nDum = GetBorder(sKey)
    if(not IsHere(nMin)) then nMin = GetAsmConvar(sVar, "MIN")
      if(not IsHere(nMin)) then -- Minimum bound is not located
        nMin = -math.abs(2 * math.floor(GetAsmConvar(sVar, "FLT")))
        LogInstance("(L) Miss "..GetReport(sKey))
      else LogInstance("(L) Cvar "..GetReport(sKey, nMin)) end
    else LogInstance("(L) List "..GetReport(sKey, nMin)) end
  else LogInstance("(L) Args "..GetReport(sKey, nMin)) end
  -- Read maximum value form the first available
  if(not IsHere(nMax)) then nDum, nMax = GetBorder(sKey)
    if(not IsHere(nMax)) then nMax = GetAsmConvar(sVar, "MAX")
      if(not IsHere(nMax)) then -- Maximum bound is not located
        nMax = math.abs(2 * math.ceil(GetAsmConvar(sVar, "FLT")))
        LogInstance("(H) Miss "..GetReport(sKey))
      else LogInstance("(H) Cvar "..GetReport(sKey, nMax)) end
    else LogInstance("(H) List "..GetReport(sKey, nMax)) end
  else LogInstance("(H) Args "..GetReport(sKey, nMax)) end
  -- Read default value form the first available
  if(not IsHere(nDev)) then nDev = tConv[sKey]
    if(not IsHere(nDev)) then nDev = GetAsmConvar(sVar, "DEF")
      if(not IsHere(nDev)) then nDev = nMin + ((nMax - nMin) / 2)
        LogInstance("(D) Miss "..GetReport(sKey))
      else LogInstance("(D) Cvar "..GetReport(sKey, nDev)) end
    else LogInstance("(D) List "..GetReport(sKey, nDev)) end
  else LogInstance("(D) Args "..GetReport(sKey, nDev)) end
  -- Create the slider control using the min, max and default
  local sMenu, sTtip = language.GetPhrase(sBase.."_con"), language.GetPhrase(sBase)
  local pItem = cPanel:NumSlider(sMenu, sKey, nMin, nMax, iDig)
  pItem:SetTooltip(sTtip); pItem:SetDefaultValue(nDev); return pItem
end

function SetButtonSlider(cPanel, sVar, nMin, nMax, nDec, tBtn)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  local tSkin = cPanel:GetSkin()
  local tConv, sTool = STORE_CONVARS, TOOLNAME_NL
  local syDis, syRev = OPSYM_DISABLE, OPSYM_REVISION
  local sKey, sNam, bExa = GetNameExp(sVar)
  local sBase = (bExa and sNam or ("tool."..sTool.."."..sNam))
  local pPanel = vgui.Create("DAsmInSliderButton", cPanel); if(not IsValid(pPanel)) then
    LogInstance("Base invalid"); return nil end
  pPanel:SetParent(cPanel)
  pPanel:SetSlider(sKey, language.GetPhrase(sBase.."_con"), language.GetPhrase(sBase))
  pPanel:Configure(nMin, nMax, tConv[sKey], nDec)
  for iD = 1, #tBtn do
    local vBtn = tBtn[iD] -- Button info
    local sTxt = tostring(vBtn.N or syDis):Trim()
    local sTip = tostring(vBtn.T or syDis):Trim()
    if(sTip:sub(1,1) == syRev) then
      sTip = language.GetPhrase(sBase.."_bas"..sTxt)
    elseif(IsDisable(sTip)) then
      sTip = language.GetPhrase("tool."..sTool..".buttonas"..sTxt)
    end
    if(sTxt:sub(1,1) == syRev) then
      local sVam = sTxt:sub(2,-1)
      if(tonumber(sVam)) then
        local nAmt = (tonumber(sVam) or 0)
        if(not vBtn.L) then
          vBtn.L = function(pB, pS, nS) pS:SetValue(-nAmt) end
        end
        if(not vBtn.R) then
          vBtn.R = function(pB, pS, nS) pS:SetValue(nAmt) end
        end
        sTip = language.GetPhrase("tool."..sTool..".buttonas"..syRev).." "..nAmt
      elseif(sVam == "D") then
        if(not vBtn.L) then
          vBtn.L = function(pB, pS, nS) pS:SetValue(pS:GetDefaultValue()) end
        end
        if(not vBtn.R) then
          vBtn.R = function(pB, pS, nS) SetClipboardText(pS:GetDefaultValue()) end
        end
      elseif(sVam == "M") then
        if(not vBtn.L) then
          vBtn.L = function(pB, pS, nS) pS:SetValue(tonumber(CLIPBOARD_TEXT) or 0) end
        end
        if(not vBtn.R) then
          vBtn.R = function(pB, pS, nS) SetClipboardText(nS); CLIPBOARD_TEXT = nS end
        end
      end
    elseif(sTxt == "+/-") then
      if(not vBtn.L) then
        vBtn.L = function(pB, pS, nS) pS:SetValue(-nS) end
      end
      if(not vBtn.R) then
        vBtn.R = function(pB, pS, nS) pS:SetValue(math.Remap(nS, pS:GetMin(), pS:GetMax(), pS:GetMax(), pS:GetMin())) end
      end
    elseif(sTxt == "<>") then
      if(not vBtn.L) then
        vBtn.L = function(pB, pS, nS) pS:SetValue(GetSnap(nS,-GetAsmConvar("incsnpang","FLT"))) end
      end
      if(not vBtn.R) then
        vBtn.R = function(pB, pS, nS) pS:SetValue(GetSnap(nS, GetAsmConvar("incsnpang","FLT"))) end
      end
    end
    pPanel:SetButton(sTxt, sTip)
    pPanel:SetAction(vBtn.L, vBtn.R)
  end
  pPanel:SetDelta(1, 8)
  pPanel:SetPadding(0, 0)
  pPanel:IsAutoResize(true, false)
  pPanel:Dock(GENV . TOP)
  pPanel:SizeToChildren(true, false)
  pPanel:SizeToContentsY()
  pPanel:InvalidateChildren()
  pPanel:UpdateColours(tSkin)
  pPanel:ApplySchemeSettings()
  pPanel:SetWide(260)
  pPanel:UpdateView()
  cPanel:AddItem(pPanel)
  return pPanel
end

function SetCheckBox(cPanel, sVar)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  local sTool, sKey, sNam, bExa = TOOLNAME_NL, GetNameExp(sVar)
  local sBase = (bExa and sNam or ("tool."..sTool.."."..sNam))
  local sMenu, sTtip = language.GetPhrase(sBase.."_con"), language.GetPhrase(sBase)
  local pItem = cPanel:CheckBox(sMenu, sKey)
  pItem:SetTooltip(sTtip); return pItem
end

--[[
 * Adds a get/set custom function to a given object
 * cPanel > Any valid panel that has a data table
]]
function SetCustomAccessors(cPanel)
  if(SERVER) then
    LogInstance("Base panel server"); return end
  if(not IsValid(cPanel)) then
    LogInstance("Base panel invalid"); return end
  function cPanel:SetCustom(sK, sV)
    if(not IsHere(sK)) then return end
    local tD = self[NAME_LIBRARY] -- Custom storage
    if(not tD) then tD = {}; self[NAME_LIBRARY] = tD end
    tD[sK] = sV -- Set the value to whatever
  end
  function cPanel:GetCustom(sK)
    if(not IsHere(sK)) then return nil end
    local tD = self[NAME_LIBRARY] -- Index the panel
    if(not IsHere(tD)) then return nil end
    return tD[sK]
  end
end

--[[
 * Moves the entity so that the hit position is not mass center
 * Set the oEnt's angles first so it can be placed correctly
]]
function SetCenter(oEnt, vPos, aAng, nX, nY, nZ)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity Invalid"); return Vector(0,0,0) end
  oEnt:SetPos(vPos); oEnt:SetAngles(aAng)
  local vCen, vMin = oEnt:OBBCenter(), oEnt:OBBMins()
        vCen:Negate() -- Adjust only X and Y
  local nCX, nCY, nCZ = vCen:Unpack()
        nCX, nCY, nCZ = (nCX + nX), (nCY - nY), (nZ - vMin.z)
  vCen:SetUnpacked(nCX, nCY, nCZ)
  vCen:Rotate(aAng); vCen:Add(vPos); oEnt:SetPos(vCen)
  return vCen -- Returns X-Y OBB centered model
end

--[[
 * Flips an entity across a world coordinate system
 * oEnt  > Base entity being flipped
 * wOvr > Coordinate system world origin
 * aOvr > Coordinate system world orientation
 * bPan > True to flip on a plane otherwise inverse
]]
function GetTransformOver(oEnt, wOvr, aOvr, bPan)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity Invalid"); return Vector(), Angle() end
  local ePos, eAng = oEnt:GetPos(), oEnt:GetAngles()
  local vPos, aAng = WorldToLocal(ePos, eAng, wOvr, aOvr)
  vPos:Negate(); if(bPan) then vPos.z = -vPos.z end
  aAng:RotateAroundAxis(VEC_UP, MAX_ROTATION / 2)
  return LocalToWorld(vPos, aAng, wOvr, aOvr)
end

function IsPhysTrace(Trace)
  if(not Trace) then return false end
  if(not Trace.Hit) then return false end
  if(Trace.HitWorld) then return false end
  local eEnt = Trace.Entity
  if(not eEnt) then return false end
  if(not eEnt:IsValid()) then return false end
  local pEnt = eEnt:GetPhysicsObject()
  if(not pEnt) then return false end
  if(not pEnt:IsValid()) then return false end
  return true
end

function SnapReview(ivPoID, ivPnID, ivMaxN)
  local iMaxN = (tonumber(ivMaxN) or 0)
  local iPoID = (tonumber(ivPoID) or 0)
  local iPnID = (tonumber(ivPnID) or 0)
  if(iMaxN <= 0) then return 1, 2 end
  if(iPoID <= 0) then return 1, 2 end
  if(iPnID <= 0) then return 1, 2 end
  if(iPoID  > iMaxN) then return 1, 2 end
  if(iPnID  > iMaxN) then return 1, 2 end -- One active point
  if(iPoID == iPnID) then return 1, 2 end
  return iPoID, iPnID
end

function SwitchID(vID,vDir,oRec)
  local stPOA, ID = LocatePOA(oRec,vID); if(not IsHere(stPOA)) then
    LogInstance("ID missing "..GetReport(vID)); return 1 end
  local nDir = math.floor(tonumber(vDir) or 0)
  local iDir = (((nDir > 0) and 1) or ((nDir < 0) and -1) or 0)
  if(iDir == 0) then LogInstance("Direction mismatch"); return ID end
  local nC = (ID + iDir) % oRec.Size -- Reminder of ID increment
  local ID = (nC == 0) and oRec.Size or nC -- Zero default to size
  local stPOA = LocatePOA(oRec,ID); if(not IsHere(stPOA)) then
    LogInstance("Offset missing "..GetReport(ID)); return 1 end
  return ID
end

function GetPointElevation(oEnt,ivPoID)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity Invalid"); return nil end
  local sModel = oEnt:GetModel() -- Read the model
  local hdRec = CacheQueryPiece(sModel); if(not IsHere(hdRec)) then
    LogInstance("Record missing "..GetReport(sModel)); return nil end
  local hdPnt, iPoID = LocatePOA(hdRec,ivPoID); if(not IsHere(hdPnt)) then
    LogInstance("POA missing "..GetReport(ivPoID, sModel)); return nil end
  if(not (hdPnt.O and hdPnt.A)) then
    LogInstance("Transform missing "..GetReport(ivPoID, sModel)); return nil end
  local aA, vV, vOBB = Angle(), Vector(), oEnt:OBBMins()
  aA:SetUnpacked(hdPnt.A:Get()); aA:RotateAroundAxis(aA:Up(), 180)
  vV:SetUnpacked(hdPnt.O:Get()); vOBB:Sub(vV); BasisVector(vOBB, aA)
  return math.abs(vOBB.z)
end

--[[
 * Creates a basis instance for entity-related operations
 * The instance is invisible and cannot be hit by traces
 * By default spawns at origin and angle {0,0,0}
 * sModel > The model to use for creating the entity
 * vPos   > Custom position for the placeholder ( zero if none )
 * aAng   > Custom angles for the placeholder ( zero if none )
]]
function NewEntityNone(sModel, vPos, aAng) local eNone
  if(not IsModel(sModel)) then return nil end
  if(SERVER) then eNone = ents.Create(ENTITY_DEFCLASS)
  elseif(CLIENT) then eNone = ents.CreateClientProp(sModel) end
  if(not (eNone and eNone:IsValid())) then
    LogInstance("Entity invalid "..GetReport(sModel)); return nil end
  local vPos = Vector(vPos or VEC_ZERO)
  local aAng =  Angle(aAng or ANG_ZERO)
  eNone:SetPos(vPos); eNone:SetAngles(aAng)
  eNone.DoNotDuplicate = true -- Disable duping
  eNone:SetCollisionGroup(GENV . COLLISION_GROUP_NONE)
  eNone:SetSolid(GENV . SOLID_NONE); eNone:SetMoveType(GENV . MOVETYPE_NONE)
  eNone:SetNotSolid(true); eNone:SetNoDraw(true); eNone:SetModel(sModel)
  LogInstance("Create "..GetReport(eNone:EntIndex(),sModel)); return eNone
end

--[[
 * Extracts an attachment as AngPos structure when provided with an ID
 * This function is used to populate POA structures on entity spawn
 * vSrc   > The model source which we must extract the attachments for
 * sID    > Attachment ID any/string being used for the extraction
 * Returns the position and angle transform table POA attachment
]]
function GetAttachmentByID(vSrc, sID)
  if(not IsHere(sID)) then -- No need to extract when no ID is provided
    LogInstance("Index empty "..GetReport(sID, vSrc)); return nil end
  local sID, eBase, sSrc = tostring(sID) if(IsBlank(sID)) then
    LogInstance("Index missing "..GetReport(sID, vSrc)); return nil end
  if(isstring(vSrc)) then -- Source is a model path
    sSrc = vSrc; if(not IsModel(sSrc)) then
      LogInstance("[S] Source mismatch "..GetReport(sID, sSrc)); return nil, sSrc end
    eBase = ENTITY_TRANSFORMPOA -- Use transform entity
    if(eBase and eBase:IsValid()) then -- Valid basis entity then
      if(eBase:GetModel() ~= sSrc) then eBase:SetModel(sSrc)
        LogInstance("[S] Source update "..GetReport(eBase:EntIndex(), sID, sSrc)) end
    else -- If there is no basis need to create one for attachment extraction
      eBase = NewEntityNone(sSrc); if(not (eBase and eBase:IsValid())) then
        LogInstance("[S] Creation error "..GetReport(sID, sSrc)); return nil, sSrc end
      ENTITY_TRANSFORMPOA = eBase -- Register the entity transform basis
    end -- Transfer the data from the transform attachment location
  elseif(isnumber(vSrc)) then
    local iSrc = math.floor(vSrc); if(iSrc <= 0) then
      LogInstance("[N] Index invalid "..GetReport(sID, vSrc, iSrc)); return nil, sSrc end
    local eSrc = Entity(iSrc); if(not (eSrc and eSrc:IsValid())) then
      LogInstance("[N] Entity invalid "..GetReport(sID, eSrc)); return nil, sSrc end
    eBase, sSrc = eSrc, eSrc:GetModel(); if(not isstring(sID)) then
      LogInstance("[N] Index mismatch "..GetReport(sID, sSrc)); return nil, sSrc end
  elseif(isentity(vSrc)) then -- Assume the source is an entity already spawned use it instead
    if(not (vSrc and vSrc:IsValid())) then
      LogInstance("[E] Entity invalid "..GetReport(sID, vSrc)); return nil, sSrc end
    eBase, sSrc = vSrc, vSrc:GetModel(); if(not isstring(sID)) then
      LogInstance("[E] Index mismatch "..GetReport(sID, sSrc)); return nil, sSrc end
  elseif(isfunction(vSrc)) then
    local bS, fSrc, fID = pcall(vSrc, sID); if(not bS) then
      LogInstance("[F] Routine invalid "..GetReport(sID, vSrc, fSrc)); return nil, sSrc end
    if(not IsHere(fSrc)) then -- There is nothing to extract from an empty value
      LogInstance("[F] Results missing "..GetReport(sID, vSrc)); return nil, sSrc end
    return GetAttachmentByID(fSrc, (IsHere(fID) and fID or sID))
  elseif(istable(vSrc)) then local tSrc, tID = vSrc[1], vSrc[2] -- Try the array keys
     -- Handle various table key here. Use for whatever. Extract and validate the index
    tSrc, tID = (IsHere(tSrc) and tSrc or vSrc.SRC)   , ((IsHere(tID) and isstring(tID)) and tID or vSrc.ID)
    tSrc, tID = (IsHere(tSrc) and tSrc or vSrc.Source), ((IsHere(tID) and isstring(tID)) and tID or vSrc.Index)
    tSrc, tID = (IsHere(tSrc) and tSrc or vSrc.Entity), ((IsHere(tID) and isstring(tID)) and tID or vSrc.Point)
    -- Make sure to validate the index before passing to the next stage
    tID = ((IsHere(tID) and isstring(tID)) and tID or sID); return GetAttachmentByID(tSrc, tID)
  else -- Assume the source is not supported when it is not explicitly developed
    LogInstance("[X] Source invalid "..GetReport(vSrc, sID)); return nil, sSrc
  end -- When there is no need for recursive source extraction calls return current
  local mID = eBase:LookupAttachment(sID); if(not isnumber(mID)) then
    LogInstance("Lookup invalid ID "..GetReport(sID, sSrc)); return nil, sSrc end
  local mTOA = eBase:GetAttachment(mID); if(not IsHere(mTOA)) then
    LogInstance("Data missing ID "..GetReport(mID, sID, sSrc)); return nil, sSrc end
  LogInstance("Extract "..GetReport(sID, mTOA.Pos, mTOA.Ang))
  return mTOA, sSrc -- The function must return transform table
end

--[[
 * Locates an active point on the piece offset cache record.
 * This function is used to check the correct offset and return it.
 * It also returns the normalized active point ID if needed
 * Updates current record origin and angle when they use attachments
 * oRec   > Record structure of a track piece stored in the cache
 * ivPoID > The POA offset ID to be checked and located
 * Returns a cache record and the converted to number offset ID
]]
function LocatePOA(oRec, ivPoID)
  if(not oRec) then LogInstance("Missing record"); return nil end
  local sMo, tOffs = oRec.Slot, oRec.Offs; if(not tOffs) then
    LogInstance("Missing offsets for "..GetReport(oRec.Slot)); return nil end
  local iPoID = tonumber(ivPoID); if(iPoID) then iPoID = math.floor(iPoID)
    else LogInstance("ID mismatch "..GetReport(ivPoID)); return nil end
  local stPOA = tOffs[iPoID]; if(not IsHere(stPOA)) then
    LogInstance("Missing ID "..GetReport(iPoID, oRec.Slot)); return nil end
  if(oRec.Post) then oRec.Post = nil -- Transforming has started
    for ID = 1, oRec.Size do -- Loop trough all the points and process DB spawn
      local tPOA = tOffs[ID] -- Extract current offset and localize raw values
      local oP, oO, oA = tPOA.P, tPOA.O, tPOA.A -- POA object pointers
      local sP, sO, sA = oP:Raw(), oO:Raw(), oA:Raw() -- POA raw values
      if(sO) then oO:Decode(sO, sMo, "Pos") end -- Process origin on this slot
      if(sA) then oA:Decode(sA, sMo, "Ang") end -- Process angle on this slot
      if(sP) then oP:Decode(sP, sMo, "Pos", oO:Get()) end -- Defaults to origin
      LogInstance("Spawn "..GetReport(ID, oP:String(), oO:String(), oA:String()))
    end -- Loop and transform all the POA configuration at once. Game model slot will be taken
  end; return stPOA, iPoID
end

function RegisterPOA(stData, vID, sP, sO, sA)
  local sNu = MISS_NOSQL; if(not stData) then
    LogInstance("Cache record invalid"); return nil end
  local iID = tonumber(vID); if(not IsHere(iID)) then
    LogInstance("Offset ID mismatch "..GetReport(vID)); return nil end
  local sP = (sP or sNu); if(not isstring(sP)) then
    LogInstance("Point mismatch "..GetReport(sP)); return nil end
  local sO = (sO or sNu); if(not isstring(sO)) then
    LogInstance("Origin mismatch "..GetReport(sO)); return nil end
  local sA = (sA or sNu); if(not isstring(sA)) then
    LogInstance("Angle mismatch "..GetReport(sA)); return nil end
  LogInstance("Store "..GetReport(iID, sP, sO, sA, stData.Slot))
  if(not stData.Offs) then if(iID ~= 1) then
    LogInstance("Mismatch ID "..GetReport(iID, stData.Slot)); return nil end
    stData.Offs = {}; stData.Post = true -- Mark post-process on spawn
  end
  local tOffs = stData.Offs; if(tOffs[iID]) then
    LogInstance("Exists ID "..GetReport(iID)); return tOffs
  else -- The offset ID does not exists so create one
    if((iID > 1) and (not tOffs[iID - 1])) then
      LogInstance("Scatter ID "..GetReport(iID)); return nil end
    tOffs[iID] = {}; tOffs = tOffs[iID] -- Allocate a local offset index
    tOffs.P = NewPOA(); tOffs.P:Set(); tOffs.P:Raw(sP)
    tOffs.O = NewPOA(); tOffs.O:Set(); tOffs.O:Raw(sO)
    tOffs.A = NewPOA(); tOffs.A:Set(); tOffs.A:Raw(sA)
  end; return tOffs -- On success return the populated POA offset
end

function Arrange(tSrc, vPrn, ...)
  local tC = (istable(vPrn) and vPrn or {vPrn, ...})
  local tS, fS, fN = {Size = 0}; tC.Size = #tC
  if(IsEmpty(tSrc)) then return tS end
  for key, rec in pairs(tSrc) do -- Scan the entire table
    tS.Size = tS.Size + 1 -- Allocate key/record and store
    table.insert(tS, {Key = key, Rec = rec}) -- New table
  end -- The table keys are converted to integers
  if(istable(tS[1].Rec)) then -- Data is table
    if(tC.Size > 0) then fN = "SDAT" -- Column names provided
      fS = function(u, v) return VCOMPARE_SDAT(u, v, tC) end
    else fS, fN = VCOMPARE_SKEY, "SKEY" end
  else fS, fN = VCOMPARE_SREC, "SREC" end
  local bS, sE = pcall(table.sort, tS, fS); if(not bS) then
    LogInstance("Error: "..GetReport(fN, sE)); return nil end
  return tS -- Arranged successfully and return array pointer
end

------------- VARIABLE INTERFACES --------------

--[[
 * Returns a string term whenever it is missing or disabled
 * If these conditions are not met the function returns missing token
 * sBas > The string to check whenever it is disabled or missing
 * fEmp > Defines that the value is to be replaced by something else
 * ...  > When missing acts like empty check otherwise picks a value
]]
function GetEmpty(sBas, fEmp, ...)
  local sS, fE = tostring(sBas or ""), fEmp -- Default to string
  -- Use default empty definition when one not provided
  if(not fE) then fE = EMPTYSTR_BNDX end
  local bS, oS = pcall(fE, sS); if(not bS) then
    LogInstance("Error "..GetReport(sS, oS)) end
  local iC = select("#", ...) -- Arguments count
  if(iC == 0) then return oS, sS end -- Empty check only
  if(not oS) then return sS end -- Base is not empty
  local sM, tV = MISS_NOAV, {...}
  for iD = 1, iC do -- Check all arguments for a value
    local sS = tostring(tV[iD] or "") -- Default to string
    local bS, oS = pcall(fE, sS); if(not bS) then
      LogInstance("Error "..GetReport(iD, sS, oS)) end
    if(not oS) then return sS end
  end; return sM
end

--[[
 * Manages the type column fro the tables that support it
 * oTyp > Content type to be configured when missed returns default
 * fCat > Category manager. The function must take only one parameter
 *        that is the model. It should spit:
 * [1] > Category string or category table of strings (mandatory)
 * [2] > Override the track piece name when building the tree (optional)
 *   table  > A table with category strings. Ones that have @ are checked with
 *            a higher priority than the others [Modular City Street]
 *   string > Provided by the user and compiled. Called to populate categories
 *    function(m) Do some stuff; return r, n end [SProps]
 *   number : Takes the the given count of folder names when available
 *    [1] > The folder count that will be taken relative to base
 *    [2] > The actual base folder must be trimmed from the path
 *    "models/tracks/high/25a.mdl" : 2, "models" > {tracks, high}
 * Other manager types are not supported as the function text is needed
]]
function Categorize(oTyp, fCat, ...)
  local oBeu, tCat = GetBeautify(), TABLE_CATEGORIES
  if(not IsHere(oTyp)) then -- No category then read the contents
    local sTyp = tostring(DEFAULT_TYPE or ""):Trim()
    local tTyp = (tCat and tCat[sTyp] or nil)
    return sTyp, (tTyp and tTyp.Txt), (tTyp and tTyp.Cmp)
  else -- Category is provided. Update the default
    oBeu:SetRule(); DEFAULT_TYPE = tostring(oTyp)
    if(SERVER) then return end -- The server must bail out right here
    local sTyp, tTyp = tostring(DEFAULT_TYPE or ""):Trim()
    if(isstring(fCat)) then
      tTyp = (tCat[sTyp] or {}); tCat[sTyp] = tTyp; tTyp.Txt = fCat
    elseif(istable(fCat)) then local tArg, tTxt = {...}, {}
      local sTr = OPSYM_REVISION -- Trigger
      local sSe = OPSYM_DIRECTORY -- Separator
      tTyp = (tCat[sTyp] or {}); tCat[sTyp] = tTyp
      table.insert(tTxt, "function(m) local o = {}\n")
      table.insert(tTxt, "local function setBranch(v, p, b, q)\n")
      table.insert(tTxt, "  if(v:find(p)) then\n")
      table.insert(tTxt, "    local e = v:gsub(\"%W*\"..p..\"%W*\", \"_\")\n")
      table.insert(tTxt, "    if(b and o.M) then return e end\n")
      table.insert(tTxt, "    if(b and not o.M) then o.M = true end\n")
      table.insert(tTxt, "    table.insert(o, (q or p)); return e\n")
      table.insert(tTxt, "  end; return v\n")
      table.insert(tTxt, "end\n")
      table.insert(tTxt, "local r = m:gsub(\"")
      table.insert(tTxt, tostring(tArg[1] or ""))
      table.insert(tTxt, "\",\"\"):gsub(\"%.mdl$\",\"\");")
      for iD = 1, #fCat do
        local tV = sSe:Explode(fCat[iD])
        local sR = tostring(tV[2] and GetConcat("\"", tV[2], "\"") or nil)
        if(tV[1]:sub(1,1) == sTr) then tV[1] = tV[1]:sub(2,-1)
          table.insert(tTxt, "\nr = setBranch(r, \"")
          table.insert(tTxt, tostring(tV[1]))
          table.insert(tTxt, GetConcat("\", true, ", sR, ")"))
        else
          table.insert(tTxt, "\nr = setBranch(r, \"")
          table.insert(tTxt, tostring(tV[1]))
          table.insert(tTxt, GetConcat("\", false, ", sR, ")"))
        end
      end
      table.insert(tTxt, "\no.M = nil; return o, r:gsub(\"^_+\", \"\")")
      table.insert(tTxt, ":gsub(\"_+$\", \"\"):gsub(\"_+\", \"_\") end")
      tTyp.Txt = table.concat(tTxt)
    elseif(isnumber(fCat)) then local tArg, tTxt = {...}, {}
      tTyp = (tCat[sTyp] or {}); tCat[sTyp] = tTyp
      table.insert(tTxt, "function(m)")
      table.insert(tTxt, "\n  local n = math.floor(tonumber(")
      table.insert(tTxt, fCat); table.insert(tTxt, ") or 0)")
      table.insert(tTxt, "\n  local m = m:gsub(\"")
      table.insert(tTxt, tostring(tArg[1] or ""))
      table.insert(tTxt, "\", \"\")\n")
      table.insert(tTxt, "  local m = m:match(\"^/*(.-)/*$\") or m\n")
      for i = 2, #tArg do local aP, aN = tArg[i], tArg[i+1]
        if(aP and aN) then
           table.insert(tTxt, "\n  local m = m:gsub(\"")
           table.insert(tTxt, aP); table.insert(tTxt, "\", \"")
           table.insert(tTxt, aN); table.insert(tTxt, "\")\n")
        end
      end
      table.insert(tTxt, "  local t, x = {n = 0}, m:find(\"/\", 1, true)\n")
      table.insert(tTxt, "  while(x and x > 0) do\n")
      table.insert(tTxt, "    t.n = t.n + 1; t[t.n] = m:sub(1, x-1)\n")
      table.insert(tTxt, "    m = m:sub(x+1, -1); x = m:find(\"/\", 1, true)\n")
      table.insert(tTxt, "  end; m = m:gsub(\"%.mdl$\",\"\")\n")
      table.insert(tTxt, "  if(n == 0) then return t, m end; local a = math.abs(n)\n")
      table.insert(tTxt, "  if(a > t.n) then return t, m end; local s = #t-a\n")
      table.insert(tTxt, "  if(n < 0) then for i = 1, a do t[i] = t[i+s] end end\n")
      table.insert(tTxt, "  while(s > 0) do table.remove(t); s = s - 1 end\n")
      table.insert(tTxt, "  return t, m\n")
      table.insert(tTxt, "end"); tTyp.Txt = table.concat(tTxt)
    end
    if(tTyp) then
      LogInstance("Name "..GetReport(oTyp, type(fCat), ...))
      tTyp.Cmp = CompileString(GetConcat("return (", tTyp.Txt, ")"), sTyp)
      local bS, vO = pcall(tTyp.Cmp); if(not bS) then
        LogInstance("Error "..GetReport(oTyp, type(fCat), vO)); return nil end
      tTyp.Cmp = vO; return sTyp, tTyp.Txt, tTyp.Cmp
    else
      LogInstance("Skip "..GetReport(oTyp, type(fCat), ...)); return nil
    end
  end
end

------------------------- PLAYER -----------------------------------

function GetPlayerSpot(oPly, sKey)
  if(not IsPlayer(oPly)) then
    LogInstance("Invalid "..GetReport(oPly, sKey)); return nil end
  if(not isstring(sKey)) then
    LogInstance("Invalid "..GetReport(oPly, sKey)); return nil end
  local stSpot = libPlayer[oPly]
  if(not IsHere(stSpot)) then
    libPlayer[oPly] = {}; stSpot = libPlayer[oPly]
    LogInstance("Player "..GetReport(oPly, sKey))
  end
  local stData = stSpot[sKey]
  if(not IsHere(stData)) then
    stSpot[sKey] = {}; stData = stSpot[sKey]
    LogInstance("Data "..GetReport(oPly, sKey))
  end; return stData
end

function SetCacheSpawn(stData)
  local stSpawn, iD = STRUCT_SPAWN, 1
  while(stSpawn[iD]) do local tSec, iK = stSpawn[iD], 1
    while(tSec[iK]) do local def = tSec[iK]
      local key = tostring(def[1] or "") -- Table key
      local typ = tostring(def[2] or ""):upper() -- Type
      local inf = tostring(def[3] or "") -- Key information
      if    (typ == "VEC") then stData[key] = Vector()
      elseif(typ == "ANG") then stData[key] = Angle()
      elseif(typ == "MTX") then stData[key] = Matrix()
      elseif(typ == "RDB") then stData[key] = nil
      elseif(typ == "NUM") then stData[key] = 0
      else LogInstance("Spawn skip "..GetReport(key,typ,inf))
      end; iK = iK + 1 -- Update members count
    end; iD = iD + 1 -- Update categories count
  end; return stData
end

function GetCacheSpawn(oPly, tDat)
  if(tDat) then -- When data spot is forced from user
    local stData = tDat; if(not istable(stData)) then
      LogInstance("Invalid "..GetReport(oPly, tDat)); return nil end
    if(IsEmpty(stData)) then
      stData = SetCacheSpawn(stData)
      LogInstance("Populate "..GetReport(oPly, tDat))
    end; return stData
  else -- Use internal data spot
    local stData = GetPlayerSpot(oPly, "SPAWN"); if(not IsHere(stData)) then
      LogInstance("Spot missing "..GetReport(oPly, tDat)); return nil end
    if(IsEmpty(stData)) then
      stData = SetCacheSpawn(stData)
      LogInstance("Allocate "..GetReport(oPly, tDat))
    end; return stData
  end
end

function CacheClear(oPly, bNow)
  if(not IsPlayer(oPly)) then
    LogInstance("Invalid "..GetReport(oPly)); return false end
  local stSpot = libPlayer[oPly]; if(not IsHere(stSpot)) then
    LogInstance("Clean"); return true end
  if(SERVER) then
    local qT = GetQueue("THINK")
    if(qT) then qT:GetBusy()[oPly] = nil end
  end; local cT = HOVER_TRIGGER
  if(cT and cT[oPly]) then cT[oPly] = nil end
  libPlayer[oPly] = nil; if(bNow) then collectgarbage() end
  return true
end

--[[
 * Used for scaling hit position circle
 * oPly > Player the radius is scaled for
 * vHit > Hit position circle to be scaled
 * nSca > Radius multiplier value
]]
function GetCacheRadius(oPly, vHit, nSca)
  local stData = GetPlayerSpot(oPly, "RADIUS"); if(not IsHere(stData)) then
    LogInstance("Spot missing "..GetReport(oPly, nSca)); return nil end
  if(IsEmpty(stData)) then
    LogInstance("Allocate "..GetReport(oPly, nSca))
    stData.MAR =  (GOLDEN_RATIO * 1000)
    stData.LIM = ((GOLDEN_RATIO - 1) * 100)
  end -- Disable scaling on missing or outside
  local nMul = (tonumber(nSca) or 1)
        nMul = ((nMul <= 1 and nMul >= 0) and nMul or 1)
  local nMar, nLim = stData.MAR, stData.LIM
  local nDst = vHit:Distance(oPly:GetPos())
  if(nDst == 0) then return 0, 0, nMar, nLim end
  local nRad = math.Clamp((nMar / nDst) * nMul, 1, nLim)
  return nRad, nDst, nMar, nLim
end

function GetCacheTrace(oPly)
  local stData, nTime = GetPlayerSpot(oPly, "TRACE"), CurTime()
  if(not IsHere(stData)) then -- Failed to allocate spot
    LogInstance("Spot missing "..GetReport(oPly, nTime)); return nil end
  if(IsEmpty(stData)) then -- Define trace delta margin
    LogInstance("Allocate "..GetReport(oPly, nTime))
    stData.NXT = nTime + TRACE_MARGIN       -- Define next trace pending
    stData.DAT = util.GetPlayerTrace(oPly)  -- Get output trace data
    stData.REZ = util.TraceLine(stData.DAT) -- Make a trace
  end -- Check the trace time margin interval
  if(nTime >= stData.NXT) then
    stData.NXT = nTime + TRACE_MARGIN       -- Next trace margin
    stData.DAT = util.GetPlayerTrace(oPly)  -- Get output trace data
    stData.REZ = util.TraceLine(stData.DAT) -- Make a trace
  end; return stData.REZ
end

function GetCacheCurve(oPly)
  local stData = GetPlayerSpot(oPly, "CURVE"); if(not IsHere(stData)) then
    LogInstance("Spot missing "..GetReport(oPly, CurTime())); return nil end
  if(IsEmpty(stData)) then -- Allocate curve data
    LogInstance("Allocate "..GetReport(oPly, CurTime()))
    stData.Info  = {} -- This holds various vectors and angles and other data
    stData.Rays = {} -- Holds hashes whenever given node is an active point
    stData.Info.Pos = {Vector(), Vector()} -- Start and end positions of active points
    stData.Info.Ang = {Angle (), Angle ()} -- Start and end angles of active points
    stData.Info.UCS = {Vector(), Vector()} -- Origin and normal vector for the iteration
    stData.Info.Oro = {Vector(), Angle()}  -- Origin position and orientation injected
    stData.Info.Ors = {Vector(), Angle()}  -- Origin position and orientation start
    stData.Info.Ore = {Vector(), Angle()}  -- Origin position and orientation end
    stData.Snap  = {} -- Contains array of position and angle snap information
    stData.Node  = {} -- Contains array of node positions for the curve calculation
    stData.Norm  = {} -- Contains array of normal vector for the curve calculation
    stData.Base  = {} -- Contains array of hit positions for the curve calculation
    stData.CNode = {} -- The place where the curve nodes are stored
    stData.CNorm = {} -- The place where the curve normals are stored
    stData.Size  = 0  -- The amount of points for the primary node array
    stData.MSize = 0  -- The amount of points for node multi sampling
    stData.CSize = 0  -- The amount of points for the calculated nodes array
    stData.SSize = 0  -- The amount of points for the snaps node array
    stData.SKept = 0  -- The amount of total snap points the snaps node array
  end
  if(not stData.Size ) then stData.Size  = 0 end
  if(not stData.MSize) then stData.MSize = 0 end
  if(not stData.CSize) then stData.CSize = 0 end
  if(not stData.SSize) then stData.SSize = 0 end
  if(not stData.SKept) then stData.SKept = 0 end
  return stData
end

--[[
 * Send notification to client that something happened
 * oPly  > Player to set the notification to
 * sType > Notification type: https://wiki.facepunch.com/gmod/Enums/NOTIFY
 * sForm > Message format. All arguments are converted to strings
 * ...   > Varargs of thing to display. Must the same count as format
]]
function Notify(oPly, sType, sForm, ...)
  local nA, tA = select("#", ...), {...}
  for iA = 1, nA do tA[iA] = tostring(tA[iA]) end
  local sG = FORM_NTFGAME:format(sForm:format(unpack(tA, 1, nA)), sType)
  local sP = FORM_NTFPLAY:format(math.random(1, 4))
  if(SERVER) then
    if(not IsPlayer(oPly)) then
      LogInstance("Player invalid "..GetReport(oPly)); return false end
    oPly:SendLua(sG); oPly:SendLua(sP)
  else RunString(sG); RunString(sP) end; return true
end

function UndoCrate(vMsg)
  LABEL_UNDO = tostring(vMsg)
  undo.Create(LABEL_UNDO); return true
end

function UndoAddEntity(oEnt)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity invalid"); return false end
  undo.AddEntity(oEnt); return true
end

function UndoFinish(oPly,vMsg)
  if(not IsPlayer(oPly)) then
    LogInstance("Player invalid "..GetReport(oPly)); return false end
  oPly:EmitSound(FORM_SNAPSND:format(math.random(1, 3)))
  undo.SetCustomUndoText(LABEL_UNDO..tostring(vMsg or ""))
  undo.SetPlayer(oPly); undo.Finish(); return true
end

-------------------------- BUILDSQL ------------------------------

function GetBuilderNick(sTable)
  if(not isstring(sTable)) then
    LogInstance("Table mismatch "..GetReport(sTable)); return nil end
  local makTab = libQTable[sTable]; if(not IsHere(makTab)) then
    LogInstance("Missing table builder for "..GetReport(sTable)); return nil end
  if(not makTab:IsValid()) then
    LogInstance("Builder object invalid "..GetReport(sTable)); return nil end
  return makTab -- Return the dedicated table builder object
end

function GetBuilderID(vID)
  local nID = tonumber(vID); if(not IsHere(nID)) then
    LogInstance("ID mismatch "..GetReport(vID)); return nil end
  if(nID <= 0) then LogInstance("ID invalid "..GetReport(nID)); return nil end
  local sTable = libQTable[nID]; if(not isstring(sTable)) then
    LogInstance("Builder key missing "..GetReport(nID)); return nil end
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Builder object missing "..GetReport(nID)); return nil end
  return makTab -- Return the dedicated table builder object
end

function RunBuilderCount(fR)
  local iCnt = #libQTable; if(not isfunction(fR)) then
    LogInstance("Routine mismatch "..GetReport(fR), nil, nil, 3); return false end
  for iD = 1, iCnt do -- Execute function routine for every table class
    local makTab = GetBuilderID(iD); if(not IsHere(makTab)) then -- No table class return
      LogInstance("Missing builder "..GetReport(iD), nil, nil, 3); return false end
    local bS, vO = pcall(fR, makTab, iD) -- Attempt to call the routine with the table class
    if(not bS) then LogInstance("Execute error: "..GetReport(iD, vO), nil, nil, 3); return false end
    if(not vO) then LogInstance("Execute fault: "..GetReport(iD, vO), nil, nil, 3); return false end
  end; return true -- Return success
end

--[[
 * Execute some routine for the base and its component track types
 * sT > Base type the routine is called for
 * fR > Routine function itself fR(iT, sT)
     iT > Component type index. Zero for base
     sT > Component type name
 * Return false on error true otherwise
]]
function RunComponentType(sT, fR)
  local sT, tT, nT = ComponentType(sT); if(not isfunction(fR)) then
    LogInstance("Routine mismatch "..GetReport(fR), nil, nil, 3); return false end
  local bS, vR = pcall(fR, 0, sT); if(not bS) then
    LogInstance("Base error: "..GetReport(0, sT, vR), nil, nil, 3); return false end
  if(not vR) then LogInstance("Base fault: "..GetReport(0, sT, vR), nil, nil, 3); return false end
  for iT = 1, nT do local vT = tT[iT]; local bS, vR = pcall(fR, iT, vT)
    if(not bS) then LogInstance("Item error: "..GetReport(iT, vT, vR), nil, nil, 3); return false end
    if(not vR) then LogInstance("Item fault: "..GetReport(iT, vT, vR), nil, nil, 3); return false end
  end; return true
end

function NewTable(sTable,defTab,bReload,bDelete)
  if(not isstring(sTable)) then
    LogInstance("Table nick mismatch "..GetReport(sTable)); return false end
  if(IsBlank(sTable)) then
    LogInstance("Table nick is mandatory"); return false end
  if(not istable(defTab)) then
    LogInstance("Table definition missing for "..GetReport(sTable)); return false end
  local self, tabCmd, tabDef = {}, {}, table.Copy(defTab)
  tabDef.Nick = sTable:upper(); tabDef.Name = TOOLNAME_PU..tabDef.Nick
  local sMoDB, tDBmo = MODE_DATABASE, ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode", tabDef.Nick); return false end
  tabDef.Size = #tabDef; if(tabDef.Size <= 0) then
    LogInstance("Record definition missing for "..GetReport(sTable), tabDef.Nick); return false end
  if(tabDef.Size ~= table.maxn(tabDef)) then
    LogInstance("Record definition mismatch for "..GetReport(sTable), tabDef.Nick); return false end
  for iCnt = 1, tabDef.Size do local vRow = tabDef[iCnt]
    local sN = tostring(vRow[1] or ""); if(IsBlank(sN)) then
      LogInstance("Missing table column name "..GetReport(iCnt), tabDef.Nick); return false end
    local sT = tostring(vRow[2] or ""); if(IsBlank(sT)) then
      LogInstance("Missing table column type "..GetReport(iCnt), tabDef.Nick); return false end
    vRow[1], vRow[2] = sN, sT -- Convert settings to string and store back
    if(not IsHere(vRow[3])) then vRow[3] = {} else
      local vCon, sD = vRow[3], (OPSYM_VERTDIV or "|")
      if(istable(vCon)) then -- Config is table
        local tKeys = table.GetKeys(vCon)
        for iD = 1, #tKeys do -- Column parameters
          local vK = tKeys[iD] -- Parameter key
          local vV = vCon[vK] -- Parameter name
          vCon[vV] = true; vCon[vK] = nil -- Remap matching
          if(iD ~= 1) then SetConcat(sD) end; SetConcat(vV)
        end -- The configuration parameter is a s/n
        LogInstance("Configure conv "..GetReport(iCnt, sN, GetConcat()), tabDef.Nick)
      elseif(isstring(vCon) or isnumber(vCon)) then
        vRow[3] = {[vCon] = true}
        LogInstance("Configure conv "..GetReport(iCnt, sN, vCon), tabDef.Nick)
      else -- The configuration parameter is skipped
        vRow[3] = {} -- No configuration for this column
        LogInstance("Configure skip "..GetReport(iCnt, sN), tabDef.Nick)
      end
    end
  end; table.insert(libQTable, tabDef.Nick)
  libCache[tabDef.Name] = {}; libQTable[tabDef.Nick] = self
  -- Last line ID by primary key. The table must be empty in the beginning
  local tLine = ((sMoDB == "LUA" or bReload or bDelete) and {} or nil)
  -- Read table definition
  function self:GetDefinition(vK)
    if(vK) then return tabDef[vK] end; return tabDef
  end
  -- Reads the requested command or returns the whole list
  function self:GetCommand(vK)
    if(vK) then return tabCmd[vK] end; return tabCmd
  end
  -- Deny the currently built statement
  function self:Deny()
    local qtCmd = self:GetCommand()
    if(not qtCmd.STMT) then return self end
    qtCmd[qtCmd.STMT] = false; return self
  end
  -- Store built query in command list
  function self:Store(vK, sQ)
    if(not IsHere(vK)) then return self end
    local qtCmd = self:GetCommand() -- Current query
    local qtDef, mQ = self:GetDefinition(), qtCmd.STMT
    local sQ = (sQ or (mQ and qtCmd[mQ] or nil))
    LogInstance("Entry "..GetReport(vK, sQ), qtDef.Nick)
    QUERY_STORE[vK] = sQ; return self
  end
  -- Alias for reading the last created SQL statement
  function self:Get(vK, ...)
    if(vK) then
      local sQ = QUERY_STORE[vK] -- Store entry
      if(not IsHere(sQ)) then return end
      if(not sQ) then return sQ end
      return sQ:format(...)
    else
      local qtCmd = self:GetCommand()
      local iK = (vK or qtCmd.STMT)
      return qtCmd[iK]
    end
  end
  -- Reads the query configurations
  function self:GetQuery(sFunc)
    local qtDef = self:GetDefinition()
    local sFunc = tostring(sFunc or debug.getinfo(2).name)
    local tQ = qtDef.Query; if(not tQ) then
      LogInstance("Query missing "..GetReport(sFunc), qtDef.Nick); return nil end
    local tE = tQ[sFunc]; if(not tE) then
      LogInstance("Entry missing"..GetReport(sFunc), qtDef.Nick); return nil end
    return tE -- Return the query configuration otherwise report missing
  end
  -- Returns ID of the found column valid > 0
  function self:GetColumnID(sN)
    local sN, qtDef = tostring(sN or ""), self:GetDefinition()
    for iD = 1, qtDef.Size do if(qtDef[iD][1] == sN) then return iD end
    end; LogInstance("Mismatch "..GetReport(sN), qtDef.Nick); return 0
  end
  -- Returns the name of the found column
  function self:GetColumnName(vD)
    local iD = math.floor(tonumber(vD) or 0)
    local qtDef = self:GetDefinition()
    local qtCol = qtDef[iD]; if(qtCol) then return qtCol[1] end
    LogInstance("Mismatch "..GetReport(vD), qtDef.Nick); return nil
  end
  -- Returns the column information by the given ID > 0
  function self:GetColumnInfo(vD, vI)
    local iD = (tonumber(vD) or 0)
    local qtDef = self:GetDefinition()
    local qtCol, iI = qtDef[iD], (tonumber(vI) or 0)
    if(qtCol) then local qtInf = qtCol[iI]
      if(vI and qtInf) then return qtInf end; return qtCol
    end; LogInstance("Mismatch "..GetReport(vD), qtDef.Nick); return nil
  end
  --[[
   * Returns the row with swapped column names to indexes
   * tRow > Record being converted to array
   * tO   > Data output when provided (may have holes)
   * bT   > Force trimming the holes
  ]]
  function self:GetRowToArray(tRow, bT, tO)
    local qtDef = self:GetDefinition() -- Table definition index
    local tA, iA = (tO or {}), 0 -- Create new or store in the output
    for iC = 1, qtDef.Size do -- Column name tables are not ordered
      local sC = self:GetColumnName(iC) -- Retrieve a valid column name
      local vV = tRow[sC]; iA = (iA + 1) -- Count the validated columns
      tA[(bT and iA or iC)] = vV -- Use sequential in trim enable
    end; return tA -- Return pointer to the output (have holes no trim)
  end
  --[[
   * Returns the row with swapped indexes to column names
   * tArr > Array being converted to record
   * tO   > Data output when provided
  ]]
  function self:GetArrayToRow(tArr, tO)
    local qtDef = self:GetDefinition() -- Table definition index
    local tR = (tO or {}) -- Store the putout data here
    for iC = 1, qtDef.Size do -- Record is not ordered so either way
      local sC = self:GetColumnName(iC) -- Get column name mapping
      if(sC) then tR[sC] = tArr[iC] end
    end; return tR
  end
  --[[
   * Data matching wrapper that works on a hash row
   * tRow > Hash row being converted and validated
   * bQ   > Force quote on the string being matched
   * sQ   > Force a quote character to be used when [bQ] is enabled
   * bRe  > Do not replace the single SQL quite with two quotes
   * bNo  > Do not replace empty strings with NULL
  ]]
  function self:RowMatch(tRow, bQ, sQ, bRe, bNo)
    local qtDef = self:GetDefinition() -- Table definition index
    for iC = 1, qtDef.Size do -- Record is not ordered so either way
      local sC = self:GetColumnName(iC) -- Retrieve a valid column ID
      local vV = tRow[sC] -- Extract the column value and match it
      if(IsHere(vV)) then -- The value is missing so it cannot be matched
        local vM = self:Match(vV,iC,bQ,sQ,bRe,bNo) -- Matching item
        if(not IsHere(vM)) then -- In case a value is not matched print row
          LogInstance("Mismatch "..GetReport(vV, iC), qtDef.Nick)
          return false -- Matching for column has failed
        end; tRow[sC] = vM -- Assign and check the next column
      end -- The value is successfully matched and replaced
    end; return true -- Matching is successful
  end
  --[[
   * Data matching wrapper that works on an array
   * tArr > Array being converted and validated
   * bQ   > Force quote on the string being matched
   * sQ   > Force a quote character to be used when [bQ] is enabled
   * bRe  > Do not replace the single SQL quite with two quotes
   * bNo  > Do not replace empty strings with NULL
  ]]
  function self:ArrayMatch(tArr, bQ, sQ, bRe, bNo)
    local qtDef = self:GetDefinition() -- Table definition index
    for iC = 1, qtDef.Size do -- Record is not ordered so either way
      local vM = self:Match(tArr[iC],iC,bQ,sQ,bRe,bNo) -- Matching item
      if(not IsHere(vM)) then -- In case a value is not matched print row
        LogInstance("Row mismatch "..GetReport(unpack(tArr)), qtDef.Nick)
        return false -- Matching for column has failed
      end; tArr[iC] = vM -- Assign and check the next column
    end; return true -- Matching is successful
  end
  -- Removes the object from the list
  function self:Remove(vRet)
    local qtDef, iD = self:GetDefinition()
    local sN, sF = qtDef.Nick, qtDef.Name
    for iD = 1, #libQTable do
      if(libQTable[iD] == sN) then
        table.remove(libQTable, iD); break end
    end
    libCache[sF] = nil
    libQTable[sN] = nil
    return vRet
  end
  -- Generates a timer settings table and keeps the defaults
  function self:TimerSetup(vTim)
    local qtCmd, qtDef = self:GetCommand(), self:GetDefinition()
    local vTm, tTm = (vTim and vTim or qtDef.Timer), qtCmd.Timer
    if(not tTm) then qtCmd.Timer = {}; tTm = qtCmd.Timer end
    if(isstring(vTm)) then -- String or table passed
      local cTm = OPSYM_REVISION:Explode(vTm)
      tTm[1] =   tostring(cTm[1]  or "CQT")   -- Timer mode
      tTm[2] =  (tonumber(cTm[2]) or 0)       -- Record life
      tTm[3] = ((tonumber(cTm[3]) or 0) ~= 0) -- Kill command
      tTm[4] = ((tonumber(cTm[4]) or 0) ~= 0) -- Collect garbage call
    elseif(istable(vTm)) then -- Transfer table data from definition
      tTm[1] =   tostring(vTm[1] or vTm["Mo"]  or "CQT")   -- Timer mode
      tTm[2] =  (tonumber(vTm[2] or vTm["Li"]) or 0)       -- Record life
      tTm[3] = ((tonumber(vTm[3] or vTm["Rm"]) or 0) ~= 0) -- Kill command
      tTm[4] = ((tonumber(vTm[4] or vTm["Co"]) or 0) ~= 0) -- Collect garbage call
    elseif(isfunction(vTm)) then -- Transfer table data from definition
      local bS, vO = pcall(vTm); if(not bS) then
        LogInstance("Generator "..vO,qtDef.Nick); return self end
      return self:TimerSetup(vO) -- Force function return value
    elseif(isvector(vTm) or isangle(vTm) or ismatrix(vTm)) then
      local cA, cB, cC = vTm:Unpack()
      tTm[2] =  (cA or 0)       -- Record life
      tTm[3] = ((cB or 0) ~= 0) -- Kill command
      tTm[4] = ((cC or 0) ~= 0) -- Collect garbage call
    else -- Transfer table data from definition
      tTm[2] = (tonumber(vTm) or 0) -- Record life
    end; return self
  end
  -- Navigates the reference in the cache
  function self:GetNavigate(...)
    local qtDef = self:GetDefinition()
    local tKey = {...}; if(not IsHere(tKey[1])) then
      LogInstance("Missing keys", qtDef.Nick); return nil end
    local oSpot, vKey, iCnt = libCache, tKey[1], 1
    while(tKey[iCnt]) do vKey = tKey[iCnt]; iCnt = iCnt + 1
      if(tKey[iCnt]) then oSpot = oSpot[vKey]; if(not IsHere(oSpot)) then
        LogInstance("Diverge "..GetReport(vKey), qtDef.Nick)
        LogTable(tKey, "tKey", qtDef.Nick); return nil
    end; end; end
    local bS, oO = pcall(NAVIGATE_HERE, oSpot, vKey)
    if(not bS) then -- Indexing is not successful
      LogInstance("Error "..GetReport(vKey, oO), qtDef.Nick)
      LogTable(tKey, "tKey", qtDef.Nick); return nil end
    if(not IsHere(oO)) then -- The end branch is empty
      LogInstance("Missing "..GetReport(vKey), qtDef.Nick)
      LogTable(tKey, "tKey", qtDef.Nick); return nil end
    return oSpot, vKey, tKey
  end
  -- Attaches timer to a record related in the table cache
  function self:TimerAttach(vMsg, ...)
    local qtDef = self:GetDefinition()
    local oSpot, vKey, tKey = self:GetNavigate(...)
    if(not (IsHere(oSpot) and IsHere(vKey))) then
      LogInstance("Navigation miss "..GetReport(unpack(tKey)),qtDef.Nick)
      LogTable(oSpot, "Navigation", qtDef.Nick); return nil
    end -- Navigated to the last table node and returned the value key
    local sDiv, nNow = OPSYM_DIVIDER, CurTime()
    local sMoDB, iCnt = MODE_DATABASE, select("#", ...)
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode", qtDef.Nick); return nil end
    LogInstance("Called by "..GetReport(vMsg, vKey), qtDef.Nick)
    oSpot[vKey].Used = nNow -- Make the first selected deleteable to avoid phantom records
    if(sMoDB == "SQL") then local qtCmd = self:GetCommand() -- Read the command and current time
      local tTim = qtCmd.Timer; if(not IsHere(tTim)) then
        LogInstance("Missing timer settings", qtDef.Nick); return oSpot[vKey] end
      local smTM, tmLif, tmDie, tmCol = tTim[1], tTim[2], tTim[3], tTim[4]; if(tmLif <= 0) then
        LogInstance("Timer attachment ignored",qtDef.Nick); return oSpot[vKey] end
      local tTmo = ARRAY_MODETM; if(not tTmo[smTM]) then
        LogInstance("Timer mode mismatch "..GetReport(smTM), qtDef.Nick); return oSpot[vKey] end
      LogInstance("Stats "..GetReport(iCnt, smTM, tmLif, tmDie, tmCol), qtDef.Nick)
      if(smTM == "CQT") then
        LogInstance("Navigation key "..GetReport(iCnt, unpack(tKey)), qtDef.Nick)
        for key, rec in pairs(oSpot) do -- Check other items that qualify
          if(rec.Used) then  -- Used time is updated on this level
            local vDif = (nNow - rec.Used) -- Calculate time difference
            if(IsHere(rec.Used) and (vDif > tmLif)) then -- Check the deletion
              LogInstance("Qualify "..GetReport(vDif, tmLif), qtDef.Nick)
              if(tmDie) then oSpot[key] = nil; LogInstance("Clear "..GetReport(key), qtDef.Nick) end
            end -- Clear one item that qualifies for deletion and time frame is present
          else -- Used time is missing on this key on this level. Report record.
            LogInstance("Spot keyhash "..GetReport(iCnt, unpack(tKey)), qtDef.Nick)
            LogInstance("Spot skipped "..GetReport(key, vKey), qtDef.Nick)
          end -- Not every key is cached on the same level but some may use the same table
        end -- Clear all the items that qualified for deletion
        if(tmCol) then collectgarbage(); LogInstance("Garbage collected", qtDef.Nick) end
        LogInstance("Finish "..GetReport(vKey, nNow), qtDef.Nick); return oSpot[vKey]
      elseif(smTM == "OBJ") then
        local tmID = table.concat(tKey, sDiv)
        LogInstance("Timer ID "..GetReport(tmID), qtDef.Nick)
        if(timer.Exists(tmID)) then LogInstance("Timer exists", qtDef.Nick); return oSpot[vKey] end
        timer.Create(tmID, tmLif, 1, function()
          LogInstance("Qualify "..GetReport(tmID, tmLif), qtDef.Nick)
          if(tmDie) then oSpot[vKey] = nil; LogInstance("Clear "..GetReport(vKey), qtDef.Nick) end
          timer.Stop(tmID); timer.Remove(tmID)
          if(tmCol) then collectgarbage(); LogInstance("Garbage collected", qtDef.Nick) end
        end); timer.Start(tmID); return oSpot[vKey]
      end
    elseif(sMoDB == "LUA") then
      LogInstance("Memory manager skip", qtDef.Nick); return oSpot[vKey]
    end
  end
  -- Restarts timer to a record related in the table cache
  function self:TimerRestart(vMsg, ...)
    local qtDef = self:GetDefinition()
    local oSpot, vKey, tKey = self:GetNavigate(...)
    if(not (IsHere(oSpot) and IsHere(vKey))) then
      LogInstance("Navigation miss "..GetReport(unpack(tKey)), qtDef.Nick)
      LogTable(oSpot, "Navigation", qtDef.Nick); return nil
    end -- Navigated to the last table node and returned the value key
    local sMoDB = MODE_DATABASE -- Read database mode
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode", qtDef.Nick); return nil end
    local sDiv, nNow = OPSYM_DIVIDER, CurTime()
    oSpot[vKey].Used = nNow -- Mark the current caching time stamp
    if(sMoDB == "SQL") then local qtCmd = self:GetCommand()
      local tTim = qtCmd.Timer; if(not IsHere(tTim)) then return oSpot[vKey] end
      local smTM, tmLif = tTim[1], tTim[2]; if(tmLif <= 0) then return oSpot[vKey] end
      if(smTM == "CQT") then smTM = "CQT" -- Cache query timer does nothing
      elseif(smTM == "OBJ") then -- Just for something to do here for mode CQT
        local tmID = table.concat(tKey, sDiv) -- Create timer ID
        if(not timer.Exists(tmID)) then return nil end -- No timer
        timer.Start(tmID) -- Restart the timer with the given ID
      else LogInstance("Mode mismatch "..GetReport(smTM), qtDef.Nick); return nil end
    elseif(sMoDB == "LUA") then return oSpot[vKey] end
    return oSpot[vKey]
  end
  -- Object internal data validation
  function self:IsValid() local bStat = true
    local qtDef = self:GetDefinition(); if(not qtDef) then
      LogInstance("Missing definition",tabDef.Nick); bStat = false end
    local qtCmd = self:GetCommand(); if(not qtCmd) then
      LogInstance("Missing commands "..GetReport(tabDef.Nick), qtDef.Nick); bStat = false end
    if(qtDef.Size ~= #qtDef) then
      LogInstance("Mismatch count",qtDef.Nick); bStat = false end
    if(qtDef.Size ~= table.maxn(qtDef)) then
      LogInstance("Mismatch maxN",qtDef.Nick); bStat = false end
    if(tabDef.Nick:upper() ~= tabDef.Nick) then
      LogInstance("Nick lower",qtDef.Nick); bStat = false end
    if(tabDef.Name:upper() ~= tabDef.Name) then
      LogInstance("Name lower "..GetReport(tabDef.Nick), qtDef.Nick); bStat = false end
    local nS, nE = tabDef.Name:find(tabDef.Nick); if(not (nS and nE and nS > 1 and nE == tabDef.Name:len())) then
      LogInstance("Mismatch "..GetReport(tabDef.Name, tabDef.Nick), qtDef.Nick); bStat = false end
    for iD = 1, qtDef.Size do local tCol = qtDef[iD] if(not istable(tCol)) then
        LogInstance("Mismatch base "..GetReport(iD),qtDef.Nick); bStat = false end
      if(not isstring(tCol[1])) then -- Check table column name
        LogInstance("Mismatch name "..GetReport(iD, tCol[1]), qtDef.Nick); bStat = false end
      if(not isstring(tCol[2])) then -- Check table column type
        LogInstance("Mismatch type "..GetReport(iD, tCol[2]), qtDef.Nick); bStat = false end
      if(not istable(tCol[3])) then -- Check trigger control
        LogInstance("Mismatch conf "..GetReport(iD, tCol[3]), qtDef.Nick); bStat = false end
    end; return bStat -- Successfully validated the builder table
  end
  -- Creates table column list as string
  function self:GetColumnList(sD, ...)
    local qtDef = self:GetDefinition()
    local sD = tostring(sD or OPSYM_DELIMIT):sub(1,1); if(IsBlank(sD)) then
      LogInstance("Missing delimiter",qtDef.Nick); return "" end
    local nA, tA = select("#", ...), nil
    if(nA > 0) then tA = {...} else tA, nA = {}, qtDef.Size
      for iD = 1, nA do table.insert(tA, iD) end end
    for iD = 1, nA do local iC = tA[iD]
      local tC = qtDef[iC]; if(not tC) then
        LogInstance("Column missing "..GetReport(iD,iC,nA), qtDef.Nick); return nil end
      local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
        LogInstance("Column name mismatch "..GetReport(iD,iC,nA),qtDef.Nick); return nil end
      SetConcat(sC, ((iD ~= nA) and sD or ""))
    end; return GetConcat()
  end
  --[[
   * Matches the data content to the column type and settings
   * snIn > String or number data content
   * vID  > Column ID or name to be matched to
   * bQ   > Force quote on the string being matched
   * sQ   > Force a quote character to be used when [bQ] is enabled
   * bRe  > Force ignore replacing quotes in an SQL value when configured
   * bNo  > Force ignore replacing empty strings with NULL
  ]]--
  function self:Match(snIn,vID,bQ,sQ,bRe,bNo)
    local qtDef, sNull = self:GetDefinition(), MISS_NOSQL
    local nvID = (tonumber(vID) or self:GetColumnID(vID)); if(not IsHere(nvID)) then
      LogInstance("Column ID mismatch "..GetReport(vID),qtDef.Nick); return nil end
    local defCol = qtDef[nvID]; if(not IsHere(defCol)) then
      LogInstance("Invalid column "..GetReport(nvID),qtDef.Nick); return nil end
    local tyCo, opCo = tostring(defCol[2] or ""), defCol[3]
    local sMoDB, snOu = MODE_DATABASE -- Read database mode
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode "..GetReport(vID,tyCo,snIn),qtDef.Nick); return nil end
    if(tyCo == "TEXT") then snOu = tostring(snIn or "")
      if(not bNo and IsBlank(snOu)) then snOu = sNull end
        snOu = (((opCo.LOW) and snOu:lower()) or
                ((opCo.CAP) and snOu:upper()) or snOu)
      if(not bRe and sMoDB == "SQL" and opCo.QMK) then
        snOu = snOu:gsub("'","''") end
      if(bQ) then
        local sqCh = (sQ and tostring(sQ or ""):sub(1,1) or
          (((sMoDB == "SQL") and "'") or
           ((sMoDB == "LUA") and "\"") or ""))
        snOu = GetConcat(sqCh, snOu, sqCh)
      end
    elseif(tyCo == "REAL" or tyCo == "INTEGER") then
      snOu = tonumber(snIn); if(not IsHere(snOu)) then
        LogInstance("Invalid number "..GetReport(vID,tyCo,snIn),qtDef.Nick); return nil end
      if(tyCo == "INTEGER") then
        snOu = (((opCo.FLR) and math.floor(snOu)) or
                ((opCo.CEL) and math.ceil (snOu)) or snOu)
      end
    else LogInstance("Invalid type "..GetReport(vID,tyCo,snIn),qtDef.Nick); return nil
    end; return snOu
  end
  -- Build SQL drop statement
  function self:Drop()
    local qtDef = self:GetDefinition()
    local qtCmd = self:GetCommand(); qtCmd.STMT = "DROP"
    local qsKey = FORM_KEYSTMT:format(qtCmd.STMT, "")
    local sStmt = self:Get(qsKey, qtDef.Name)
    if(not IsHere(sStmt)) then
      sStmt = qtCmd.STMT.." TABLE %s;"
      sStmt = self:Store(qsKey, sStmt):Get(qsKey, qtDef.Name)
    end; qtCmd[qtCmd.STMT] = sStmt; return self
  end
  -- Build SQL delete statement
  function self:Delete()
    local qtDef = self:GetDefinition()
    local qtCmd = self:GetCommand(); qtCmd.STMT = "DELETE"
    local qsKey = FORM_KEYSTMT:format(qtCmd.STMT, "")
    local sStmt = self:Get(qsKey, qtDef.Name)
    if(not sStmt) then
      sStmt = qtCmd.STMT.." FROM %s;"
      sStmt = self:Store(qsKey, sStmt):Get(qsKey, qtDef.Name)
    end; qtCmd[qtCmd.STMT] = sStmt; return self
  end
  -- https://wiki.garrysmod.com/page/sql/Begin
  -- Build SQL begin statement
  function self:Begin()
    local qtCmd = self:GetCommand(); qtCmd.STMT = "BEGIN"
    local qsKey = FORM_KEYSTMT:format(qtCmd.STMT, "")
    local sStmt = self:Get(qsKey)
    if(not sStmt) then
      sStmt = qtCmd.STMT..";"
      sStmt = self:Store(qsKey, sStmt):Get(qsKey)
    end; qtCmd[qtCmd.STMT] = sStmt; return self
  end
  -- https://wiki.garrysmod.com/page/sql/Commit
  -- Build SQL commit statement
  function self:Commit()
    local qtCmd = self:GetCommand(); qtCmd.STMT = "COMMIT"
    local qsKey = FORM_KEYSTMT:format(qtCmd.STMT, "")
    local sStmt = self:Get(qsKey)
    if(not sStmt) then
      sStmt = qtCmd.STMT..";"
      sStmt = self:Store(qsKey, sStmt):Get(qsKey)
    end; qtCmd[qtCmd.STMT] = sStmt; return self
  end
  -- Build create/drop/delete statement table of statements
  -- Build SQL create table statement
  function self:Create()
    local qtDef = self:GetDefinition()
    local qtCmd = self:GetCommand(); qtCmd.STMT = "CREATE"
    SetConcat(qtCmd.STMT, " TABLE IF NOT EXISTS ", qtDef.Name, " ( ")
    for iCnt = 1, qtDef.Size do
      local tC = qtDef[iCnt]; if(not tC) then
        LogInstance("Column missing "..GetReport(iCnt,qtDef.Size), qtDef.Nick); return self:Deny() end
      local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
        LogInstance("Column name mismatch "..GetReport(iCnt,qtDef.Size),qtDef.Nick); return self:Deny() end
      local sT = tostring(tC[2] or ""); if(IsBlank(sT)) then
        LogInstance("Column type mismatch "..GetReport(iCnt,qtDef.Size),qtDef.Nick); return self:Deny() end
      SetConcat(sC, " ", sT, (iCnt ~= qtDef.Size and ", " or " );"))
    end; qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Build SQL table indexes statement
  function self:Index(...)
    local nA, tA = select("#", ...)
    local qtDef = self:GetDefinition()
    if(nA > 0) then tA = {...} else
      tA = qtDef.Index; nA = #tA
      LogInstance("Definition source", qtDef.Nick)
    end
    local qtCmd = self:GetCommand(); qtCmd.STMT = "INDEX"
    local tStmt = qtCmd[qtCmd.STMT]
    if(not tStmt) then tStmt = {}; qtCmd[qtCmd.STMT] = tStmt end
    local sDiv = OPSYM_DIVIDER; table.Empty(tStmt); tStmt.Size = nA
    for iCnt = 1, nA do local vA = tA[iCnt]
      if(isnumber(vA)) then vA = {vA} end; if(not istable(vA)) then
        LogInstance("Argument not table "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
      local nV, bNe = #vA, (vA.Ne or not IsHere(vA.Ne))
      SetConcat("CREATE ", (vA.Un and "UNIQUE " or ""), qtCmd.STMT)
      SetConcat((bNe and " IF NOT EXISTS " or " "), "IND_", qtDef.Name)
      SetConcat(sDiv, table.concat(vA,sDiv), " ON ", qtDef.Name, " ( ")
      for iInd = 1, nV do
        local iV = math.floor(tonumber(vA[iInd]) or 0); if(iV == 0) then
          LogInstance("Index mismatch "..GetReport(nA,iCnt,iInd),qtDef.Nick); return self:Deny() end
        local tC = qtDef[iV]; if(not tC) then
          LogInstance("Column missing "..GetReport(nA,iCnt,iInd,iV), qtDef.Nick); return self:Deny() end
        local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
          LogInstance("Column mismatch "..GetReport(nA,iCnt,iInd,iV),qtDef.Nick); return self:Deny() end
        SetConcat(sC, (iInd ~= nV and ", " or " );"))
      end; tStmt[iCnt] = GetConcat()
    end return self
  end
  -- Builds an SQL select statement
  function self:Select(...)
    local qtCmd, nA = self:GetCommand(), select("#", ...)
    local qtDef = self:GetDefinition(); qtCmd.STMT = "SELECT"
    SetConcat(qtCmd.STMT, " ")
    if(nA > 0) then local tA = {...}
      for iCnt = 1, nA do
        local vA = math.floor(tonumber(tA[iCnt]) or 0); if(vA == 0) then
          LogInstance("Index mismatch "..GetReport(nA,iCnt),qtDef.Nick); return self:Deny() end
        local tC = qtDef[vA]; if(not tC) then
          LogInstance("Column missing "..GetReport(nA,iCnt,vA), qtDef.Nick); return self:Deny() end
        local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
          LogInstance("Column mismatch "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
        SetConcat(sC, (iCnt ~= nA and ", " or ""))
      end
    else SetConcat("*") end; SetConcat(" FROM ", qtDef.Name, ";")
    qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Add where clause to the current statement
  function self:Where(...)
    local qtDef = self:GetDefinition()
    local nA = select("#", ...); if(nA == 0) then
      LogInstance("Arguments missing", qtDef.Nick); return self end
    local qtCmd = self:GetCommand(); if(not qtCmd.STMT) then
      LogInstance("Current missing "..GetReport(nA,...), qtDef.Nick); return self end
    local sStmt = qtCmd[qtCmd.STMT]; if(not IsHere(sStmt)) then
      LogInstance("Statement missing "..GetReport(nA,qtCmd.STMT), qtDef.Nick); return self end
    if(not sStmt and isbool(sStmt)) then
      LogInstance("Statement deny "..GetReport(nA,qtCmd.STMT), qtDef.Nick); return self:Deny() end
    if(not isstring(sStmt)) then
      LogInstance("Previous mismatch "..GetReport(nA,qtCmd.STMT,sStmt),qtDef.Nick); return self:Deny() end
    local tA = {...}; SetConcat(sStmt:Trim("%s"):Trim(";"))
    for iCnt = 1, nA do
      local vA, sW = tA[iCnt], ((iCnt == 1) and " WHERE " or " AND "); if(not istable(vA)) then
        LogInstance("Argument not table "..GetReport(nA,iCnt), qtDef.Nick); return self:Deny() end
      local wC, wV = vA[1], vA[2]; if(not (wC and wV)) then
        LogInstance("Parameters missing "..GetReport(nA,iCnt,wC,wV), qtDef.Nick); return self:Deny() end
      local tC = qtDef[wC]; if(not tC) then
         LogInstance("Column missing "..GetReport(nA,iCnt,wC,wV), qtDef.Nick); return self:Deny() end
      local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
        LogInstance("Column mismatch "..GetReport(nA,iCnt,wC,wV),qtDef.Nick); return self:Deny() end
      SetConcat(sW, sC, " = ", tostring(wV))
    end; SetConcat(";"); qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Add order by clause to the current statement
  function self:Order(...)
    local qtDef = self:GetDefinition()
    local nA = select("#", ...); if(nA == 0) then
      LogInstance("Arguments missing", qtDef.Nick); return self end
    local qtCmd = self:GetCommand(); if(not qtCmd.STMT) then
      LogInstance("Current missing "..GetReport(nA,...), qtDef.Nick); return self end
    local sStmt = qtCmd[qtCmd.STMT]; if(not IsHere(sStmt)) then
      LogInstance("Statement missing "..GetReport(nA,qtCmd.STMT), qtDef.Nick); return self end
    if(not sStmt and isbool(sStmt)) then
      LogInstance("Statement deny "..GetReport(nA,qtCmd.STMT), qtDef.Nick); return self:Deny() end
    if(not isstring(sStmt)) then
      LogInstance("Previous mismatch "..GetReport(nA,qtCmd.STMT,sStmt),qtDef.Nick); return self:Deny() end
    local tA = {...}; SetConcat(sStmt:Trim("%s"):Trim(";"), " ORDER BY ")
    for iCnt = 1, nA do
      local vA = math.floor(tonumber(tA[iCnt]) or 0); if(vA == 0) then
        LogInstance("Column undefined "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
      local sDir = ((vA > 0) and " ASC" or " DESC"); vA = math.abs(vA)
      local tC = qtDef[vA]; if(not tC) then
        LogInstance("Column missing "..GetReport(nA,iCnt,vA), qtDef.Nick); return self:Deny() end
      local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
        LogInstance("Column mismatch "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
      SetConcat(sC, sDir, (iCnt ~= nA and ", " or ";"))
    end; qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Build SQL insert statement
  function self:Insert(...)
    local qtCmd, nA = self:GetCommand(), select("#", ...)
    local qtDef = self:GetDefinition(); qtCmd.STMT = "INSERT"
    SetConcat(qtCmd.STMT, " INTO ", qtDef.Name, " ( ")
    if(nA > 0) then local tA = {...}
      for iCnt = 1, nA do -- Assume the user wants to build custom insert
        local vA = math.floor(tonumber(tA[iCnt]) or 0); if(vA == 0) then
          LogInstance("Column undefined "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
        local tC = qtDef[vA]; if(not tC) then
          LogInstance("Column missing "..GetReport(nA,iCnt,vA), qtDef.Nick); return self:Deny() end
        local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
          LogInstance("Column mismatch "..GetReport(nA,iCnt,vA),qtDef.Nick); return self:Deny() end
        SetConcat(sC, (iCnt ~= nA and ", " or " )"))
      end
    else nA = qtDef.Size -- When called with no arguments is the same as picking all columns
      for iCnt = 1, nA do
        local tC = qtDef[iCnt]; if(not tC) then
          LogInstance("Column missing "..GetReport(nA,iCnt), qtDef.Nick); return self:Deny() end
        local sC = tostring(tC[1] or ""); if(IsBlank(sC)) then
          LogInstance("Column mismatch "..GetReport(nA,iCnt),qtDef.Nick); return self:Deny() end
        SetConcat(sC, (iCnt ~= nA and ", " or " )"))
      end
    end; qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Add values clause to the current statement
  function self:Values(...)
    local qtCmd, qtDef = self:GetCommand(), self:GetDefinition()
    local tA, nA, sStmt = {...}, select("#", ...), qtCmd[qtCmd.STMT]
    if(not sStmt and isbool(sStmt)) then
      LogInstance("Statement deny "..GetReport(nA,qtCmd.STMT), qtDef.Nick); return self:Deny() end
    if(not isstring(sStmt)) then
      LogInstance("Previous mismatch "..GetReport(nA,qtCmd.STMT,sStmt),qtDef.Nick); return self:Deny() end
    SetConcat(sStmt:Trim("%s"):Trim(";").." VALUES ( ")
    for iCnt = 1, nA do SetConcat(tostring(tA[iCnt]), (iCnt ~= nA and ", " or " );")) end
    qtCmd[qtCmd.STMT] = GetConcat(); return self
  end
  -- Run a trigger with the given ID and arguments
  function self:Trigger(sID, ...)
    local qtDef = self:GetDefinition() -- Read table definition and extract the triggers
    local qtTrg = (istable(qtDef.Trigs) and qtDef.Trigs or nil) -- Used trigger hash
    if(not (qtTrg and qtTrg[sID])) then return true end -- There is no such trigger
    local bS, sR = pcall(qtTrg[sID], ...) -- Run the trigger when it is present otherwise exit
    if(not bS) then LogInstance("Routine error "..GetReport(sID,sR,...),qtDef.Nick); return false end
    if(not sR) then LogInstance("Internal error "..GetReport(sID,sR,...),qtDef.Nick); return false end
    return true -- The trigger is successfully executed. Return success
  end
  -- Run a operator with the given ID and arguments
  function self:Operator(sID, ...)
    local qtDef = self:GetDefinition() -- Read table definition and extract the operators
    local qtOpr = (istable(qtDef.Cache) and qtDef.Cache or nil) -- Used operator hash
    if(not (qtOpr and qtOpr[sID])) then -- If the operator is missing
      LogInstance("Missing error "..GetReport(sID,...),qtDef.Nick); return false end
    local bS, sR = pcall(qtOpr[sID], ...) -- Execution errors in cache manager
    if(not bS) then LogInstance("Routine error "..GetReport(sID,sR,...),qtDef.Nick); return false end
    if(not sR) then LogInstance("Internal error "..GetReport(sID,sR,...),qtDef.Nick); return false end
    return true -- The operator is successfully executed. Return success
  end
  -- Wipes a set of records via primary key
  function self:Erase(snPK)
    local qtDef = self:GetDefinition()
    local sMoDB, sFunc = MODE_DATABASE, debug.getinfo(1).name
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode", qtDef.Nick); return false end
    if(sMoDB == "SQL") then local Q = nil -- Local query reference
      if(snPK) then -- Primary key is available use it to remove the records
        local snCon = self:GetColumnName(1)
        local qIndx = FORM_KEYSTMT:format(sFunc, snCon)
        local qKey  = self:Match(snPK, 1, true); Q = self:Get(qIndx, qKey)
        if(not IsHere(Q)) then local tQ = self:GetQuery(sFunc)
          Q = self:Delete():Where(unpack(tQ.W)):Store(qIndx):Get(qIndx, qKey) end
        if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx, snPK),qtDef.Nick); return false end
      else -- Clear the entire table by utilizing standard delete generation
        Q = self:Delete():Get() -- Update the query reference with the delete
      end
      local qRez = sql.Query(Q); if(not qRez and isbool(qRez)) then
        LogInstance("SQL exec error "..GetReport(sql.LastError(), Q),qtDef.Nick); return false end
    end -- Start counting the line ID from the beginning
    if(tLine) then if(snPK) then tLine[self:Match(snPK, 1)] = nil else table.Empty(tLine) end end
    -- Clear the entry from the table cache too
    local tCache = libCache[qtDef.Name]; if(not IsHere(tCache)) then
      LogInstance("Cache missing",qtDef.Nick); return false end
    return self:Operator(sFunc, self, tCache, snPK)
  end
  -- Uses the given array to create a record in the table
  function self:Record(arLine)
    local qtDef = self:GetDefinition()
    local sMoDB, sFunc = MODE_DATABASE, debug.getinfo(1).name
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode", qtDef.Nick); return false end
    if(not arLine) then LogInstance("Missing data table",qtDef.Nick); return false end
    if(not arLine[1]) then LogInstance("Missing PK",qtDef.Nick)
      for key, val in pairs(arLine) do
        LogInstance("Row data "..GetReport(key, val), qtDef.Nick) end
      return false -- Print all other values when the model is missing
    end -- Read the log source format and reduce the number of concatenations
    if(not self:Trigger(sFunc, arLine)) then return false end
    local iD = self:GetColumnID("LINEID") -- Must be sequential in every database mode
    local snPK, nID = self:Match(arLine[1], 1), self:Match(arLine[iD], iD)
    if(not IsHere(snPK)) then -- If primary key becomes a number
      LogInstance("Primary key mismatch "..GetReport(arLine[1], qtDef[1][1], snPK), qtDef.Nick); return false end
    if(tLine and nID ~= ((tLine[snPK] or 0) + 1)) then
      LogInstance("Sequential mismatch "..GetReport(arLine[iD], snPK), qtDef.Nick); return false end
    if(sMoDB == "SQL") then
      if(not self:ArrayMatch(arLine, true)) then return false end
      local qIndx = FORM_KEYSTMT:format(sFunc, qtDef.Nick)
      local Q = self:Get(qIndx, unpack(arLine)); if(not IsHere(Q)) then local tQ = self:GetQuery(sFunc)
        Q = self:Insert():Values(unpack(tQ.V)):Store(qIndx):Get(qIndx, unpack(arLine)) end
      if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx,arLine[1]),qtDef.Nick); return false end
      local qRez = sql.Query(Q); if(not qRez and isbool(qRez)) then
         LogInstance("Execution error "..GetReport(sql.LastError(), Q),qtDef.Nick); return false end
    elseif(sMoDB == "LUA") then
      local tCache = libCache[qtDef.Name]; if(not IsHere(tCache)) then
        LogInstance("Cache missing",qtDef.Nick); return false end
      if(not self:Operator(sFunc, self, tCache, snPK, arLine)) then return false end
    end; if(tLine) then tLine[snPK] = nID end
    return true -- The record is stored successfully
  end
  -- When database mode is SQL create a table in sqlite
  if(sMoDB == "SQL") then local vO
    vO = self:Drop():Get(); if(not IsHere(vO)) then
      LogInstance("Build drop failed"); return self:Remove(false) end
    -- When enabled forces a table drop
    if(bReload) then -- Remove table when SQL error is present
      if(sql.TableExists(tabDef.Name)) then
        local qRez = sql.Query(vO); if(not qRez and isbool(qRez)) then
          LogInstance("Table drop fail "..GetReport(sql.LastError(), vO), tabDef.Nick)
          return self:Remove(false) -- Remove table when SQL error is present
        else LogInstance("Table drop success",tabDef.Nick) end
      else LogInstance("Table drop skipped",tabDef.Nick) end
    end
    -- Use current query to drop the table
    vO = self:Create():Get(); if(not IsHere(vO)) then
      LogInstance("Build create failed"); return self:Remove(false) end
    -- Create the table using the given name and properties
    if(sql.TableExists(tabDef.Name)) then
      LogInstance("Table create skipped",tabDef.Nick)
    else -- Remove table when SQL error is present
      local qRez = sql.Query(vO); if(not qRez and isbool(qRez)) then
        LogInstance("Table create fail "..GetReport(sql.LastError(), vO), tabDef.Nick)
        return self:Remove(false) -- Remove table when SQL error is present
      end
    end
    vO = self:Index():Get(); if(not IsHere(vO)) then
      LogInstance("Build index failed"); return self:Remove(false) end
    -- Check when SQL query has passed and the table is not yet created
    if(sql.TableExists(tabDef.Name)) then
      for iQ = 1, vO.Size do local qInx = vO[iQ]
        local qRez = sql.Query(qInx); if(not qRez and isbool(qRez)) then
          LogInstance("Table create index fail "..GetReport(sql.LastError(), iQ, qInx), tabDef.Nick)
          return self:Remove(false) -- Clear table when index is not created
        end -- Check when the index query has passed
        LogInstance("Table create index: "..qInx,tabDef.Nick)
      end
    else
      LogInstance("Table create check fail "..GetReport(sql.LastError(), tabDef.Name), tabDef.Nick)
      return self:Remove(false) -- Clear table when it is not created by the first pass
    end
    vO = self:Delete():Get(); if(not IsHere(vO)) then
      LogInstance("Build delete failed"); return self:Remove(false) end
    -- When the table is present delete all records
    if(bDelete) then
      if(sql.TableExists(tabDef.Name)) then -- Remove table when SQL error is present
        local qRez = sql.Query(vO); if(not qRez and isbool(qRez)) then
          LogInstance("Table delete fail "..GetReport(sql.LastError(), vO), tabDef.Nick)
          return self:Remove(false) -- Remove table when SQL error is present
        else LogInstance("Table delete success",tabDef.Nick) end
      else LogInstance("Table delete skipped",tabDef.Nick) end
    end
    vO = self:Begin():Get(); if(not IsHere(vO)) then
      LogInstance("Build begin failed"); return self:Remove(false) end
    vO = self:Commit():Get(); if(not IsHere(vO)) then
      LogInstance("Build commit failed"); return self:Remove(false) end
    vO = self:TimerSetup(); if(not IsHere(vO)) then
      LogInstance("Build timer failed"); return self:Remove(false) end
    local tQ = self:GetCommand(); if(not IsHere(tQ)) then
      LogInstance("Build command failed"); return self:Remove(false) end
  elseif(sMoDB == "LUA") then local tCache = libCache[tabDef.Nick]
    if(IsHere(tCache)) then -- Empty the table when its cache is located
      table.Empty(tCache); LogInstance("Table create empty",tabDef.Nick)
    else libCache[tabDef.Nick] = {}; LogInstance("Table create allocate",tabDef.Nick); end
  end
end

--------------- TIMER MEMORY MANAGMENT ----------------------------

function CacheBoxLayout(oEnt,nCamX,nCamZ)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity invalid "..GetReport(oEnt)); return nil end
  local sMo  = oEnt:GetModel() -- Extract the entity model
  local oRec = CacheQueryPiece(sMo); if(not IsHere(oRec)) then
    LogInstance("Record invalid "..GetReport(sMo)); return nil end
  local stBox = oRec.Layout; if(not IsHere(stBox)) then
    oRec.Layout = {}; stBox = oRec.Layout -- Allocated chance layout
    stBox.Cen, stBox.Ang = oEnt:OBBCenter(), Angle() -- Layout position and angle
    stBox.Eye = oEnt:LocalToWorld(stBox.Cen) -- Layout camera eye
    stBox.Len = oEnt:BoundingRadius() -- Use bounding radius as entity size
    stBox.Cam = Vector(stBox.Eye) -- Layout camera position
    local nX = stBox.Len * (tonumber(nCamX) or 0) -- Calculate camera X
    local nZ = stBox.Len * (tonumber(nCamZ) or 0) -- Calculate camera Z
    local nCX, nCY, nCZ = stBox.Cam:Unpack()
          nCX, nCZ = (nCX + nX), (nCZ + nZ) -- Apply calculated camera offsets
    stBox.Cam:SetUnpacked(nCX, nCY, nCZ)
    LogInstance("Elevate "..GetReport(stBox.Cen, stBox.Len))
  end; return stBox
end

--------------------------- PIECE QUERY -----------------------------

function CacheQueryPiece(sModel)
  if(not IsModel(sModel)) then
    LogInstance("Model invalid "..GetReport(sModel)); return nil end
  local makTab = GetBuilderNick("PIECES"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder"); return nil end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition"); return nil end
  local tCache = libCache[defTab.Name]; if(not IsHere(tCache)) then
    LogInstance("Cache missing for "..GetReport(defTab.Name)); return nil end
  local sModel = makTab:Match(sModel,1,false,"",true,true)
  local stData, sFunc = tCache[sModel], debug.getinfo(1).name
  if(IsHere(stData) and IsHere(stData.Size)) then
    if(stData.Size <= 0) then stData = nil else
      stData = makTab:TimerRestart(sFunc, defTab.Name, sModel) end
    return stData
  else
    local sMoDB = MODE_DATABASE -- Read database mode
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode"); return nil end
    if(sMoDB == "SQL") then
      local qModel = makTab:Match(sModel,1,true)
      LogInstance("Save >> "..GetReport(sModel))
      tCache[sModel] = {}; stData = tCache[sModel]; stData.Size = 0
      local qIndx = FORM_KEYSTMT:format(sFunc, "")
      local Q = makTab:Get(qIndx, qModel); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
        Q = makTab:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, qModel) end
      if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx, qModel)); return nil end
      local qData = sql.Query(Q); if(not qData and isbool(qData)) then
        LogInstance("SQL exec error "..GetReport(sql.LastError(), Q)); return nil end
      if(not IsHere(qData) or IsEmpty(qData)) then
        LogInstance("No data found "..GetReport(Q)); return nil end
      stData.Slot, stData.Size = sModel, #qData
      stData.Type = qData[1][makTab:GetColumnName(2)]
      stData.Pref = GetTypePrefix(stData.Type)
      stData.Name = qData[1][makTab:GetColumnName(3)]
      stData.Unit = qData[1][makTab:GetColumnName(8)]
      local coID, coP = makTab:GetColumnName(4), makTab:GetColumnName(5)
      local coO , coA = makTab:GetColumnName(6), makTab:GetColumnName(7)
      for iCnt = 1, stData.Size do
        local qRec = qData[iCnt]; if(iCnt ~= tonumber(qRec[coID])) then
          LogInstance("Sequential mismatch "..GetReport(iCnt,sModel)); stData.Size = 0; return nil end
        if(not IsHere(RegisterPOA(stData,iCnt, qRec[coP], qRec[coO], qRec[coA]))) then
          LogInstance("Cannot process offset "..GetReport(iCnt, sModel)); stData.Size = 0; return nil
        end
      end; stData = makTab:TimerAttach(sFunc, defTab.Name, sModel); return stData
    elseif(sMoDB == "LUA") then LogInstance("Record missing: "..sModel); return nil end
  end
end

function CacheQueryAdditions(sModel)
  if(not IsModel(sModel)) then
    LogInstance("Model invalid "..GetReport(sModel)); return nil end
  local makTab = GetBuilderNick("ADDITIONS"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder"); return nil end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition"); return nil end
  local tCache = libCache[defTab.Name]; if(not IsHere(tCache)) then
    LogInstance("Cache missing for "..GetReport(defTab.Name, sModel)); return nil end
  local sModel, qsKey = makTab:Match(sModel,1,false,"",true,true), FORM_KEYSTMT
  local stData, sFunc = tCache[sModel], debug.getinfo(1).name
  if(IsHere(stData) and IsHere(stData.Size)) then
    if(stData.Size <= 0) then stData = nil else
      stData = makTab:TimerRestart(sFunc, defTab.Name, sModel) end
    return stData
  else
    local sMoDB = MODE_DATABASE -- Read database mode
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode"); return nil end
    if(sMoDB == "SQL") then
      local qModel = makTab:Match(sModel,1,true)
      LogInstance("Save >> "..GetReport(sModel))
      tCache[sModel] = {}; stData = tCache[sModel]; stData.Size = 0
      local qIndx = qsKey:format(sFunc, "")
      local Q = makTab:Get(qIndx, qModel); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
        Q = makTab:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, qModel) end
      if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx,qModel)); return nil end
      local qData = sql.Query(Q); if(not qData and isbool(qData)) then
        LogInstance("SQL exec error "..GetReport(sql.LastError(), Q)); return nil end
      if(not IsHere(qData) or IsEmpty(qData)) then
        LogInstance("No data found "..GetReport(Q)); return nil end
      stData.Slot, stData.Size = sModel, #qData
      local coMo, coID = makTab:GetColumnName(1), makTab:GetColumnName(4)
      for iCnt = 1, stData.Size do
        local qRec = qData[iCnt]; qRec[coMo] = nil; if(iCnt ~= tonumber(qRec[coID])) then
          LogInstance("Sequential mismatch "..GetReport(iCnt,sModel)); stData.Size = 0; return nil end
        stData[iCnt] = {}; for col, val in pairs(qRec) do stData[iCnt][col] = val end
      end; stData = makTab:TimerAttach(sFunc, defTab.Name, sModel); return stData
    elseif(sMoDB == "LUA") then LogInstance("Record missing"); return nil end
  end
end

----------------------- PANEL QUERY -------------------------------

--[[
 * Updates panel category to dedicated hash
 * stPanel > The actual panel information to populate
]]
local function SortCategory(stPanel)
  local oBeu, tCat = GetBeautify(), TABLE_CATEGORIES
  for iCnt = 1, stPanel.Size do local vRec = stPanel[iCnt]
    -- Register the category if definition functional is given
    if(tCat[vRec.T]) then -- There is a category definition
      local bS, vC, vN = pcall(tCat[vRec.T].Cmp, vRec.M)
      if(bS) then -- When the call is successful in protected mode
        if(vN and not IsBlank(vN)) then vRec.N = oBeu:Beautify(vN):Get() end
        -- Custom name override when the addon requests
        if(IsBlank(vC)) then vC = nil end
        if(IsHere(vC)) then
          if(not istable(vC)) then vC = {tostring(vC or "")} end
          vRec.C = vC; vC.Size = #vC -- Make output category to point to local one
          for iD = 1, vC.Size do -- Create category tree path
            vC[iD] = tostring(vC[iD] or ""):lower():Trim()
            if(IsBlank(vC[iD])) then vC[iD] = "other" end
            vC[iD] = oBeu:Beautify(vC[iD]):Get() -- Beautify the category
          end -- When the category has at least one element
        end -- Is there is any category apply it. When available process it now
      else -- When there is an error in the category execution report it
        LogInstance("Execution error "..GetReport(vRec.T, vRec.M, tCat[vRec.T].Txt, vC))
      end -- Category factory has been executed and sub-folders are created
    end -- Category definition has been processed and nothing more to be done
  end; table.sort(stPanel, VCOMPARE_SPAN); return stPanel
end

--[[
 * Caches the data needed to populate the CPanel tree
]]
function CacheQueryTree()
  local makTab = GetBuilderNick("PIECES"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder"); return nil end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition"); return nil end
  if(not IsHere(libCache[defTab.Name])) then
    LogInstance("Missing cache allocated "..GetReport(defTab.Name)); return nil end
  local keyPan , sFunc = HASH_USER_PANEL, debug.getinfo(1).name
  local stPan, qsKey = libCache[keyPan], FORM_KEYSTMT
  if(IsHere(stPan) and IsHere(stPan.Size)) then LogInstance("Retrieve")
    if(stPan.Size <= 0) then stPan = nil else
      stPan = makTab:TimerRestart(sFunc, keyPan) end
    return stPan
  else
    local coMo = makTab:GetColumnName(1)
    local coTy = makTab:GetColumnName(2)
    local coNm = makTab:GetColumnName(3)
    local sMoDB = MODE_DATABASE -- Read database mode
    local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
      LogInstance("Unsupported mode"); return nil end
    libCache[keyPan] = {}; stPan = libCache[keyPan]
    if(sMoDB == "SQL") then
      local qIndx = qsKey:format(sFunc,"")
      local Q = makTab:Get(qIndx, 1); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
        Q = makTab:Select(unpack(tQ.S)):Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, 1) end
      if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx,1)); return nil end
      local qData = sql.Query(Q); if(not qData and isbool(qData)) then
        LogInstance("SQL exec error "..GetReport(sql.LastError())); return nil end
      if(not IsHere(qData) or IsEmpty(qData)) then
        LogInstance("No data found "..GetReport(Q)); return nil end
      stPan.Size = #qData -- Store the amount of SQL rows
      for iCnt = 1, stPan.Size do local qRow = qData[iCnt]
        stPan[iCnt] = {M = qRow[coMo], T = qRow[coTy], N = qRow[coNm]}
      end; SortCategory(stPan)
      return makTab:TimerAttach(sFunc, keyPan)
    elseif(sMoDB == "LUA") then
      local tCache, stPan = libCache[defTab.Name], {Size = 0}
      for mod, rec in pairs(tCache) do
        local iCnt = stPan.Size; iCnt = iCnt + 1
        stPan[iCnt] = {M = rec.Slot, T = rec.Type, N = rec.Name}
        stPan.Size = iCnt -- Store the amount of rows
      end; SortCategory(stPan); return stPan
    end
  end
end

--[[
 * Used to Populate the CPanel Phys Materials
 * If type is chosen, it gets the names for the type
 * If type is not chosen, it gets a list of all types
]]
function CacheQueryProperty(sType)
  local makTab = GetBuilderNick("PHYSPROPERTIES"); if(not IsHere(makTab)) then
    LogInstance("Missing table builder"); return nil end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition"); return nil end
  local tCache = libCache[defTab.Name]; if(not tCache) then
    LogInstance("Cache missing for "..GetReport(defTab.Name)); return nil end
  local sMoDB = MODE_DATABASE -- Read database mode
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return nil end
  local qsKey, sFunc = FORM_KEYSTMT, debug.getinfo(1).name
  if(isstring(sType) and not IsBlank(sType)) then
    local sType = makTab:Match(sType,1,false,"",true,true)
    local pN = HASH_PROPERTY.Name
    local arNames = tCache[pN]
    if(not IsHere(arNames)) then
      tCache[pN] = {}; arNames = tCache[pN] end
    local stName = arNames[sType]
    if(IsHere(stName) and IsHere(stName.Size)) then
      if(stName.Size <= 0) then stName = nil else
        stName = makTab:TimerRestart(sFunc, defTab.Name, pN, sType) end
      return stName
    else
      if(sMoDB == "SQL") then
        arNames[sType] = {}; stName = arNames[sType]; stName.Size = 0
        local qType = makTab:Match(sType,1,true)
        local qIndx = qsKey:format(sFunc,pN)
        local Q = makTab:Get(qIndx, qType); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc).N
          Q = makTab:Select(unpack(tQ.S)):Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, qType) end
        if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx,qType)); return nil end
        local qData = sql.Query(Q); if(not qData and isbool(qData)) then
          LogInstance("SQL exec error "..GetReport(sql.LastError(), Q)); return nil end
        if(not IsHere(qData) or IsEmpty(qData)) then
          LogInstance("No data found "..GetReport(Q)); return nil end
        local coID, coNm = makTab:GetColumnName(2), makTab:GetColumnName(3)
        stName.Slot, stName.Size = sType, #qData
        for iCnt = 1, stName.Size do
          local qRec = qData[iCnt]; if(iCnt ~= tonumber(qRec[coID])) then
            LogInstance("Sequential mismatch "..GetReport(iCnt,sType)); stName.Size = 0; return nil end
          stName[iCnt] = qRec[coNm] -- Properties are stored as arrays of strings
        end
        LogInstance("Save >> "..GetReport(sType, pN))
        stName = makTab:TimerAttach(sFunc, defTab.Name, pN, sType); return stName
      elseif(sMoDB == "LUA") then LogInstance("Record missing"); return nil end
    end
  else
    local pT = HASH_PROPERTY.Type
    local stType  = tCache[pT]
    if(IsHere(stType) and IsHere(stType.Size)) then
      LogInstance("Load >> "..GetReport(pT))
      if(stType.Size <= 0) then stType = nil else
        stType = makTab:TimerRestart(sFunc, defTab.Name, pT) end
      return stType
    else
      if(sMoDB == "SQL") then
        tCache[pT] = {}; stType = tCache[pT]; stType.Size = 0
        local qIndx = qsKey:format(sFunc,pT)
        local Q = makTab:Get(qIndx, 1); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc).T
          Q = makTab:Select(unpack(tQ.S)):Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, 1) end
        if(not Q) then LogInstance("Build statement failed "..GetReport(qIndx,1)); return nil end
        local qData = sql.Query(Q); if(not qData and isbool(qData)) then
          LogInstance("SQL exec error "..GetReport(sql.LastError(), Q)); return nil end
        if(not IsHere(qData) or IsEmpty(qData)) then
          LogInstance("No data found "..GetReport(Q)); return nil end
        local coNm = makTab:GetColumnName(1); stType.Size = #qData
        for iCnt = 1, stType.Size do stType[iCnt] = qData[iCnt][coNm] end
        LogInstance("Save >> "..GetReport(pT))
        stType = makTab:TimerAttach(sFunc, defTab.Name, pT); return stType
      elseif(sMoDB == "LUA") then LogInstance("Record missing"); return nil end
    end
  end
end

---------------------- EXPORT --------------------------------

--[[
 * Creates the directories needed and concatenates the
 * file path to be ready for opening the file object
 * Target in `trackassembly/ins/my_tracks.txt`
 * The folders must be created and the path returned
 * sT > Data folder origin (DIRPATH_BAS): [set/ins/dsv]
 * sP > File name prefix: `test_pack_` as pack identifier
 * sN > File name origin: `TRACKASSEMBLY_PIECES` (*.txt)
]]
function GetLibraryPath(sT, sP, sN)
  local fName = DIRPATH_BAS..tostring(sT or "") -- Source
  if(not file.IsDir(fName,"DATA")) then file.CreateDir(fName) end
  if(not (sP or sN)) then return fName end -- Create the folders only
  local sForm = FORM_PREFIXDSV -- Concatenate file name
  return fName..sForm:format(tostring(sP or ""), tostring(sN or "")):lower()
end

--[[
 * Checks whenever a generic database is present
 * When present uses it instead of importing DSV
 * sSors > The source file name being checked
]]
function IsGenericDB(sSors)
  local sSors = tostring(sSors or "")
  local sName, fGenc = TOOLNAME_PU, DBEXP_PREFGEN
  local fName = GetLibraryPath(DIRPATH_DSV, fGenc, sName..sSors)
  return file.Exists(fName, "DATA")
end

--[[
 * Export database inventory contents as a sync file
 * The result of this function is used to sync contents
 * between addons and show what is missing or discontinued
]]
function ExportSyncDB(sDelim)
  if(SERVER) then LogInstance("Working on server"); return true end
  local sDelim = tostring(sDelim or OPSYM_DELIMIT):sub(1,1)
  local sMiss, sTable = MISS_NOAV, "PIECES"
  local tHew, tHea = PATTEM_EXDSVHED, FORM_HEADEREXP
  local sMoDB, qData = MODE_DATABASE, {} -- Read database mode
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return false end
  local sHew, sFunc = tHew.Fmt:format(sMiss, sTable, sDelim), debug.getinfo(1).name
  local fName = GetLibraryPath(DIRPATH_EXP, NAME_LIBRARY, "_db")
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(sHew)); return false end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition "..GetReport(sHew)); return false end
  local F = file.Open(fName, "wb" ,"DATA"); if(not F) then
    LogInstance("Open fail "..GetReport(sHew,fName)); return false end
  F:Write(tHea.Src:format(sFunc, sHew:sub(2,-2), GetDateTime(), sMoDB))
  F:Write(tHea.Tco:format(defTab.Nick, makTab:GetColumnList(nil,1,2,3)))
  if(sMoDB == "SQL") then
    local qIndx, tQ = FORM_KEYSTMT:format(sFunc, ""), makTab:GetQuery(sFunc)
    local Q = makTab:Get(qIndx, 1); if(not IsHere(Q)) then
      Q = makTab:Select(unpack(tQ.S)):Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, 1) end
    if(not IsHere(Q)) then LogInstance("Build statement failed "..GetReport(sHew)); F:Flush(); F:Close(); return false end
    qData = sql.Query(Q); if(not qData and isbool(qData)) then F:Flush(); F:Close()
      LogInstance("SQL exec error "..GetReport(sHew, sql.LastError(), Q)); return false end
    if(not IsHere(qData) or IsEmpty(qData)) then F:Flush(); F:Close()
      LogInstance("No data found "..GetReport(sHew, Q)); return false end
    F:Write(tHea.Qry:format(#qData, Q))
  elseif(sMoDB == "LUA") then
    local tCache = libCache[defTab.Name]; if(not IsHere(tCache)) then
      LogInstance("Cache missing "..GetReport(sHew)); F:Flush(); F:Close(); return false end
    if(not makTab:Operator(sFunc, makTab, tCache, qData, sDelim)) then F:Flush(); F:Close()
      LogInstance("Cache manager error "..GetReport(sHew)); return false end
  end
  local coTy, cT = makTab:GetColumnName(2)
  for iD = 1, #qData do local qRow = qData[iD]
    if(not cT or cT ~= qRow[coTy]) then cT = qRow[coTy]
      local sW = tostring(WorkshopID(cT) or sMiss)
      F:Write(tHea.Cax:format(cT, sW))
    end
    if(not makTab:RowMatch(qRow, true, "\"", true)) then return false end
    local aRow = makTab:GetRowToArray(qRow, true)
    F:Write(table.concat(aRow, sDelim)); F:Write("\n")
  end; F:Flush(); F:Close(); LogInstance("Success "..GetReport(sHew)); return true
end

--[[
 * Save/Load the category generation
 * vEq    > Amount of internal comment depth
 * tData  > The local data table to be exported ( if given )
 * sPref  > Prefix used on exporting ( if none uses instance prefix )
 * bExp   > Forces the output in the export folder.( defaults to DSV )
]]
function ExportCategory(vEq, tData, sPref, bExp)
  if(SERVER) then LogInstance("Working on server"); return true end
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref)); return false end
  local nEq = (tonumber(vEq) or 0); if(nEq <= 0) then
    LogInstance("Wrong equality "..GetReport(vEq)); return false end
  local tHew, sMoDB = PATTEM_EXCATHED, MODE_DATABASE
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return false end
  local sHew, sFunc = tHew.Fmt:format(fPref, nEq), debug.getinfo(1).name
  if(IsFlag("en_dsv_datalock")) then
    LogInstance("User disabled "..GetReport(sHew)); return true end
  if(IsGenericDB("category")) then
    LogInstance("Generic database "..GetReport(sHew)); return true end
  local sSnam = (TOOLNAME_PL.."category"):lower()
  local sSors = (bExp and DIRPATH_EXP or DIRPATH_DSV)
  local fName = GetLibraryPath(sSors, fPref, sSnam)
  local F = file.Open(fName, "wb", "DATA"); if(not F) then
    LogInstance("Open fail "..GetReport(sHew,fName)); return false end
  local sEq, nLen, tHea = ("="):rep(nEq), (nEq+2), FORM_HEADEREXP
  local tCat = (istable(tData) and tData or TABLE_CATEGORIES)
  LogInstance("Source "..GetReport(sHew, (tCat == tData), fName))
  local tSort = Arrange(tCat); if(not tSort) then
    LogInstance("Sorting keys fail "..GetReport(sHew, fName)); return false end
  F:Write(tHea.Src:format(sFunc, sHew:sub(2,-2), GetDateTime(), sMoDB))
  for iS = 1, tSort.Size do local rec, cat = tSort[iS]
    rec, cat = rec.Rec, rec.Key -- Record is the structure and key is the type
    if(isstring(rec.Txt)) then -- In case there is something for compilation
      F:Write("["); F:Write(sEq); F:Write("["); F:Write(cat); F:Write(sEq)
      F:Write(rec.Txt:Trim()); F:Write("]"); F:Write(sEq); F:Write("]\n");
    else F:Flush(); F:Close(); LogInstance("Category code mismatch "..GetReport(sHew, cat, fName, rec.Txt)); return false end
  end; F:Flush(); F:Close(); LogInstance("Success "..GetReport(sHew, fName)); return true
end

--[[
 * Save/Load the category generation
 * vEq    > Amount of internal comment depth ( when invalid uses header )
 * sPref  > Prefix used on importing ( if none uses instance prefix )
 * bExp   > Forces the input from the export folder.( defaults to DSV )
]]
function ImportCategory(vEq, sPref, bExp)
  if(SERVER) then LogInstance("Working on server"); return true end
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref)); return false end
  local nEq, tHew = math.max(math.floor(tonumber(vEq) or 0), 0), PATTEM_EXCATHED
  local sHew, sFunc = tHew.Fmt:format(fPref, nEq), debug.getinfo(1).name
  local sSnam = (TOOLNAME_PL.."category"):lower()
  local sSors = (bExp and DIRPATH_EXP or DIRPATH_DSV)
  local fName = GetLibraryPath(sSors, fPref, sSnam)
  local F = GetReader(GetConcat(sPref,".",sFunc))
  if(F:Open(fName):IsDeny()) then return false end
  if(nEq == 0) then -- In case category offset is not provided
    local sRow = F:GetScan(); if(not sRow) then
      LogInstance("Intern header missing "..GetReport(sHew,fName)); return false end
    local sPar = sRow:match(tHew.Hdr); if(not sPar) then
      LogInstance("Intern header mismatch "..GetReport(sHew,fName)); return false end
    local tPar = tHew.Sym:Explode(sPar:match(tHew.Par):Trim():sub(2,-2):Trim())
    nEq = math.max(math.floor(tonumber(tPar[2]) or 0), 0); if(nEq <= 0) then
      LogInstance("Marker length error "..GetReport(sHew,nEq,vEq,fName)); return false end
    sHew = tHew.Fmt:format(fPref, nEq)
    LogInstance("Intern success "..GetReport(sHew,sPar,fName))
  end
  local tCat, sEq, nLen = TABLE_CATEGORIES, ("="):rep(nEq), (nEq + 2)
  local cFr, cBk = GetConcat("[", sEq, "["), GetConcat("]", sEq, "]")
  local sPar, isPar, sRow = "", false, F:GetLine()
  while(not F:IsDone()) do
    if(not IsBlank(sRow)) then
      local sFr, sBk = sRow:sub(1,nLen), sRow:sub(-nLen,-1)
      if(sFr == cFr and sBk == cBk) then -- Check for line markers
        sRow, isPar, sPar = sRow:sub(nLen+1,-1), true, "" end
      if(sFr == cFr and not isPar) then -- Starts here and ends elsewhere
        sPar, isPar = sRow:sub(nLen+1,-1).."\n", true -- Skip the marker
      elseif(sBk == cBk and isPar) then -- Currently processed ends here
        sPar, isPar = sPar..sRow:sub(1,-nLen-1), false -- Skip the marker
        local tBoo = sEq:Explode(sPar) -- Explode the pair on the delimiter
        local key, txt = tBoo[1]:Trim(), tBoo[2]
        if(not IsBlank(key)) then -- Process the key when not blank
          if(txt:find("function")) then -- A function is stored
            if(not IsDisable(key)) then -- Not disabled
              local src = txt:Trim() -- Trim the text
              local com = GetConcat("return (", src, ")")
              tCat[key] = {}; tCat[key].Txt = src
              tCat[key].Cmp = CompileString(com, key)
              local bS, vO = pcall(tCat[key].Cmp)
              if(bS) then tCat[key].Cmp = vO else tCat[key].Cmp = nil
                LogInstance("Compilation fail "..GetReport(sHew, key, vO, fName))
              end -- Compilation is successful and assigned to the track type
            else LogInstance("Key skipped "..GetReport(sHew, key, fName)) end
          else LogInstance("Function missing "..GetReport(sHew, key ,fName)) end
        else LogInstance("Name missing "..GetReport(sHew, txt, fName)) end
      else sPar = GetConcat(sPar, sRow, "\n") end
    end; sRow = F:GetLine()
  end; if(F:Finish():IsDeny()) then return false end
  LogInstance("Success "..GetReport(sHew, fName)); return true
end

--[[
 * This function exports a given table to DSV file format
 * It is used by the player when he wants to export the
 * whole database to a delimiter separator format file
 * sTable > The table you want to export
 * sPref  > The external data prefix to be used
 * sDelim > What delimiter is the server using ( default tab )
 * bExp   > Forces the input from the export folder.( defaults to DSV )
]]
function ExportDSV(sTable, sPref, sDelim, bExp)
  if(SERVER) then LogInstance("Working on server"); return true end
  if(not isstring(sTable)) then
    LogInstance("Table mismatch "..GetReport(sTable)); return false end
  local sDelim, tHea = tostring(sDelim or OPSYM_DELIMIT):sub(1,1), FORM_HEADEREXP
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref), sTable); return false end
  local tHew, sMoDB = PATTEM_EXDSVHED, MODE_DATABASE
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return false end
  local sHew, sFunc = tHew.Fmt:format(fPref, sTable, sDelim), debug.getinfo(1).name
  if(IsFlag("en_dsv_datalock")) then
    LogInstance("User disabled "..GetReport(sHew), sTable); return true end
  if(IsGenericDB(sTable)) then
    LogInstance("Generic database "..GetReport(sHew), sTable); return true end
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(sHew), sTable); return false end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition "..GetReport(sHew), sTable); return false end
  local sSors, qData, Q = (bExp and DIRPATH_EXP or DIRPATH_DSV), {}
  local fName = GetLibraryPath(sSors, fPref, defTab.Name)
  if(sMoDB == "SQL") then
    local qIndx = FORM_KEYSTMT:format(sFunc, sTable)
    Q = makTab:Get(qIndx); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
      Q = makTab:Select():Order(unpack(tQ.O)):Store(qIndx):Get(qIndx) end
    if(not IsHere(Q)) then
      LogInstance("Build statement failed "..GetReport(sHew, fName, qIndx), sTable); return false end
    qData = sql.Query(Q); if(not qData and isbool(qData)) then
      LogInstance("SQL exec error "..GetReport(sHew, fName, sql.LastError(), Q), sTable); return false end
    if(not IsHere(qData) or IsEmpty(qData)) then
      LogInstance("No data found "..GetReport(sHew, fName, Q), sTable); return false end
  elseif(sMoDB == "LUA") then
    local tCache = libCache[defTab.Name]; if(not IsHere(tCache)) then
      LogInstance("Cache missing "..GetReport(sHew, fName), sTable); return false end
    if(not makTab:Operator(sFunc, makTab, tCache, qData, fPref, sDelim)) then
      LogInstance("Cache manager error "..GetReport(sHew, fName), sTable); return false end
  end
  -- Open the file when the data is ready. Otherwise the old contents are lost
  local F = file.Open(fName, "wb", "DATA"); if(not F) then
    LogInstance("Open fail "..GetReport(sHew, fName), sTable); return false end
  F:Write(tHea.Src:format(sFunc, sHew:sub(2,-2), GetDateTime(), sMoDB))
  F:Write(tHea.Tco:format(sTable, makTab:GetColumnList(sDelim)))
  if(Q) then F:Write(tHea.Qry:format(#qData, Q)) end
  for iR = 1, #qData do local aRow = makTab:GetRowToArray(qData[iR])
    if(not makTab:ArrayMatch(aRow, true, "\"", true)) then F:Flush(); F:Close(); return false end
    if(not makTab:Trigger("ExportDSV", aRow)) then F:Flush(); F:Close(); return false end
    F:Write(defTab.Name); F:Write(sDelim); F:Write(table.concat(aRow, sDelim)); F:Write("\n")
  end -- Matching will not crash as it is matched during insertion
  F:Flush(); F:Close(); LogInstance("Success "..GetReport(sHew, fName), sTable); return true
end

--[[
 * Import table data from DSV database created earlier
 * sTable > Table definition KEY being imported ( or a file )
 * bComm  > Calls TABLE:Record(arLine) when set to true
 * sPref  > Prefix used on importing ( optional )
 * sDelim > Delimiter separating the values
 * bExp   > Forces the input from the export folder.( defaults to DSV )
 * bRef   > Refresh the internal database with the ones from the source
]]
function ImportDSV(sTable, bComm, sPref, sDelim, bExp, bRef)
  local sTable = tostring(sTable or ""); if(IsBlank(sTable)) then
    LogInstance("Table mismatch "..GetReport(sTable)); return false end
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref), sTable); return false end
  local bFile, tHew, sHew = file.Exists(sTable, "DATA"), PATTEM_EXDSVHED
  local sDelim, sFunc, fName = tostring(sDelim or OPSYM_DELIMIT):sub(1,1), debug.getinfo(1).name
  local sMoDB, bRef = MODE_DATABASE, tobool(bRef)
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return false end
  if(bFile) then fName = sTable -- Use the settings form the file or override
    LogInstance("Reading configuration "..GetReport(fName))
    local F = file.Open(fName, "rb", "DATA"); if(not F) then
      LogInstance("Open fail "..GetReport(fName)); return false end
    local sRow = F:ReadLine(); F:Close() -- Read the file header
    local sPar = sRow:match(tHew.Hdr); if(not sPar) then
      LogInstance("Intern header missing "..GetReport(fName)); return false end
    local tPar = tHew.Sym:Explode(sPar:match(tHew.Par):Trim():sub(2,-2):Trim())
    local bDem = (tPar[3] and not IsBlank(tPar[3]))
    fPref, sTable = tPar[1]:Trim(), tPar[2]:Trim()
    sDelim = tostring(bDem and tPar[3] or sDelim):sub(1,1)
    sHew = tHew.Fmt:format(fPref, sTable, sDelim)
  else sHew = tHew.Fmt:format(fPref, sTable, sDelim) end
  if(IsBlank(fPref)) then -- The first argument is considered to be a table nick
    LogInstance("Prefix mismatch "..GetReport(fPref,sPref), sTable); return false end
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(sHew,fName), sTable); return false end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition "..GetReport(sHew,fName), sTable); return false end
  if(bFile) then
    LogInstance("Intern "..GetReport(sHew,fName), sTable)
  else
    local sSors = (bExp and DIRPATH_EXP or DIRPATH_DSV)
    fName = GetLibraryPath(sSors, fPref, defTab.Name)
    LogInstance("Extern "..GetReport(sHew,fName), sTable)
  end
  local F = GetReader(GetConcat(sTable,".",sPref,".",sFunc))
  if(F:Open(fName):IsDeny()) then return false end
  if(bComm and sMoDB == "SQL") then
    sql.Query(makTab:Begin():Get()); LogInstance("Begin "..GetReport(sHew,fName), sTable)
  end
  local sRow, iD = F:GetLine(), makTab:GetColumnID("LINEID")
  local tID, nErr = {}, 0 -- Last line ID by primary key and rows skipped
  while(not F:IsDone()) do
    if(not (IsBlank(sRow) or IsDisable(sRow))) then
      local aRow = sDelim:Explode(sRow)
      if(table.remove(aRow, 1) ~= defTab.Name) then F:Deny()
        LogInstance("Internal table mismatch "..GetReport(sHew, sRow), sTable); break end
      if(#aRow ~= defTab.Size) then F:Deny()
        LogInstance("Internal data mismatch "..GetReport(sHew, sRow), sTable); break end
      if(not makTab:Trigger(sFunc, aRow)) then F:Deny(); break end
      -- The table index needs line ID being sequential for every primary key
      local vK, nID = makTab:Match(aRow[1],1,false,"",true,true), tonumber(aRow[iD])
      if(not IsHere(vK) or nID ~= ((tID[vK] or 0) + 1)) then nErr = nErr + 1
        LogInstance("Scatter line ID "..GetReport(sHew, aRow[iD], aRow[1], fName), sTable)
      else tID[vK] = nID -- Skip the wrong rows and keep the others
        if(bComm and bRef and nID == 1) then makTab:Erase(aRow[1]) end
        if(bComm and not makTab:Record(aRow)) then nErr = nErr + 1 end
      end
    end; sRow = F:GetLine()
  end
  if(bComm and sMoDB == "SQL") then -- Always close the transaction
    sql.Query(makTab:Commit():Get()); LogInstance("Commit "..GetReport(sHew, fName), sTable) end
  if(F:Finish():IsDeny()) then return false end
  if(nErr > 0) then LogInstance("Skipped rows "..GetReport(sHew, nErr, fName), sTable); return false end
  LogInstance("Success "..GetReport(sHew,fName), sTable); return true
end

--[[
 * This function synchronizes extended database records loaded by the server and client
 * It is used by addon creators when they want to add extra pieces
 * sTable > The table you want to sync
 * tData  > Data you want to add as extended records for the given table
 * bRepl  > If set to /true/ replaces persisting records with the addon
 * sPref  > The external data prefix to be used
 * sDelim > What delimiter is the server using
]]
function SynchronizeDSV(sTable, tData, bRepl, sPref, sDelim)
  if(not isstring(sTable)) then
    LogInstance("Table mismatch "..GetReport(sTable)); return false end
  local sDelim, fData = tostring(sDelim or OPSYM_DELIMIT):sub(1,1), {}
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref), sTable); return false end
  local tHew, sMoDB = PATTEM_EXDSVHED, MODE_DATABASE
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return nil end
  local sHew = tHew.Fmt:format(fPref, sTable, sDelim)
  if(IsFlag("en_dsv_datalock")) then
    LogInstance("User disabled "..GetReport(sHew),sTable); return true end
  local tHea = FORM_HEADEREXP; if(IsGenericDB(sTable)) then
    LogInstance("Generic database "..GetReport(sHew),sTable); return true end
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(sHew),sTable); return false end
  local defTab, iD = makTab:GetDefinition(), makTab:GetColumnID("LINEID")
  local sFunc, tKeys = debug.getinfo(1).name, table.GetKeys(tData)
  local fName = GetLibraryPath(DIRPATH_DSV, fPref, defTab.Name)
  if(file.Exists(fName, "DATA")) then
    local I = GetReader(GetConcat(sTable,".",sPref,".",sFunc))
    if(I:Open(fName):IsDeny()) then return false end
    local sRow = I:GetLine()
    while(not I:IsDone()) do
      if((not IsBlank(sRow)) and (not IsDisable(sRow))) then
        local aRow = sDelim:Explode(sRow)
        if(table.remove(aRow, 1) ~= defTab.Name) then I:Deny()
          LogInstance("Internal table mismatch "..GetReport(sHew, sRow, fName), sTable); break end
        if(#aRow ~= defTab.Size) then I:Deny()
          LogInstance("Internal data mismatch "..GetReport(sHew, sRow, fName), sTable); break end
        if(not makTab:Trigger("ImportDSV", aRow)) then I:Deny(); break end
        if(not makTab:ArrayMatch(aRow,false,"",true,true)) then I:Deny(); break end
         -- Where the line ID must be read from. Validate the value
        local vK = aRow[1]; if(not fData[vK]) then fData[vK] = {Size = 0} end
        local fRec, vID, nID = fData[vK], aRow[iD]; nID = (tonumber(vID) or 0)
        if((fRec.Size < 0) or (nID <= fRec.Size) or ((nID - fRec.Size) ~= 1)) then
          LogInstance("Scatter line ID "..GetReport(sHew, vID, vK, fName),sTable); I:Deny(); break end
        fRec.Size = nID; fRec[nID] = {}; local fRow = fRec[nID] -- Register the new line
        for iC = 1, defTab.Size do fRow[iC] = aRow[iC] end -- Transfer the extracted data
      end; sRow = I:GetLine() -- Read the next row
    end -- The file contents are read locally then converted
    if(I:Finish():IsDeny()) then return false end
  else LogInstance("Creating file "..GetReport(sHew, fName),sTable) end
  for iK = 1, #tKeys do -- Check the given table and match the key
    local oK = tKeys[iK] -- The key provided by the track pack creator
    local tRec = tData[oK] -- The record identified by this key
    local vK = makTab:Match(oK,1,false,"",true,true); if(not IsHere(vK)) then
      LogInstance("Primary key mismatch "..GetReport(sHew,oK),sTable); return false end
    if(tostring(oK) ~= tostring(vK)) then tData[vK] = tRec; tData[oK] = nil
      LogInstance("Primary key remap "..GetReport(sHew, oK), sTable) end
    for iR = 1, #tRec do -- Validate and assign for export
      local aRow = tRec[iR]; table.insert(aRow, 1, vK) -- Fill the PK for the routines
      local vID = aRow[iD] -- Read the processed row reference and grab the line ID
      local iID = math.floor(tonumber(vID) or (IsDisable(vID) and iR or 0))-- Convert number
      -- Where the line ID must be read from. Skip the key itself and convert disabled value
      if(iR == iID) then aRow[iD] = iID else -- Validate the line ID having sequential values
        LogInstance("Discontinuity ID " -- After line ID validation assigned in the slot
          ..GetReport(sHew, iR, vID, iID, vK), sTable); return false end
      if(not makTab:ArrayMatch(aRow,false,"",true,true)) then -- Do a value matching
        LogInstance("Matching failed " -- Store the matched value in the original
          ..GetReport(sHew, iR, vID, iID, vK), sTable); return false end
      -- Check whenever triggers are available. Run them if present
      if(not makTab:Trigger("ImportDSV", aRow)) then return false end
    end -- Register the read line to the output file
    if(bRepl) then -- Replace the data when enabled overwrites the file data
      if(tData[vK] and fData[vK]) then -- Both places have the same model
        fData[vK] = tRec; fData[vK].Size = #tRec -- Replace with the new model
      elseif(tData[vK] and not fData[vK]) then -- Author added a new piece
        fData[vK] = tRec; fData[vK].Size = #tRec -- We have to add the piece as well
      elseif(not tData[vK] and fData[vK]) then -- The piece was removed by the author
        -- Do nothing. The data has to be preserved and the old piece stored
      else LogInstance("Internal key mismatch "..GetReport(sHew, bRepl, vK),sTable); return false end
    else -- Replace is not enabled so add the new stuff and keep the old ones
      if(tData[vK] and fData[vK]) then -- Both places have the same model
        -- Do nothing. Replace is not enabled, and the old piece configuration must remain
      elseif(tData[vK] and not fData[vK]) then -- Author added a new piece
        fData[vK] = tRec; fData[vK].Size = #tRec -- We have to add the piece as well
      elseif(not tData[vK] and fData[vK]) then -- The piece was removed by the author
        -- Do nothing. The data has to be preserved and the old piece stored
      else LogInstance("Internal key mismatch "..GetReport(sHew, bRepl, vK),sTable); return false end
    end
  end
  local tSort = Arrange(fData); if(not tSort) then
    LogInstance("Sorting failed "..GetReport(sHew),sTable); return false end
  local O = file.Open(fName, "wb" ,"DATA"); if(not O) then
    LogInstance("Open fail "..GetReport(sHew,fName),sTable); return false end
  O:Write(tHea.Src:format(sFunc, sHew:sub(2,-2), GetDateTime(), sMoDB))
  O:Write(tHea.Tco:format(sTable, makTab:GetColumnList(sDelim)))
  for iS = 1, tSort.Size do
    local sKey = tSort[iS].Key -- Extract sorted key
    local fRec = fData[sKey] -- Index the data pool
    for iR = 1, fRec.Size do local fRow = fRec[iR]
      if(not makTab:Trigger("Record", fRow)) then O:Flush(); O:Close(); return false end
      O:Write(defTab.Name); O:Write(sDelim) -- Write down the table name for unified source
      if(not makTab:ArrayMatch(fRow, true, "\"", true)) then O:Flush(); O:Close(); return false end
      if(not makTab:Trigger("ExportDSV", fRow)) then O:Flush(); O:Close(); return false end
      O:Write(table.concat(fRow, sDelim)); O:Write("\n")
    end
  end; O:Flush(); O:Close()
  LogInstance("Success "..GetReport(sHew,fName),sTable); return true
end

function TranslateDSV(sTable, sPref, sDelim, bExp)
  if(not isstring(sTable)) then
    LogInstance("Table mismatch "..GetReport(sTable)); return false end
  local tHew, sHew, sSrc = PATTEM_EXDSVHED
  local bFile, sMos, sSrc = file.Exists(sTable, "DATA"), "rc-"
  local sDelim = tostring(sDelim or OPSYM_DELIMIT):sub(1,1)
  local sMoDB, sFunc = MODE_DATABASE, debug.getinfo(1).name
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return nil end
  local fPref, tHea = tostring(sPref or GetInstPrefix()):lower(), FORM_HEADEREXP
  if(bFile) then sSrc = sTable -- Use the settings form the file or override
    LogInstance("Reading configuration "..GetReport(sSrc))
    local F = file.Open(sSrc, "rb", "DATA"); if(not F) then
      LogInstance("Open fail "..GetReport(sSrc)); return false end
    local sRow = F:ReadLine(); F:Close() -- Read the file header
    local sPar = sRow:match(tHew.Hdr); if(not sPar) then
      LogInstance("Intern header missing "..GetReport(sSrc)); return false end
    local tPar = tHew.Sym:Explode(sPar:match(tHew.Par):Trim():sub(2,-2):Trim())
    local bDem = (tPar[3] and not IsBlank(tPar[3]))
    fPref, sTable = tPar[1]:Trim():lower(), tPar[2]:Trim()
    sDelim = tostring(bDem and tPar[3] or sDelim):sub(1,1)
    sHew = tHew.Fmt:format(fPref, sTable, sDelim)
  else sHew = tHew.Fmt:format(fPref, sTable, sDelim) end
  if(IsBlank(fPref)) then -- The first argument is considered to be a table nick
    LogInstance("Prefix mismatch "..GetReport(sPref, fPref), sTable); return false end
  if(IsFlag("en_dsv_datalock")) then
    LogInstance("User disabled "..GetReport(sHew),sTable); return true end
  if(IsGenericDB(sTable)) then
    LogInstance("Generic database "..GetReport(sHew),sTable); return true end
  local makTab = GetBuilderNick(sTable); if(not IsHere(makTab)) then
    LogInstance("Missing table builder "..GetReport(sHew),sTable); return false end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Missing table definition "..GetReport(sHew),sTable); return false end
  if(bFile) then
    LogInstance("Intern "..GetReport(sHew,sSrc), sTable)
  else
    local sSors = (bExp and DIRPATH_EXP or DIRPATH_DSV)
    sMos, sSrc = (bExp and "ex-" or "sv-"), GetLibraryPath(sSors, fPref, defTab.Name)
    LogInstance("Extern "..GetReport(sHew,sSrc), sTable)
  end
  local S = GetReader(GetConcat(sTable,".",sPref,".",sFunc))
  if(S:Open(sSrc):IsDeny()) then return false end
  local sFpr = FORM_PREFIXFMT:format(sMoDB:lower(), sMos.."tr", fPref)
  local sDes = GetLibraryPath(DIRPATH_EXP, sFpr, defTab.Name)
  local I = file.Open(sDes, "wb", "DATA"); if(not I) then
    LogInstance("Open fail "..GetReport(sHew, sDes),sTable); return false end
  I:Write(tHea.Src:format(sFunc, sHew:sub(2,-2), GetDateTime(), sMoDB))
  I:Write(tHea.Das:format(S:GetPath()))
  I:Write(tHea.Tco:format(sTable, makTab:GetColumnList(sDelim)))
  local sFr, sBk = sTable:upper()..":Record({", "})\n"
  local sRow = S:GetLine()
  while(not S:IsDone()) do
    if(not (IsBlank(sRow) or IsDisable(sRow))) then
      local aRow = sDelim:Explode(sRow)
      if(table.remove(aRow, 1) ~= defTab.Name) then S:Deny()
        LogInstance("Internal table mismatch "..GetReport(sHew, sRow), sTable); break end
      if(#aRow ~= defTab.Size) then S:Deny()
        LogInstance("Internal data mismatch "..GetReport(sHew, sRow), sTable); break end
      if(not makTab:Trigger("Record", aRow)) then S:Deny(); break end
      if(not makTab:Trigger("ImportDSV", aRow)) then S:Deny(); break end
      if(not makTab:ArrayMatch(aRow, true, "\"", true)) then S:Deny(); break end
      if(not makTab:Trigger("ExportDSV", aRow)) then S:Deny(); break end
      I:Write(sFr); I:Write(table.concat(aRow, ", ")); I:Write(sBk)
    end; sRow = S:GetLine()
  end; I:Flush(); I:Close()
  if(S:Finish():IsDeny()) then return false end
  LogInstance("Success "..GetReport(sHew, sSrc),sTable); return true
end

--[[
 * This function adds the desired database prefix to the auto-include list
 * It is used by addon creators when they want automatically include pieces
 * sProg  > The program which registered the DSV (def caller script)
 * sPref  > The external data prefix to be added (mandatory)
 * sDelim > The delimiter to be used for processing (def tab)
 * bSkip  > Skip addition for the DSV prefix if exists (def true)
]]
function RegisterDSV(sProg, sPref, sDelim, bSkip)
  local sProg = GetEmpty(sProg, nil, debug.getinfo(2).source); if(IsBlank(sProg)) then
    LogInstance("Program empty "..GetReport(sProg, sPref, sDelim)) end
  local fPref = tostring(sPref or GetInstPrefix()):lower(); if(IsBlank(fPref)) then
    LogInstance("Prefix mismatch "..GetReport(sProg, sPref, fPref)); return false end
  if(CLIENT and game.SinglePlayer()) then
    LogInstance("Same machine "..GetReport(sProg, sPref)); return true end
  if(IsFlag("en_dsv_datalock")) then
    LogInstance("User disabled "..GetReport(sProg, sPref)); return true end
  local sDelim, sMiss = tostring(sDelim or OPSYM_DELIMIT):sub(1,1), MISS_NOAV
  local fName = GetLibraryPath(DIRPATH_SET, NAME_LIBRARY, "_dsv")
  local bSkip = ((bSkip or not IsHere(bSkip)) and true or false)
  if(bSkip or IsExact(fPref)) then
    local sFunc = debug.getinfo(1).name
    if(file.Exists(fName, "DATA")) then local fPool = {}
      local F = GetReader(GetConcat(sProg,".",fPref,".",sFunc))
      if(F:Open(fName):IsDeny()) then return false end
      local sRow = F:GetLine()
      while(not F:IsDone()) do
        if(not IsBlank(sRow)) then local isAct = true
          if(IsDisable(sRow)) then isAct, sRow = false, sRow:sub(2,-1) end
          local tab = sDelim:Explode(sRow)
          local nam, exa = tab[1], IsExact(tab[1])
          local prf = GetTypePrefix(exa and nam:sub(2, -1) or nam)
          local src = tostring(tab[2] or sMiss):Trim()
          local inf = fPool[prf]; if(not inf) then
            fPool[prf] = {Size = 0}; inf = fPool[prf] end
          table.insert(inf, {isAct and "V" or "X", src}); inf.Size = inf.Size + 1
        end; sRow = F:GetLine()
      end
      if(F:Finish():IsDeny()) then return false end -- Index prefix entries list
      local fInf = fPool[GetTypePrefix(IsExact(fPref) and fPref:sub(2,-1) or fPref)]
      if(fInf) then -- There are entries in the file for this prefix
        for iP = 1, fInf.Size do local fTab = fInf[iP]
          if(sProg == fTab[2]) then -- The same source has registered this prefix previously
            LogInstance("Exists entry "..GetReport(iP, fPref, fTab[2])); return true
          else -- The prefix requested is not matched to the current entry so check next
            LogInstance("Prefix entry "..GetReport(iP, fPref, fTab[2]))
          end -- Process every entry and report the match status
        end -- The requested source for this prefix has not been found in the list
      end -- The prefix is added anyway in this case to raise addon conflicts error
    else LogInstance("Missing source "..GetReport(sProg, fPref, fName)) end
  end
  local F = file.Open(fName, "ab" ,"DATA"); if(not F) then
    LogInstance("File error "..GetReport(sProg, fPref, fName)); return false end
  F:Write(fPref); F:Write(sDelim); F:Write(tostring(sProg or sMiss)); F:Write("\n"); F:Flush(); F:Close()
  LogInstance("Register "..GetReport(sProg, fPref)); return true
end

--[[
 * This function cycles all the lines made via @RegisterDSV(sProg, sPref, sDelim, bSkip)
 * or manually added and loads all the content bound by the prefix line read
 * to the database. It is used by addon creators when they want automatically
 * include and auto-process their custom pieces. The addon creator must
 * check if the PIECES file is created before calling this function
 * sDelim > The delimiter to be used while processing the DSV list
]]
function ProcessDSV(sDelim)
  local sDelim = tostring(sDelim or OPSYM_DELIMIT):sub(1,1)
  local sFunc, lbNam = debug.getinfo(1).name, NAME_LIBRARY
  local fName = GetLibraryPath(DIRPATH_SET, lbNam, "_dsv")
  local F = GetReader(GetConcat(lbNam,".",sFunc))
  LogInstance("Begin "..GetReport(sDelim,fName))
  if(F:Open(fName):IsDeny()) then return false end
  local sRow, tPro = F:GetLine(), {}
  while(not F:IsDone()) do
    if(not IsBlank(sRow)) then
      if(IsDisable(sRow)) then
        LogInstance("Disable "..GetReport(sRow))
      else -- In case the line is not empty load the prefix
        local tInf = sDelim:Explode(sRow)
        local fPrf = GetStrip(tostring(tInf[1] or ""):Trim())
        local fSrc = GetStrip(tostring(tInf[2] or ""):Trim())
        if(not IsBlank(fPrf)) then -- Is there something
          local tSor = (tPro[fPrf] or {Size = 0}); tPro[fPrf] = tSor
          tSor.Size = (tSor.Size + 1); table.insert(tSor, fSrc)
        end -- If the line is disabled/comment
      end
    end; sRow = F:GetLine()
  end
  if(F:Finish():IsDeny()) then return false end
  local sGen = DBEXP_PREFGEN
  local sFms, sPL = FORM_PREFIXDSV, TOOLNAME_PL
  local sDsv = GetLibraryPath(DIRPATH_DSV)
  for prf, tab in pairs(tPro) do
    if(tab.Size > 1) then
      LogInstance("Refuse "..GetReport(prf, tab.Size, fName))
      for iD = 1, tab.Size do
        LogInstance("Entry "..GetReport(iD, prf, tab[iD])) end
    elseif(IsExact(prf)) then
      LogInstance("Direct "..GetReport(prf, tab.Size, tab[1]))
    else
      RunBuilderCount(function(makTab, iD)
        local defTab = makTab:GetDefinition()
        local srNam = (sPL..defTab.Nick):lower()
        local srGen = sFms:format(sGen, srNam):lower()
        local srDsv = sFms:format(prf, srNam):lower()
        if(defTab.Nick == "PIECES" and CLIENT) then
          local sNick = "CATEGORY" -- Localize file nick
          local srNam = (sPL..sNick):lower() -- Read table
          local srGen = sFms:format(sGen, srNam):lower()
          local srDsv = sFms:format(prf, srNam):lower()
          if(not file.Exists(GetConcat(sDsv, srGen), "DATA")) then
            if(file.Exists(GetConcat(sDsv, srDsv), "DATA")) then
              if(not ImportCategory(3, prf)) then
                LogInstance("Failed "..GetReport(prf, srDsv), sNick); return false end
            else LogInstance("Missing "..GetReport(prf, srDsv), sNick) end
          else LogInstance("Generic "..GetReport(prf, srGen), sNick) end
        end -- Category is loaded in prior to be able to fill missing gaps
        if(not file.Exists(GetConcat(sDsv, srGen), "DATA")) then
          if(file.Exists(GetConcat(sDsv, srDsv), "DATA")) then
            if(not ImportDSV(defTab.Nick, true, prf)) then -- Continue with the other tables
              LogInstance("Failed "..GetReport(prf, srDsv), defTab.Nick) end
          else LogInstance("Missing "..GetReport(prf, srDsv), defTab.Nick) end
        else LogInstance("Generic "..GetReport(prf, srGen), defTab.Nick) end
        return true
      end)
    end
  end; LogInstance("Success "..GetReport(sDelim,fName)); return true
end

--[[
 * This function adds the extracted addition for given model to a list
 * sModel > The model to be checked for additions
 * makTab > Reference to additions table builder
 * qList  > The list to insert the found additions
]]
function SetAdditionsRUN(sModel, qList)
  local makTab = GetBuilderNick("ADDITIONS"); if(not IsHere(makTab)) then
    LogInstance("Table builder missing "..GetReport(sModel)); return false end
  local defTab = makTab:GetDefinition(); if(not IsHere(defTab)) then
    LogInstance("Table definition missing "); return false end
  local sMoDB = MODE_DATABASE -- Read database mode
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return false end
  local sFunc, qData = debug.getinfo(1).name
  if(sMoDB == "SQL") then
    local qModel = makTab:Match(tostring(sModel or ""), 1, true)
    local qIndx = FORM_KEYSTMT:format(sFunc, "ADDITIONS")
    local Q = makTab:Get(qIndx, qModel); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
      Q = makTab:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, qModel) end
    if(not IsHere(Q)) then LogInstance("Build statement failed "..GetReport(qIndx,qModel)); return false end
    qData = sql.Query(Q); if(not qData and isbool(qData)) then
      LogInstance("SQL exec error "..GetReport(sql.LastError(), Q)); return false end
    if(not IsHere(qData) or IsEmpty(qData)) then return true end
  elseif(sMoDB == "LUA") then
    local iCnt = 0; qData = {}
    local tCache = libCache[defTab.Name]
    local coMo = makTab:GetColumnName(1)
    local coLn = makTab:GetColumnName(4)
    for mod, rec in pairs(tCache) do
      if(mod == sModel) then
        for iD = 1, rec.Size do iCnt = (iCnt + 1)
          qData[iCnt] = {[coMo] = mod}
          for iC = 2, defTab.Size do
            local sN = defTab[iC][1]
            qData[iCnt][sN] = rec[iD][sN]
          end
        end
      end
    end
    local tSort = Arrange(qData, coMo, coLn); if(not tSort) then
        LogInstance("Sort cache mismatch"); return false end; table.Empty(qData)
    for iD = 1, tSort.Size do qData[iD] = tSort[iD].Rec end
  end -- If there are no additions selected for this model exit
  if(not IsHere(qData) or IsEmpty(qData)) then return true end
  for iD = 1, #qData do table.insert(qList, qData[iD]) end; return true
end

--[[
 * This function extracts some track type from the database and creates
 * dedicated autorun control script files adding the given type argument
 * to the database by using external plugable DSV prefix list
 * sType > Track type or prefix the DSV files are created for
 * bSet  > Export via direct data set insertions
]]
function ExportTypeRUN(sType, bSet)
  if(SERVER) then
    LogInstance("Working on server"); return end
  if(not isstring(sType)) then
    LogInstance("Type mismatch "..GetReport(sType)); return end
  local sType, sPref = GetTypeConfig(sType); if(IsBlank(sType)) then
    LogInstance("Type is empty "..GetReport(sType)); return end
  local sMoDB, sFunc = MODE_DATABASE, debug.getinfo(1).name
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode "..GetReport(sType)); return end
  local tPat = (bSet and PATTEX_AUTOSET or PATTEX_AUTORUN)
  local fMon =  GetConcat("[", sMoDB:lower(), "-",tPat.Suf,"]")
  local sS = GetLibraryPath(DIRPATH_SET, tPat.Exp:format(TOOLNAME_NL))
  local sN = GetLibraryPath(DIRPATH_EXP, fMon, tPat.Exp:format(sPref))
  local makP = GetBuilderNick("PIECES"); if(not makP) then
    LogInstance("Missing pieces builder "..GetReport(sType)); return end
  local defP = makP:GetDefinition(); if(not defP) then
    LogInstance("Missing pieces definition "..GetReport(sType)); return end
  local makA = GetBuilderNick("ADDITIONS"); if(not makA) then
    LogInstance("Missing additions builder "..GetReport(sType)); return end
  local defA = makA:GetDefinition(); if(not defA) then
    LogInstance("Missing additions definition "..GetReport(sType)); return end
  local makR = GetBuilderNick("PHYSPROPERTIES"); if(not makR) then
    LogInstance("Missing physproperties builder "..GetReport(sType)); return end
  local defR = makR:GetDefinition(); if(not defR) then
    LogInstance("Missing physproperties definition "..GetReport(sType)); return end
  local qContents = {}; RunBuilderCount(function(makTab, iD)
    qContents[makTab:GetDefinition().Nick] = {}; return true end)
  if(sMoDB == "SQL") then
    RunBuilderCount(function(makTab, iD)
      local defTab = makTab:GetDefinition()
      if(defTab.Nick == "ADDITIONS") then return true end
      local qIndx = FORM_KEYSTMT:format(sFunc, defTab.Nick)
      if(not RunComponentType(sType, function(iTy, sTy)
        local qTy = makTab:Match(sTy, makTab:GetColumnID("TYPE"), true)
        local Q = makTab:Get(qIndx, qTy); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
          Q = makTab:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(qIndx):Get(qIndx, qTy) end
        if(not Q) then
          LogInstance("Build statement failed "..GetReport(qIndx,qTy),defTab.Nick); return false end
        local qData = sql.Query(Q); if(not qData and isbool(qData)) then
          LogInstance("SQL exec error "..GetReport(sql.LastError(), Q),defTab.Nick); return false end
        if(not IsHere(qData) or IsEmpty(qData)) then
          LogInstance("No data found "..GetReport(Q)); return true end
        for iR = 1, #qData do table.insert(qContents[defTab.Nick], qData[iR]) end; return true
      end)) then LogInstance("Pieces component error", defTab.Nick); return end; return true
    end)
  elseif(sMoDB == "LUA") then
    RunBuilderCount(function(makTab, iD)
      local defTab = makTab:GetDefinition()
      if(defTab.Nick == "ADDITIONS") then return true end
      local cahTab = libCache[defTab.Name]; if(not IsHere(cahTab)) then
        LogInstance("Cache missing",defTab.Nick); return false end
      if(not RunComponentType(sType, function(iTy, sTy)
        if(not makTab:Operator(sFunc, sTy, makTab, cahTab, qContents[defTab.Nick])) then
          LogInstance("Cache manager error "..GetReport(iTy, sTy),defTab.Nick); return false end
        return true end)) then LogInstance("Component error", defTab.Nick); return end; return true
    end)
  end
  local qPieces = qContents[defP.Nick]
  if(not (IsHere(qPieces) and IsHere(qPieces[1]))) then
    LogInstance("Export content missing", defP.Nick) end
  local qPhysprops = qContents[defR.Nick]
  if(not (IsHere(qPhysprops) and IsHere(qPhysprops[1]))) then
    LogInstance("Export content missing", defR.Nick) end
  local fE = file.Open(sN, "wb", "DATA"); if(not fE) then
    LogInstance("Generate fail "..GetReport(sN),defP.Nick); return false end
  local qAdditions, fmSQL = qContents[defA.Nick], PATTEX_SQLTRG
  local sSufx, tCom = NAME_LIBSUFX, TOKEN_COMMENT
  local fS = GetReader(GetConcat(sPref,".",sFunc))
  if(fS:Open(sS):IsDeny()) then fE:Close(); return false end
  local bSkip, sIn, sRow = false, "  ", fS:GetLine()
  while(not fS:IsDone()) do sRow = sRow:gsub("%s*$", "")
    if(sRow:find(tCom[2], 1, true) and fS:GetID() == 1) then
      fE:Write(tCom[2]); fE:Write("\n"); bSkip = true
      fE:Write(tPat.Inf:format(sType, GetDateTime(), LocalPlayer():Nick()))
      fE:Write(tPat.Con:format(fS:GetPath())); sRow = fS:GetLine()
      while(not (fS:IsDone() or (sRow:Trim():find(tCom[3], 1, true)))) do
        fE:Write(sRow); fE:Write("\n"); sRow = fS:GetLine()
      end; fE:Write(tCom[3]); fE:Write(tCom[1]); fE:Write("\n")
    elseif(tPat.Var and sRow:find(tPat.Var)) then bSkip = true
      fE:Write("local myAddon, myGroup = "); fE:Write(sSufx); fE:Write(".ComponentType(\"")
      if(not RunComponentType(sType, function(iTy, sTy)
        if(iTy == 0) then
          fE:Write(sTy); fE:Write("\"")
        else
          fE:Write(", "); fE:Write("\"")
          fE:Write(sTy); fE:Write("\"")
        end; return true
      end)) then fS:Deny()
        LogInstance("Component routine error", defP.Nick); end
      fE:Write(")\n")
    elseif(tPat.Typ and sRow:find(tPat.Typ)) then bSkip = true
      if(not RunComponentType(sType, function(iTy, sTy)
        if(iTy == 0) then
          fE:Write("local myType0 = "); fE:Write(sSufx); fE:Write(".GetTypeNormal(myAddon)\n")
        else
          fE:Write("local myType"); fE:Write(tostring(iTy)); fE:Write(" = ")
          fE:Write(sSufx); fE:Write(".GetTypeNormal(myGroup and myGroup[");
          fE:Write(tostring(iTy)); fE:Write("] or myAddon)"); fE:Write("\n")
        end; return true
      end)) then fS:Deny()
        LogInstance("Component routine error", defP.Nick); end
    elseif(tPat.Cax and sRow:find(tPat.Cax)) then bSkip = true
      local iCa = 0; fE:Write("local myCategory = {")
      if(not RunComponentType(sType, function(iTy, sTy)
        local tCat = TABLE_CATEGORIES[sTy]
        if(not (istable(tCat) and tCat.Txt)) then return true end
        fE:Write((iCa == 0) and "\n" or ",\n")
        fE:Write(sIn:rep(1)); fE:Write("[myType");
        fE:Write(tostring(iTy)); fE:Write("] = {Txt = [[\n")
        fE:Write(sIn:rep(2)); fE:Write(tCat.Txt:gsub("\n","\n"..sIn:rep(2)).."\n")
        fE:Write(sIn:rep(1)); fE:Write("]]}"); iCa = iCa + 1; return true
      end)) then fS:Deny()
        LogInstance("Component routine error", defP.Nick); end
      fE:Write((iCa > 0) and "\n}\n" or "}\n")
    elseif(tPat.Wrs and sRow:find(tPat.Wrs)) then bSkip = true
      if(not RunComponentType(sType, function(iTy, sTy)
        local sID = WorkshopID(sTy) -- Try sub-type category ID
        if(not (sID and sID:len() > 0)) then sID = WorkshopID(sType) end
        if(sID and sID:len() > 0) then -- Otherwise main type ID
          fE:Write(sSufx); fE:Write(".WorkshopID(myType")
          fE:Write(tostring(iTy)); fE:Write(", \""); fE:Write(sID); fE:Write("\")\n")
        else -- Otherwise write down empty second argument
          fE:Write(sSufx); fE:Write(".WorkshopID(myType")
          fE:Write(tostring(iTy)); fE:Write(")\n")
        end; return true
      end)) then fS:Deny()
        LogInstance("Component routine error", defP.Nick); end
    elseif(tPat.Tas and sRow:find(tPat.Tas)) then bSkip = true
      local sMak = sRow:gsub(tPat.Tas, ""):gsub(",.*$", "")
      fE:Write(sRow); fE:Write("\n"); fE:Write(sIn:rep(1))
      fE:Write(tPat.Fmk:format(sMak, sMak)); fE:Write("\n")
      if(sMak == "PIECES") then
        local cTy = makP:GetColumnID("TYPE")
        local cMo = makP:GetColumnID("MODEL")
        local cLn = makP:GetColumnID("LINEID")
        if(not RunComponentType(sType, function(iTy, sTy)
          local tCat, bTy = TABLE_CATEGORIES[sTy], false
          local bCat = (istable(tCat) and tCat.Txt)
          for iR = 1, #qPieces do
            local aRow = makP:GetRowToArray(qPieces[iR])
            if(aRow[cTy] == sTy) then
              if(not bTy) then bTy = true
                if(bCat) then
                  fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write(sSufx)
                  fE:Write(".Categorize(myType"); fE:Write(tostring(iTy)); fE:Write(", "); fE:Write("[[\n")
                  fE:Write(sIn:rep(2)); fE:Write(tCat.Txt:gsub("\n","\n"..sIn:rep(2)).."\n")
                  fE:Write(sIn:rep(1)); fE:Write("]])\n")
                else
                  fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write(sSufx)
                  fE:Write(".Categorize(myType"); fE:Write(tostring(iTy)); fE:Write(")\n");
                end
                fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Begin"))
              end
              local sMo = aRow[cMo]
              if(not makP:ArrayMatch(aRow, true, "\"", true)) then
                fS:Deny(); return false end
              if(not makP:Trigger(sFunc, aRow, bSet)) then
                fS:Deny(); return false end
              fE:Write(sIn:rep(1)); fE:Write(sMak); fE:Write(":Record({")
              fE:Write(table.concat(aRow, ", ")); fE:Write("})\n")
              if(aRow[cLn] == 1) then
                if(not SetAdditionsRUN(sMo, qAdditions)) then
                  LogInstance("Addition error "..GetReport(iR,sMo)); return false end
              end
            end
          end
          if(bTy) then -- We have at least one record for that type
            fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Commit"))
          end; return true
        end)) then fS:Deny()
          LogInstance("Component routine error", defP.Nick); end
      elseif(sMak == "ADDITIONS") then
        local cMo, bTy = makA:GetColumnID("MODELBASE")
        for iR = 1, #qAdditions do
          if(not bTy) then bTy = true
            fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Begin")) end
          local aRow = makA:GetRowToArray(qAdditions[iR])
          local sMo = aRow[cMo]
          if(not makA:ArrayMatch(aRow, true, "\"", true)) then
            fS:Deny(); break end
          if(not makA:Trigger("ExportDSV", aRow, bSet)) then
            fS:Deny(); break end
          if(not makA:Trigger(sFunc, aRow, bSet)) then
            fS:Deny(); break end
          fE:Write(sIn:rep(1)); fE:Write(sMak); fE:Write(":Record({")
          fE:Write(table.concat(aRow, ", ")); fE:Write("})\n")
        end
        if(bTy) then
          fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Commit"))
        end
      elseif(sMak == "PHYSPROPERTIES") then
        local cTy = makR:GetColumnID("TYPE")
        if(not RunComponentType(sType, function(iTy, sTy)
          local bTy = false
          for iR = 1, #qPhysprops do
            local aRow = makR:GetRowToArray(qPhysprops[iR])
            if(aRow[cTy] == sTy) then
              if(not bTy) then bTy = true
                fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write(sSufx)
                fE:Write(".Categorize(myType"); fE:Write(tostring(iTy)); fE:Write(")\n");
                fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Begin"))
              end
              if(not makR:ArrayMatch(aRow, true, "\"", true)) then
                fS:Deny(); return false end
              if(not makR:Trigger("ExportDSV", aRow, bSet)) then
                fS:Deny(); break end
              if(not makR:Trigger(sFunc, aRow, bSet)) then
                fS:Deny(); break end
              fE:Write(sIn:rep(1)); fE:Write(sMak); fE:Write(":Record({")
              fE:Write(table.concat(aRow, ", ")); fE:Write("})\n")
            end
          end
          if(bTy) then
            fE:Write(sIn:rep(1)); fE:Write(fmSQL:format("Commit")) end
          return true
        end)) then fS:Deny()
          LogInstance("Component routine error", defP.Nick); end
      end
      fE:Write("end\n");
    elseif(tPat.Tar and sRow:find(tPat.Tar)) then bSkip = true
      local sMak = sRow:gsub("local%s+my", ""):gsub("%s*=%s*.*$", "")
      fE:Write("local "); fE:Write("my"..sMak); fE:Write(" = {")
      local bF = true; sMak = sMak:upper()
      if(sMak == "PIECES") then
        local cTy = makP:GetColumnID("TYPE")
        local cMo = makP:GetColumnID("MODEL")
        local cLn = makP:GetColumnID("LINEID")
        if(not RunComponentType(sType, function(iTy, sTy)
          for iR = 1, #qPieces do
            local aRow = makP:GetRowToArray(qPieces[iR])
            if(aRow[cTy] == sTy) then
              local sMo = aRow[cMo]
              if(not makP:ArrayMatch(aRow, true, "\"", true)) then
                fS:Deny(); return false end
              if(aRow[cLn] == 1) then
                if(bF) then bF = false else
                  fE:Seek(fE:Tell() - 2); fE:Write("\n")
                  fE:Write(sIn:rep(1)); fE:Write("},")
                end
                fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write("[")
                fE:Write(aRow[cMo]); fE:Write("] = {\n")
                if(not SetAdditionsRUN(sMo, qAdditions)) then
                  LogInstance("Addition error "..GetReport(iR,sMo)); return false end
              end
              if(not makP:Trigger(sFunc, aRow, bSet)) then
                fS:Deny(); return false end
              table.remove(aRow, cMo); fE:Write(sIn:rep(2))
              fE:Write("{"); fE:Write(table.concat(aRow, ", ")); fE:Write("},\n")
            end
          end; return true
        end)) then fS:Deny()
          LogInstance("Component routine error", defP.Nick); end
        if(not bF) then
          fE:Seek(fE:Tell() - 2); fE:Write("\n")
          fE:Write(sIn:rep(1)); fE:Write("}\n")
        end
      elseif(sMak == "ADDITIONS") then
        local cLn = makA:GetColumnID("LINEID")
        local cMo = makA:GetColumnID("MODELBASE")
        for iR = 1, #qAdditions do
          local aRow = makA:GetRowToArray(qAdditions[iR])
          local sMo = aRow[cMo]
          if(not makA:ArrayMatch(aRow, true, "\"", true)) then
            fS:Deny(); break end
          if(aRow[cLn] == 1) then
            if(bF) then bF = false else
              fE:Seek(fE:Tell() - 2); fE:Write("\n")
              fE:Write(sIn:rep(1)); fE:Write("},")
            end
            fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write("[")
            fE:Write(aRow[cMo]); fE:Write("] = {\n")
          end
          if(not makA:Trigger("ExportDSV", aRow, bSet)) then
            fS:Deny(); break end
          if(not makA:Trigger(sFunc, aRow, bSet)) then
            fS:Deny(); break end
          table.remove(aRow, cMo); fE:Write(sIn:rep(2))
          fE:Write("{"); fE:Write(table.concat(aRow, ", ")); fE:Write("},\n")
        end
        if(not bF) then
          fE:Seek(fE:Tell() - 2); fE:Write("\n")
          fE:Write(sIn:rep(1)); fE:Write("}\n")
        end
      elseif(sMak == "PHYSPROPERTIES") then
        local cTy = makR:GetColumnID("TYPE")
        local cLn = makR:GetColumnID("LINEID")
        local cPr = makR:GetColumnID("NAME")
        if(not RunComponentType(sType, function(iTy, sTy)
          for iR = 1, #qPhysprops do
            local aRow = makR:GetRowToArray(qPhysprops[iR])
            if(aRow[cTy] == sTy) then local rTy = aRow[cTy]
              if(not makR:ArrayMatch(aRow, true, "\"", true)) then
                fS:Deny(); return false end
              if(aRow[cLn] == 1) then
                if(bF) then bF = false else
                  fE:Seek(fE:Tell() - 2); fE:Write("\n")
                  fE:Write(sIn:rep(1)); fE:Write("},")
                end
                if(not makR:Trigger(sFunc, aRow, bSet)) then
                  fS:Deny(); return false end
                fE:Write("\n"); fE:Write(sIn:rep(1)); fE:Write("[")
                fE:Write(aRow[cTy]); fE:Write("] = {\n")
              else
                if(not makR:Trigger(sFunc, aRow, bSet)) then
                  fS:Deny(); return false end
              end
              table.remove(aRow, cTy); fE:Write(sIn:rep(2))
              fE:Write("{"); fE:Write(table.concat(aRow, ", ")); fE:Write("},\n")
            end
          end; return true
        end)) then fS:Deny()
          LogInstance("Component routine error", defP.Nick); end
        if(not bF) then
          fE:Seek(fE:Tell() - 2); fE:Write("\n")
          fE:Write(sIn:rep(1)); fE:Write("}\n")
        end
      end; fE:Write("}\n")
    else
      if(bSkip and IsBlank(sRow:Trim())) then bSkip = false end
    end
    if(not bSkip) then fE:Write(sRow); fE:Write("\n") end
    sRow = fS:GetLine()
  end; fE:Write("\n"); fE:Flush(); fE:Close()
  if(fS:Finish():IsDeny()) then return end
end

--[[
 * This function extracts some track type from the database and creates
 * dedicated DSV files adding the given type argument
 * to the database by using external plugable DSV prefix list
 * sType > Track type or prefix the DSV files are created for
]]
function ExportTypeDSV(sType, sDelim)
  if(SERVER) then LogInstance("Working on server"); return end
  if(not isstring(sType)) then -- Type is not a string
    LogInstance("Type mismatch "..GetReport(sType)); return end
  local sType, sPref = GetTypeConfig(sType); if(IsBlank(sType)) then
    LogInstance("Type is empty "..GetReport(sType)); return end
  local sMoDB, sFunc = MODE_DATABASE, debug.getinfo(1).name
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode"); return end
  local tHea, tHew = FORM_HEADEREXP, PATTEM_EXDSVHED; if(not isstring(sType)) then
    LogInstance("Type mismatch "..GetReport(sType)); return end
  local makP = GetBuilderNick("PIECES"); if(not IsHere(makP)) then
    LogInstance("Missing pieces builder "..GetReport(sType, sPref)); return end
  local defP = makP:GetDefinition(); if(not IsHere(defP)) then
    LogInstance("Missing pieces definition "..GetReport(sType, sPref)); return end
  local makA = GetBuilderNick("ADDITIONS"); if(not IsHere(makA)) then
    LogInstance("Missing additions builder "..GetReport(sType, sPref)); return end
  local defA = makA:GetDefinition(); if(not IsHere(defA)) then
    LogInstance("Missing additions definition "..GetReport(sType, sPref)); return end
  local makR = GetBuilderNick("PHYSPROPERTIES"); if(not IsHere(makR)) then
    LogInstance("Missing additions builder "..GetReport(sType, sPref)); return end
  local defR = makR:GetDefinition(); if(not IsHere(defR)) then
    LogInstance("Missing additions definition "..GetReport(sType, sPref)); return end
  local fMon = GetConcat("[", sMoDB:lower(), "-dsv]")
  local sDelim = tostring(sDelim or OPSYM_DELIMIT):sub(1,1)
  local pNam = GetLibraryPath(DIRPATH_EXP, fMon..sPref, defP.Name)
  local aNam = GetLibraryPath(DIRPATH_EXP, fMon..sPref, defA.Name)
  local rNam = GetLibraryPath(DIRPATH_EXP, fMon..sPref, defR.Name)
  local P = file.Open(pNam, "wb", "DATA"); if(not P) then
    LogInstance("Open fail "..GetReport(sType, sPref, pNam, defP.Nick)); return end
  local A = file.Open(aNam, "wb", "DATA"); if(not A) then P:Flush(); P:Close()
    LogInstance("Open fail "..GetReport(sType, sPref, aNam, defA.Nick)); return end
  local R = file.Open(rNam, "wb", "DATA"); if(not R) then P:Flush(); P:Close(); A:Flush(); A:Close()
    LogInstance("Open fail "..GetReport(sType, sPref, rNam, defR.Nick)); return end
  P:Write(tHea.Src:format(sFunc, tHew.Fmt:format(sPref,defP.Nick,sDelim):sub(2,-2), GetDateTime(), sMoDB))
  P:Write(tHea.Tco:format(defP.Nick, makP:GetColumnList(sDelim)))
  A:Write(tHea.Src:format(sFunc, tHew.Fmt:format(sPref,defA.Nick,sDelim):sub(2,-2), GetDateTime(), sMoDB))
  A:Write(tHea.Tco:format(defA.Nick, makA:GetColumnList(sDelim)))
  R:Write(tHea.Src:format(sFunc, tHew.Fmt:format(sPref,defR.Nick,sDelim):sub(2,-2), GetDateTime(), sMoDB))
  R:Write(tHea.Tco:format(defR.Nick, makR:GetColumnList(sDelim)))
  local qContents = {[defP.Nick] = P, [defA.Nick] = A, [defR.Nick] = R}
  if(not RunBuilderCount(function(makTab, iD)
    local defTab = makTab:GetDefinition()
    local conFsw, conCas = qContents[defTab.Nick], libCache[defTab.Name]
    qContents[defTab.Nick] = {F = conFsw, C = conCas, D = {}}; return true
  end)) then P:Close(); A:Close(); R:Close()
    LogInstance("Content setup fail "..GetReport(sType, sPref)); return end
  -- Helper file cleanup function not to leave them open
  local function swCleanUp()
    for sT, tD in pairs(qContents) do if(tD.F) then
      tD.F:Flush(); tD.F:Close(); tD.F = nil
    end end -- Close the file and remove
  end
  if(sMoDB == "SQL") then
    if(not RunBuilderCount(function(makTab, iD)
      local defTab = makTab:GetDefinition()
      if(defTab.Nick == "ADDITIONS") then return true end
      local tCo = qContents[defTab.Nick]
      local bPi = (defTab.Nick == "PIECES")
      local cLn = makTab:GetColumnID("LINEID")
      local sID = FORM_KEYSTMT:format(sFunc, defTab.Nick)
      if(not RunComponentType(sType, function(iTy, sTy)
        local qTy = makTab:Match(sTy, makTab:GetColumnID("TYPE"), true)
        local Q = makTab:Get(sID, qTy); if(not IsHere(Q)) then local tQ = makTab:GetQuery(sFunc)
          Q =  makTab:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(sID):Get(sID, qTy) end
        if(not IsHere(Q)) then
          LogInstance("Build statement failed "..GetReport(iTy,sTy),defTab.Nick); return false end
        local qTo = sql.Query(Q); if(not qTo and isbool(qTo)) then
          LogInstance("SQL exec error "..GetReport(iTy,sTy,sql.LastError(),Q), defTab.Nick); return false end
        if(not IsHere(qTo) or IsEmpty(qTo)) then
          LogInstance("No data found "..GetReport(Q)); return true end
        local nR = #qTo; tCo.F:Write(tHea.Qry:format(nR, Q))
        for iR = 1, nR do
          local aR = makTab:GetRowToArray(qTo[iR])
          if(not makTab:ArrayMatch(aR,true,"\"",true)) then swCleanUp(); return false end
          if(not makTab:Trigger("ExportDSV", aR)) then swCleanUp(); return false end
          table.insert(tCo.D, aR)
          if(bPi and aR[cLn] == 1) then
            local tCo = qContents[defA.Nick] -- Data place holder
            local qMo = makA:Match(GetStrip(aR[1]), 1, true)
            local sID = FORM_KEYSTMT:format(sFunc, defA.Nick)
            local Q = makA:Get(sID, qMo); if(not IsHere(Q)) then local tQ = makA:GetQuery(sFunc)
              Q = makA:Select():Where(unpack(tQ.W)):Order(unpack(tQ.O)):Store(sID):Get(sID, qMo) end
            if(not IsHere(Q)) then swCleanUp()
              LogInstance("Build statement failed "..GetReport(iTy,sTy),defA.Nick); return false end
            local qA = sql.Query(Q); if(not qA and isbool(qA)) then swCleanUp()
              LogInstance("SQL exec error "..GetReport(iTy,sTy, sql.LastError(), Q), defA.Nick); return false end
            if(IsHere(qA) and not IsEmpty(qA)) then -- Not every piece has additions
              local nA = #qA; tCo.F:Write(tHea.Qry:format(nA, Q))
              for iA = 1, nA do
                local aA = makA:GetRowToArray(qA[iA])
                if(not makA:ArrayMatch(aA,true,"\"",true)) then swCleanUp(); return false end
                if(not makA:Trigger("ExportDSV", aA)) then swCleanUp(); return false end
                table.insert(tCo.D, aA)
              end
            end
          end
        end; return true
      end)) then
        LogInstance("Component routine error", defTab.Nick)
        swCleanUp(); return false
      end; return true
    end)) then swCleanUp()
      LogInstance("Export SQL fail "..GetReport(sType, sPref)); return end
  elseif(sMoDB == "LUA") then
    if(not RunBuilderCount(function(makTab, iD)
      local defTab = makTab:GetDefinition()
      if(defTab.Nick == "ADDITIONS") then return true end
      if(not makTab:Operator("ExportTypeDSV", makTab, qContents, sType)) then
        LogInstance("Cache manager error "..GetReport(sType, sPref), defTab.Nick)
        swCleanUp(); return false
      end; return true
    end)) then swCleanUp()
      LogInstance("Export LUA fail "..GetReport(sType, sPref)); return end
  end
  if(not RunBuilderCount(function(makTab, iD)
    local defTab = makTab:GetDefinition()
    local conTab = qContents[defTab.Nick]
    local oF, tC = conTab.F, conTab.D; if(not IsHere(oF)) then
      LogInstance("File was dropped "..GetReport(iD,sFunc),defTab.Nick); return false end
    for iC = 1, #tC do
      local aRow = tC[iC]
      oF:Write(defTab.Name); oF:Write(sDelim)
      oF:Write(table.concat(aRow, sDelim))
      oF:Write("\n")
    end; return true
  end)) then swCleanUp()
    LogInstance("Export write fail "..GetReport(sType, sPref)); return end
  swCleanUp() -- Everything is written so close the files
  LogInstance("Success "..GetReport(sType, sPref))
end

--[[
 * This function translates all the DSV for a given type
 * to its Lua source OOP DB record equivalent in one pass
 * sType > Track type or prefix the DSV files are created for
 * bExp  > utilize the export folder otherwise the DSV folder
]]
function ExportTypeTRN(sType, bExp)
  if(SERVER) then -- Working on the server
    LogInstance("Working on server "..GetReport(sType, bExp)); return end
  if(not isstring(sType)) then -- Type is not a string
    LogInstance("Type mismatch "..GetReport(sType, bExp)); return end
  local sSors, sPref = GetTypeConfig(sType); if(IsBlank(sSors)) then
    LogInstance("Type is missing "..GetReport(sType, bExp)) end
  local sMoDB, sType = MODE_DATABASE, sSors -- Read database mode
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode "..GetReport(sType, bExp)); return end
  local sTrn = (bExp and DIRPATH_EXP or DIRPATH_DSV)
  local sDir, sNam = GetLibraryPath(sTrn)
  if(bExp) then -- Use the pattern for the export file format
    sNam = FORM_PREFIXDSV:format(sPref, "*"):lower()
    sNam = FORM_PREFIXFMT:format("*", "dsv", sNam):lower()
  else -- Use the pattern prefix for the DSV file format
    sNam = FORM_PREFIXDSV:format(sPref, "*"):lower()
  end -- Try to create translation files list
  local tSrc = file.Find(sDir..sNam, "DATA"); if(not (tSrc and #tSrc > 0)) then
    LogInstance("Translate skip "..GetReport(sType, bExp, sDir, sNam)); return end
  for iF = 1, #tSrc do local vF = tSrc[iF]:lower() -- Translate DSV to records
    if(not vF:find("category.txt", 1, true)) then -- Ignore categories
      TranslateDSV(sDir..vF, sPref, nil, bExp) -- Translate files of the type
    end -- All files related to that type are translated
  end; LogInstance("Translate "..GetReport(sType, bExp, sDir, sNam))
end

--[[
 * This function translates all the DSV for a given type
 * to its Lua source OOP DB record equivalent in one pass
 * sType > Track type or prefix the DSV files are created for
 * bExp  > utilize the export folder otherwise the DSV folder
]]
function ExportTypeCAT(sType)
  if(SERVER) then -- Working on the server
    LogInstance("Working on server"); return end
  if(not isstring(sType)) then -- Type is not a string
    LogInstance("Type mismatch "..GetReport(sType)); return end
  local sType, sPref = GetTypeConfig(sType); if(IsBlank(sType)) then
    LogInstance("Type is empty "..GetReport(sType)); return end
  local sMoDB = MODE_DATABASE -- Read database mode
  local tDBmo = ARRAY_MODEDB; if(not tDBmo[sMoDB]) then
    LogInstance("Unsupported mode "..GetReport(sType)); return end
  local tCat, tCax = TABLE_CATEGORIES, {} -- Categories table
  local sName = GetConcat("[", sMoDB, "-cat]", sPref):lower()
  if(not RunComponentType(sType, function(iTy, sTy)
    tCax[sTy] = tCat[sTy]; return true
  end)) then LogInstance("Component routine error"); return end
  ExportCategory(3, tCax, sName, true)
  LogInstance("Success "..GetReport(sType))
end

----------------------------- SNAPPING ------------------------------

function GetSurfaceAngle(oPly, vNorm)
  local vF = oPly:GetAimVector()
  local vR = vF:Cross(vNorm); vF:Set(vNorm:Cross(vR))
  return vF:AngleEx(vNorm)
end

--[[
 * This function calculates the cross product normal angle of
 * a player by a given trace. If the trace is missing it takes player trace
 * It has options for snap to surface and yaw snap
 * oPly > The player we need the normal angle from
 * soTr > A trace structure if nil, it takes oPly's
 * bSnp > Snap to the trace surface flag
 * nSnp > Yaw snap amount
]]
function GetNormalAngle(oPly, soTr, bSnp, nSnp)
  local aAng, nAsn = Angle(), (tonumber(nSnp) or 0); if(not IsPlayer(oPly)) then
    LogInstance("Invalid "..GetReport(oPly)); return aAng end
  if(bSnp) then local stTr = soTr -- Snap to the trace surface
    if(not (stTr and stTr.Hit)) then stTr = GetCacheTrace(oPly)
      if(not (stTr and stTr.Hit)) then return aAng end
    end; aAng:Set(GetSurfaceAngle(oPly, stTr.HitNormal))
  else -- Modify only the roll of the base angle
    local aP, aY, aR = aAng:Unpack() -- Base angle
    local pP, pY, pR = oPly:GetAimVector():Angle():Unpack()
    aAng:SetUnpacked(aP, pY, aR) -- Apply the player yaw
  end
  SnapAngle(aAng, nAsn); GridAngle(aAng, nAsn); return aAng
end

--[[
 * Selects a point ID on the entity based on the hit vector provided
 * oEnt > Entity to search the point on
 * vHit > World space hit vector to find the closest point to
 * bPnt > Use the point local offset ( true ) else origin offset
]]
function GetEntityHitID(oEnt, vHit, bPnt)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Entity invalid "..GetReport(oEnt)); return nil end
  if(not isvector(vHit)) then
    LogInstance("Origin missing "..GetReport(vHit)); return nil end
  local oRec = CacheQueryPiece(oEnt:GetModel()); if(not oRec) then
    LogInstance("Trace skip "..GetReport(oEnt:GetModel())); return nil end
  local ePos, eAng = oEnt:GetPos(), oEnt:GetAngles()
  local oAnc, oID, oMin, oPOA = Vector(), nil, nil, nil
  for ID = 1, oRec.Size do -- Ignore the point disabled flag
    local tPOA, tID = LocatePOA(oRec, ID); if(not IsHere(tPOA)) then
      LogInstance("Point missing "..GetReport(ID)); return nil end
    if(bPnt) then oAnc:SetUnpacked(tPOA.P:Get())
    else oAnc:SetUnpacked(tPOA.O:Get()) end
    oAnc:Rotate(eAng); oAnc:Add(ePos) -- Convert local to world space
    local tMin = oAnc:DistToSqr(vHit) -- Calculate vector absolute ( distance )
    if(oID and oMin and oPOA) then -- Check if current distance is minimum
      if(oMin >= tMin) then oID, oMin, oPOA = tID, tMin, tPOA end
    else -- The shortest distance if the first one checked until others are looped
      oID, oMin, oPOA = tID, tMin, tPOA end
  end; return oID, math.sqrt(oMin), oPOA, oRec
end

function GetNearest(vHit, tVec)
  if(not isvector(vHit)) then
    LogInstance("Origin missing "..GetReport(vHit)); return nil end
  if(not istable(tVec)) then
    LogInstance("Vertices mismatch "..GetReport(tVec)); return nil end
  local vT, iD, mD, mL = Vector(), 1, nil, nil
  while(tVec[iD]) do -- Get current length
    local nT = vHit:DistToSqr(tVec[iD])
    if(mL and mD) then -- Length is allocated
      if(nT <= mL) then mD, mL = iD, nT end
    else mD, mL = iD, nT end; iD = (iD + 1)
  end; return mD, mL
end

--[[
 * This function is the backbone of the tool snapping and spawning.
 * Anything related to dealing with the track assembly database
 * Calculates SPos, SAng based on the DB inserts and input parameters
 * ucsPos        > Forced base UCS position when available
 * ucsAng        > Forced base UCS angle when available
 * shdModel      > Tool holder active model as string
 * ivhdPoID      > Requested point ID received from client
 * ucsPos(X,Y,Z) > Offset position additional translation from user
 * ucsAng(P,Y,R) > Offset angle additional rotation from user
 * stData        > When provided defines where to put the spawn data
]]
function GetNormalSpawn(oPly,ucsPos,ucsAng,shdModel,ivhdPoID,
                        ucsPosX,ucsPosY,ucsPosZ,ucsAngP,ucsAngY,ucsAngR,stData)
  local hdRec = CacheQueryPiece(shdModel); if(not IsHere(hdRec)) then
    LogInstance("No record located "..GetReport(shdModel)); return nil end
  local hdPOA, ihdPoID = LocatePOA(hdRec,ivhdPoID); if(not IsHere(hdPOA)) then
    LogInstance("Holder ID missing "..GetReport(ivhdPoID)); return nil end
  local stSpawn = GetCacheSpawn(oPly, stData)
        stSpawn.HID  = ihdPoID
        stSpawn.HRec = hdRec
  if(ucsPos) then stSpawn.BPos:Set(ucsPos) end
  if(ucsAng) then stSpawn.BAng:Set(ucsAng) end
  stSpawn.OPos:Set(stSpawn.BPos); stSpawn.OAng:Set(stSpawn.BAng)
  -- Initialize F, R, U Copy the UCS like that to support database POA
  local pX, pY, pZ = (tonumber(ucsPosX) or 0), (tonumber(ucsPosY) or 0), (tonumber(ucsPosZ) or 0)
  local aP, aY, aR = (tonumber(ucsAngP) or 0), (tonumber(ucsAngY) or 0), (tonumber(ucsAngR) or 0)
  stSpawn.ANxt:SetUnpacked(-aP, -aY,  aR)
  stSpawn.PNxt:SetUnpacked( pX, -pY,  pZ)
  -- Integrate additional position offset into the origin position
  if(not (stSpawn.ANxt:IsZero() and stSpawn.PNxt:IsZero())) then
    local vW, aW = LocalToWorld(stSpawn.PNxt, stSpawn.ANxt, stSpawn.BPos, stSpawn.BAng)
    stSpawn.OPos:Set(vW); stSpawn.OAng:Set(aW)
  end
  -- Read holder record
  stSpawn.HPnt:SetUnpacked(hdPOA.P:Get())
  stSpawn.HOrg:SetUnpacked(hdPOA.O:Get())
  stSpawn.HAng:SetUnpacked(hdPOA.A:Get())
  -- Apply origin basis to the trace matrix
  stSpawn.TMtx:Identity()
  stSpawn.TMtx:Translate(stSpawn.OPos)
  stSpawn.TMtx:Rotate(stSpawn.OAng)
  -- Apply origin basis to the holder matrix
  stSpawn.HMtx:Identity()
  stSpawn.HMtx:Translate(stSpawn.HOrg)
  stSpawn.HMtx:Rotate(stSpawn.HAng)
  stSpawn.HMtx:Rotate(ANG_REV)
  stSpawn.HMtx:Invert()
  -- Calculate the spawn matrix
  stSpawn.SMtx:Set(stSpawn.TMtx)
  stSpawn.SMtx:Mul(stSpawn.HMtx)
  -- Read the spawn origin position and angle
  stSpawn.SPos:Set(stSpawn.SMtx:GetTranslation())
  stSpawn.SAng:Set(stSpawn.SMtx:GetAngles())
  -- Store the active point position of holder
  stSpawn.HPnt:Rotate(stSpawn.SAng)
  stSpawn.HPnt:Add(stSpawn.SPos)
  return stSpawn
end

--[[
 * This function is the backbone of the tool on entity snapping
 * Calculates SPos, SAng based on the DB inserts and input parameters
 * trEnt         > Trace.Entity
 * trHitPos      > Trace.HitPos
 * shdModel      > Spawn data will be obtained for this model
 * ivhdPoID      > Active point ID selected via Right click ...
 * nvActRadius   > Minimal radius to get an active point from the client
 * ucsPos(X,Y,Z) > Offset position additional translation from user
 * ucsAng(P,Y,R) > Offset angle additional rotation from user
 * stData        > When provided defines where to put the spawn data
]]
function GetEntitySpawn(oPly,trEnt,trHitPos,shdModel,ivhdPoID,
                        nvActRadius,enFlatten,enIgnTyp,ucsPosX,
                        ucsPosY,ucsPosZ,ucsAngP,ucsAngY,ucsAngR,stData)
  if(not (trEnt and trHitPos and shdModel and ivhdPoID and nvActRadius)) then
    LogInstance("Parameters mismatch"); return nil end
  if(not trEnt:IsValid()) then
    LogInstance("Trace entity not valid"); return nil end
  if(IsOther(trEnt)) then
    LogInstance("Trace other type"); return nil end
  local nActRadius = tonumber(nvActRadius); if(not IsHere(nActRadius)) then
    LogInstance("Radius mismatch "..GetReport(nvActRadius)); return nil end
  local trID, trRad, trPOA, trRec = GetEntityHitID(trEnt, trHitPos, true)
  if(not (IsHere(trID) and IsHere(trRad) and IsHere(trPOA) and IsHere(trRec))) then
    LogInstance("Active point missed "..GetReport(trEnt:GetModel())); return nil end
  if(trRad > nActRadius) then return nil end
  if(not IsHere(LocatePOA(trRec, 1))) then
    LogInstance("Trace has no points"); return nil end
  local hdRec = CacheQueryPiece(shdModel); if(not IsHere(hdRec)) then
    LogInstance("Holder model missing "..GetReport(shdModel)); return nil end
  local hdOffs, ihdPoID = LocatePOA(hdRec,ivhdPoID); if(not IsHere(hdOffs)) then
    LogInstance("Holder point missing "..GetReport(ivhdPoID)); return nil end
  -- If there is no Type exit immediately
  if(not (IsHere(trRec.Type) and isstring(trRec.Type))) then
    LogInstance("Trace type invalid "..GetReport(trRec.Type)); return nil end
  if(not (IsHere(hdRec.Type) and isstring(hdRec.Type))) then
    LogInstance("Holder type invalid "..GetReport(hdRec.Type)); return nil end
  -- If the types are different and disabled
  if((not enIgnTyp) and (trRec.Type ~= hdRec.Type)) then
    LogInstance("Types different "..GetReport(trRec.Type, hdRec.Type)); return nil end
  local stSpawn = GetCacheSpawn(oPly, stData) -- We have the next Piece Offset
        stSpawn.TRec, stSpawn.RLen = trRec, trRad
        stSpawn.HID , stSpawn.TID  = ihdPoID, trID
        stSpawn.TOrg:Set(trEnt:GetPos())
        stSpawn.TAng:Set(trEnt:GetAngles())
        stSpawn.TPnt:SetUnpacked(trPOA.P:Get())
        stSpawn.TPnt:Rotate(stSpawn.TAng)
        stSpawn.TPnt:Add(stSpawn.TOrg)
  -- Found the active point ID on trEnt. Initialize origins
  stSpawn.BPos:SetUnpacked(trPOA.O:Get()) -- Read origin
  stSpawn.BAng:SetUnpacked(trPOA.A:Get()) -- Read angle
  stSpawn.BPos:Rotate(stSpawn.TAng); stSpawn.BPos:Add(stSpawn.TOrg)
  stSpawn.BAng:Set(trEnt:LocalToWorldAngles(stSpawn.BAng))
  -- Do the flatten flag right now Its important !
  if(enFlatten) then -- Take care of the track flat placing
    local nP, nY, nR = stSpawn.BAng:Unpack()
    nP, nR = 0, 0; stSpawn.BAng:SetUnpacked(nP, nY, nR)
  end -- Base position and angle are ready and calculated
  return GetNormalSpawn(oPly,nil,nil,shdModel,ihdPoID,ucsPosX,ucsPosY,ucsPosZ,ucsAngP,ucsAngY,ucsAngR,stData)
end

--[[
 * This function performs a trace relative to the entity point chosen
 * trEnt  > Entity chosen for the trace
 * ivPoID > Point ID selected for its model
 * nLen   > Length of the trace ( used to find entities near by )
 * vDir   > The direction of the trace (default to point world)
]]
function GetTraceEntityPoint(trEnt, ivPoID, nLen, vDir)
  if(not (trEnt and trEnt:IsValid())) then
    LogInstance("Trace entity invalid"); return nil end
  local nLen = (tonumber(nLen) or 0); if(nLen <= 0) then
    LogInstance("Distance skipped"); return nil end
  local trRec = CacheQueryPiece(trEnt:GetModel())
  if(not trRec) then LogInstance("Trace not piece"); return nil end
  local trPOA = LocatePOA(trRec, ivPoID); if(not IsHere(trPOA)) then
    LogInstance("Point missing "..GetReport(ivPoID)); return nil end
  local trDt, trAng = TRACE_DATA, Angle()
  trDt.length = nLen
  trDt.start:SetUnpacked(trPOA.O:Get())
  trDt.start:Rotate(trEnt:GetAngles())
  trDt.start:Add(trEnt:GetPos())
  trAng:SetUnpacked(trPOA.A:Get())
  trAng:Set(trEnt:LocalToWorldAngles(trAng))
  trDt.endpos:Set(vDir or trAng:Forward())
  trDt.endpos:Mul(trDt.length)
  trDt.endpos:Add(trDt.start)
  TRACE_FILTER = trEnt
  return util.TraceLine(trDt), trDt
end

--[[
 * Projects a point over a defined ray
 * vO > Ray origin location
 * vD > Ray direction vector
 * vP > Position vector to be projected
]]
function ProjectRay(vO, vD, vP)
  local vN = vD:GetNormalized()
  local vX = Vector(vP); vX:Sub(vO)
  local nD = vX:Dot(vN); vX:Set(vN)
  vX:Mul(nD); vX:Add(vO)
  return nD, vN, vX
end

--[[
 * This function calculates 3x3 determinant of the arguments below
 * Takes three row vectors as arguments:
 *   vR1 = {a b c}
 *   vR2 = {d e f}
 *   vR3 = {g h i}
 * Returns a number: The 3x3 determinant value
]]
function DeterminantVector(vR1, vR2, vR3)
  local a, b, c = vR1:Unpack()
  local d, e, f = vR2:Unpack()
  local g, h, i = vR3:Unpack()
  local r = ((a*e*i) + (b*f*g) + (d*h*c))
  local s = ((g*e*c) + (h*f*a) + (d*b*i))
  return (r - s) -- Return 3x3 determinant
end

--[[
 * This function traces both lines and if they are not parallel
 * calculates their point of intersection. Every ray is
 * determined by an origin /vO/ and direction /vD/
 * On success returns the length and point of the closest
 * intersect distance to the orthogonal connecting line.
 * The true center is calculated by using the last two return values
 * Takes:
 *   vO1 > Position origin of the first ray
 *   vD1 > Direction of the first ray
 *   vO2 > Position origin of the second ray
 *   vD2 > Direction of the second ray
 * Returns:
 *   f1  > Intersection fraction of the first ray
 *   f2  > Intersection fraction of the second ray
 *   x1  > Pillar intersection projection for first ray
 *   x2  > Pillar intersection projection for second ray
 *   xx  > Actual calculated pillar intersection point
]]
function IntersectRay(vO1, vD1, vO2, vD2)
  if(vD1:LengthSqr() == 0) then
    LogInstance("First ray undefined"); return nil end
  if(vD2:LengthSqr() == 0) then
    LogInstance("Second ray undefined"); return nil end
  local d1, d2 = vD1:GetNormalized(), vD2:GetNormalized()
  local dx, oo = d1:Cross(d2), (vO2 - vO1)
  local dn = dx:LengthSqr(); if(dn < EPSILON_ZERO) then
    LogInstance("Rays parallel"); return nil end
  local f1 = DeterminantVector(oo, d2, dx) / dn
  local f2 = DeterminantVector(oo, d1, dx) / dn
  local x1 = Vector(d1); x1:Mul(f1); x1:Add(vO1)
  local x2 = Vector(d2); x2:Mul(f2); x2:Add(vO2)
  local xx = (x2 - x1); xx:Mul(0.5); xx:Add(x1)
  return f1, f2, x1, x2, xx
end

function IntersectRayParallel(vO1, vD1, vO2, vD2)
  if(vD1:LengthSqr() == 0) then
    LogInstance("First ray undefined"); return nil end
  if(vD2:LengthSqr() == 0) then
    LogInstance("Second ray undefined"); return nil end
  local dn = vO2:Distance(vO1)
  local d1 = vD1:GetNormalized()
  local d2 = vD2:GetNormalized()
  local f1, f2 = (dn / 2), (dn / 2)
  local x1 = Vector(d1); x1:Mul(f1); x1:Add(vO1)
  local x2 = Vector(d2); x2:Mul(f2); x2:Add(vO2)
  local xx = (x2 - x1); xx:Mul(0.5); xx:Add(x1)
  return f1, f2, x1, x2, xx
end

-- Attempts taking the mean vector for intersecting straight tracks
function IntersectRayPair(vO1, vD1, vO2, vD2)
  local f1, f2, x1, x2, xx = IntersectRay(vO1, vD1, vO2, vD2)
  if(not xx) then LogInstance("Try intersect parallel")
    f1, f2, x1, x2, xx = IntersectRayParallel(vO1, vD1, vO2, vD2)
  end; return f1, f2, x1, x2, xx
end

function IntersectRayUpdate(stRay)
  if(not IsHere(stRay)) then
    LogInstance("Ray invalid"); return nil end
  local ryEnt = stRay.Ent
  if(ryEnt and ryEnt:IsValid()) then
    local ePos, eAng = ryEnt:GetPos(), ryEnt:GetAngles()
    stRay.Orw:Set(stRay.Org); stRay.Orw:Rotate(eAng); stRay.Orw:Add(ePos)
    stRay.Diw:Set(ryEnt:LocalToWorldAngles(stRay.Dir))
  end; return stRay
end

--[[
 * This function creates/updates an active ray for a player.
 * Every player has own place in the cache.
 * The dedicated table can contain rays with different purpose
 * oPly  > Player who wants to register a ray
 * oEnt  > The trace entity to register the raw with
 * trHit > The world position to search for point ID
 * sKey  > String identifier. Used to distinguish rays form one another
]]
function IntersectRayCreate(oPly, oEnt, vHit, sKey)
  if(not IsPlayer(oPly)) then
    LogInstance("Player invalid "..GetReport(oPly, sKey)); return nil end
  if(not isvector(vHit)) then
    LogInstance("Origin mismatch "..GetReport(oPly, sKey)); return nil end
  if(not isstring(sKey)) then
    LogInstance("Key mismatch "..GetReport(oPly, sKey)); return nil end
  local trID, trMin, trPOA, trRec = GetEntityHitID(oEnt, vHit); if(not trID) then
    LogInstance("Target missing "..GetReport(oEnt, vHit)); return nil end
  local stData = GetPlayerSpot(oPly, "INTERSECT"); if(not IsHere(stData)) then
    LogInstance("Spot missing "..GetReport(oPly, sKey)); return nil end
  local stRay = stData[sKey] -- Index the ray type. Relate or origin
  if(not stRay) then -- Define a ray via origin and direction
    stData[sKey] = {Org = Vector(), Dir = Angle(), -- Local direction and origin
                  Orw = Vector(), Diw = Angle(), -- World direction and origin
                   ID = trID    , Ent = oEnt   , -- Point ID and entity relation
                  Key = sKey    , Ply = oPly   , -- Key and player to be stored
                  POA = trPOA   , Rec = trRec  , Min = trMin}; stRay = stData[sKey]
  else -- Update internal settings
    stRay.Key = sKey
    stRay.Ply, stRay.Ent, stRay.ID  = oPly , oEnt , trID
    stRay.POA, stRay.Rec, stRay.Min = trPOA, trRec, trMin
  end
  stRay.Dir:SetUnpacked(trPOA.A:Get())
  stRay.Org:SetUnpacked(trPOA.O:Get())
  return IntersectRayUpdate(stRay)
end

function IntersectRayRead(oPly, sKey)
  if(not IsPlayer(oPly)) then
    LogInstance("Player mismatch "..GetReport(oPly, sKey)); return nil end
  if(not isstring(sKey)) then
    LogInstance("Key mismatch "..GetReport(oPly, sKey)); return nil end
  local stData = GetPlayerSpot(oPly, "INTERSECT"); if(not IsHere(stData)) then
    LogInstance("Spot missing "..GetReport(oPly, sKey)); return nil end
  if(IsEmpty(stData)) then -- Retrieve general player spot
    LogInstance("Data missing "..GetReport(oPly, sKey)); return nil end
  local stRay = stData[sKey]; if(not stRay) then
    LogInstance("Ray missing "..GetReport(oPly, sKey)); return nil end
  return IntersectRayUpdate(stRay) -- Obtain personal ray from the cache
end

function IntersectRayClear(oPly, sKey)
  if(not IsPlayer(oPly)) then
    LogInstance("Player mismatch "..GetReport(oPly, sKey)); return false end
  local stData = GetPlayerSpot(oPly, "INTERSECT"); if(not IsHere(stData)) then
    LogInstance("Spot missing"); return nil end -- Retrieve general player spot
  if(IsEmpty(stData)) then LogInstance("Clean"); return true end
  if(IsHere(sKey)) then stData[sKey] = nil else table.Empty(stData) end
  LogInstance("Clear "..GetReport(oPly, sKey)); return true
end

--[[
 * This function intersects two already cached rays
 * Used for generating
 * sKey1 > First ray identifier
 * sKey2 > Second ray identifier
]]
function IntersectRayHash(oPly, sKey1, sKey2)
  local stRay1 = IntersectRayRead(oPly, sKey1); if(not stRay1) then
    LogInstance("Miss read "..GetReport(sKey1)); return nil end
  local stRay2 = IntersectRayRead(oPly, sKey2); if(not stRay2) then
    LogInstance("Miss read "..GetReport(sKey2)); return nil end
  local vO1, vD1 = stRay1.Orw, stRay1.Diw:Forward()
  local vO2, vD2 = stRay2.Orw, stRay2.Diw:Forward()
  -- Attempt taking the mean vector for parallel ray straight tracks
  local f1, f2, x1, x2, xx = IntersectRayPair(vO1, vD1, vO2, vD2)
  return xx, x1, x2, stRay1, stRay2
end

--[[
 * This function finds the intersection for the model itself
 * as a local vector so it can be placed precisely in the
 * intersection point when creating
 * sModel > The model to calculate intersection point for
 * nPntID > Start (chosen) point of the intersection
 * nNxtID > End (next) point of the intersection
]]
function IntersectRayModel(sModel, nPntID, nNxtID)
  local mRec = CacheQueryPiece(sModel); if(not mRec) then
    LogInstance("Not piece "..GetReport(sModel)); return nil end
  local stPOA1 = LocatePOA(mRec, nPntID); if(not stPOA1) then
    LogInstance("Start ID missing "..GetReport(nPntID)); return nil end
  local stPOA2 = LocatePOA(mRec, nNxtID); if(not stPOA2) then
    LogInstance("End ID missing "..GetReport(nNxtID)); return nil end
  local aD1, aD2 = Angle(), Angle()
  aD1:SetUnpacked(stPOA1.A:Get()); aD2:SetUnpacked(stPOA2.A:Get())
  local vO1, vD1 = Vector(), aD1:Forward()
  vO1:SetUnpacked(stPOA1.O:Get()); vD1:Mul(-1)
  local vO2, vD2 = Vector(), aD2:Forward()
  vO2:SetUnpacked(stPOA2.O:Get()); vD2:Mul(-1)
  local f1, f2, x1, x2, xx = IntersectRay(vO1,vD1,vO2,vD2)
  if(not xx) then -- Mean vector when the rays are parallel for straight tracks
    f1, f2, x1, x2, xx = IntersectRayParallel(vO1,vD1,vO2,vD2) end
  return xx, vO1, vO2, aD1, aD2
end

function AttachAdditions(ePiece)
  if(not (ePiece and ePiece:IsValid())) then
    LogInstance("Piece invalid"); return false end
  local sMoc, dCass = ePiece:GetModel(), ENTITY_DEFCLASS
  local stData = CacheQueryAdditions(sMoc); if(not IsHere(stData)) then
    LogInstance("Skip attaching "..GetReport(sMoc)); return true end
  local makTab = GetBuilderNick("ADDITIONS"); if(not IsHere(makTab)) then
    LogInstance("Missing table definition"); return nil end
  local ePos, eAng, oPOA = ePiece:GetPos(), ePiece:GetAngles(), NewPOA()
  local coMA, saFM = makTab:GetColumnName(2), FORM_METHCALLS
  local coEN, coLI = makTab:GetColumnName(3), makTab:GetColumnName(4)
  local coPO, coAN = makTab:GetColumnName(5), makTab:GetColumnName(6)
  local coMO, coPI = makTab:GetColumnName(7), makTab:GetColumnName(8)
  local coDR, coPM = makTab:GetColumnName(9), makTab:GetColumnName(10)
  local coPS, coSE = makTab:GetColumnName(11), makTab:GetColumnName(12)
  LogInstance(saFM:format("PIECE", "MODEL", sMoc)) -- Start processing for the base model
  for iA = 1, stData.Size do local arRec, bF = stData[iA]
    LogInstance(saFM:format("PIECE", "ADDITION", tostring(iA)))
    local sCass = GetEmpty(arRec[coEN], nil, dCass)
    local eBonus = ents.Create(sCass); LogInstance(saFM:format("ENT", "CREATE", sCass))
    if(not (eBonus and eBonus:IsValid())) then local mA, mC = arRec[coMA], arRec[coEN]
      LogInstance("Entity invalid "..GetReport(iA, sMoc, mA, mC)); return false end
    local sMoa = tostring(arRec[coMA]); if(not IsModel(sMoa, true)) then
      LogInstance("Invalid attachment "..GetReport(iA, sMoc, sMoa)); return false end
    eBonus:SetModel(sMoa) LogInstance(saFM:format("ENT", "SetModel", sMoa))
    local sPos = arRec[coPO]; if(not isstring(sPos)) then
      LogInstance("Position mismatch "..GetReport(iA, sMoc, sPos)); return false end
    if(not GetEmpty(sPos)) then oPOA:Decode(sPos, eBonus, "Pos")
      local vPos = oPOA:Vector(); vPos:Set(ePiece:LocalToWorld(vPos))
      eBonus:SetPos(vPos); LogInstance("ENT:SetPos(DB)")
    else eBonus:SetPos(ePos); LogInstance("ENT:SetPos(PIECE:POS)") end
    local sAng = arRec[coAN]; if(not isstring(sAng)) then
      LogInstance("Angle mismatch "..GetReport(iA, sMoc, sAng)); return false end
    if(not GetEmpty(sAng)) then oPOA:Decode(sAng, eBonus, "Ang")
      local aAng = oPOA:Angle(); aAng:Set(ePiece:LocalToWorldAngles(aAng))
      eBonus:SetAngles(aAng); LogInstance("ENT:SetAngles(DB)")
    else eBonus:SetAngles(eAng); LogInstance("ENT:SetAngles(PIECE:ANG)") end
    local nMo = (tonumber(arRec[coMO]) or -1)
    if(nMo >= 0) then eBonus:SetMoveType(nMo)
      LogInstance(saFM:format("ENT", "SetMoveType", tostring(nMo))) end
    local nPh = (tonumber(arRec[coPI]) or -1)
    if(nPh >= 0) then eBonus:PhysicsInit(nPh)
      LogInstance(saFM:format("ENT", "PhysicsInit", tostring(nPh))) end
    local nSh = (tonumber(arRec[coDR]) or 0)
    if(nSh ~= 0) then local bF = (nSh > 0); eBonus:DrawShadow(bF)
      LogInstance(saFM:format("ENT", "DrawShadow", tostring(bF))) end
    eBonus:SetParent(ePiece); LogInstance("ENT:SetParent(PIECE)")
    eBonus:Spawn(); LogInstance("ENT:Spawn()")
    pBonus = eBonus:GetPhysicsObject()
    if(pBonus and pBonus:IsValid()) then
      local nEm = (tonumber(arRec[coPM]) or 0)
      if(nEm ~= 0) then local bF = (nEm > 0); pBonus:EnableMotion(nEm > 0)
        LogInstance(saFM:format("ENT", "EnableMotion", tostring(bF))) end
      local nZe = (tonumber(arRec[coPS]) or 0)
      if(nZe ~= 0) then local bF = (nZe > 0)
        if(bF) then pBonus:Sleep(); LogInstance("ENT:Sleep()")
        else pBonus:Wake(); LogInstance("ENT:Wake()") end
      end
    end
    eBonus:Activate(); LogInstance("ENT:Activate()")
    ePiece:DeleteOnRemove(eBonus); LogInstance("PIECE:DeleteOnRemove(ENT)")
    local nSo = (tonumber(arRec[coSE]) or -1)
    if(nSo >= 0) then eBonus:SetSolid(nSo)
      LogInstance(saFM:format("ENT", "SetSolid", tostring(nSo))) end
  end; LogInstance("Success"); return true
end

function GetEntityOrTrace(oEnt)
  if(oEnt and oEnt:IsValid()) then return oEnt end
  local oPly = LocalPlayer(); if(not IsPlayer(oPly)) then
    LogInstance("Player mismatch "..GetReport(oPly)); return nil end
  local stTrace = GetCacheTrace(oPly); if(not IsHere(stTrace)) then
    LogInstance("Trace missing"); return nil end
  if(not stTrace.Hit) then -- Boolean
    LogInstance("Trace not hit"); return nil end
  if(stTrace.HitWorld) then -- Boolean
    LogInstance("Trace hit world"); return nil end
  local trEnt = stTrace.Entity; if(not (trEnt and trEnt:IsValid())) then
    LogInstance("Trace entity invalid"); return nil end
  LogInstance("Success "..tostring(trEnt)); return trEnt
end

--[[
 * Reads a skin code from a given entity
 * oEnt > The entity to read to code from
]]
function GetPropSkin(oEnt)
  local oEnt = GetEntityOrTrace(oEnt); if(not IsHere(oEnt)) then
    LogInstance("Failed to gather entity"); return "" end
  if(IsOther(oEnt)) then
    LogInstance("Entity other type"); return "" end
  local nRes = tonumber(oEnt:GetSkin()); if(not IsHere(nRes)) then
    LogInstance("Skin number mismatch"); return "" end
  LogInstance("Success "..tostring(nRes)); return tostring(math.floor(nRes))
end

--[[
 * Reads a bodygroup code from a given entity
 * oEnt > The entity to read to code from
]]
function GetPropBodyGroup(oEnt)
  local oEnt = GetEntityOrTrace(oEnt); if(not IsHere(oEnt)) then
    LogInstance("Failed to gather entity"); return "" end
  if(IsOther(oEnt)) then
    LogInstance("Entity other type"); return "" end
  local tBG = oEnt:GetBodyGroups(); if(not (tBG and tBG[1])) then
    LogInstance("Bodygroup table empty"); return "" end
  local tRes, iB, sySep = {}, 1, OPSYM_SEPARATOR
  while(tBG[iB]) do local iD = tBG[iB].id -- Read ID
    local sD = oEnt:GetBodygroup(iD) -- Read value by ID
    table.insert(tRes, sySep); table.insert(tRes, tostring(sD or 0))
    LogInstance("GetBodygroup "..GetReport(iB, iD, sD))
    iB = iB + 1 -- Prepare to take the next value
  end; local sRes = table.concat(tRes):sub(2, -1)
  LogInstance("Success "..GetReport(sRes)); return sRes
end

--[[
 * Apply bodygroup code to a given entity
 * oEnt > The entity to attach the code for
 * sBG  > Bodygroup code to attach like 1,2,3,4
]]
function ApplyBodyGroups(oEnt, sBG)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Base entity invalid"); return false end
  local sBG, tBG, iB = tostring(sBG or ""), oEnt:GetBodyGroups(), 1
  local tID = OPSYM_SEPARATOR:Explode(sBG)
  while(tBG[iB] and tID[iB]) do local vBG = tBG[iB]
    local mBG = (oEnt:GetBodygroupCount(vBG.id) - 1)
    local cBG = math.Clamp(math.floor(tonumber(tID[iB]) or 0), 0, mBG)
    LogInstance("SetBodygroup "..GetReport(iB, vBG.id, mBG, cBG))
    oEnt:SetBodygroup(vBG.id, cBG); iB = iB + 1
  end; LogInstance("Success "..GetReport(sBG)); return true
end

function SetPosBound(ePiece,vPos,oPly,sMode)
  if(not (ePiece and ePiece:IsValid())) then
    LogInstance("Entity invalid"); return false end
  if(not IsPlayer(oPly)) then
    LogInstance("Player invalid "..GetReport(oPly)); return false end
  local sMode = tostring(sMode or "LOG") -- Error mode is "LOG" by default
  local vPos  = Vector(vPos or VEC_ZERO)
  if(sMode == "OFF") then ePiece:SetPos(vPos)
    LogInstance("Skip: "..GetReport(sMode)); return true end
  if(util.IsInWorld(vPos)) then ePiece:SetPos(vPos) else ePiece:Remove()
    if(sMode == "HINT" or sMode == "GENERIC" or sMode == "ERROR") then
      Notify(oPly, sMode, "Position [%s] out of map bounds !", vPos) end
    LogInstance("Position out of map bounds "..GetReport(sMode, oPly)); return false
  end; LogInstance("Success "..GetReport(sMode, oPly)); return true
end

--[[
 * Checks whenever the spawned piece is inside the previous spawn margin
]]
function InSpawnMargin(oPly,oRec,vPos,aAng)
  if(CLIENT) then return true end
  local nMarg = SPAWN_MARGIN
  if(nMarg == 0) then return false end
  if(vPos and aAng) then
    if(oRec.Mpos and oRec.Mray) then
      local cMarg = math.abs(nMarg)
      local nBpos = oRec.Mpos:Distance(vPos) -- Distance
      if(nBpos <= cMarg) then -- Check the margin area
        if(nMarg < 0) then -- When negative check position only
          Notify(oPly, "ERROR", "Spawn distance %s less than marging %s !", nBpos, nMarg)
          LogInstance("Spawn distance: "..GetReport(nBpos, nMarg)); return true
        else -- Otherwise check the spawn direction ray for being the same
          local nBray = oRec.Mray:Dot(aAng:Forward())
          local nMray = (1 - (cMarg * EPSILON_ZERO))
          if(nBray >= nMray) then -- Positive checks position and direction
            Notify(oPly, "ERROR", "Spawn direction %s ray %s less than margin %s ray %s !", nBpos, nBray, nMarg, nMray)
            LogInstance("Spawn direction: "..GetReport(nBpos, nMarg, nBray, nMray)); return true
          end -- Piece angles will not align when spawned
        end -- Negative checks position
      end; oRec.Mpos:Set(vPos); oRec.Mray:Set(aAng:Forward())
      return false  -- Piece will be spawned outside of spawn margin
    else -- Otherwise create memory entry and sore the piece location
      oRec.Mpos, oRec.Mray = Vector(vPos), aAng:Forward()
      return false -- Store the last location the piece was spawned
    end -- Otherwise wipe the current memory when not provided
  else oRec.Mpos, oRec.Mray = nil, nil end; return false
end

function NewPiece(oPly,sModel,vPos,aAng,nMass,sBgSkIDs,clColor,sMode)
  if(CLIENT) then LogInstance("Working on client"); return nil end
  if(not IsPlayer(oPly)) then -- If not player we cannot register limit
    LogInstance("Player missing "..GetReport(oPly)); return nil end
  local sLimit  = CVAR_LIMITNAME -- Localize limit name
  if(not oPly:CheckLimit(sLimit)) then -- Check internal limit
    LogInstance("Track limit reached"); return nil end
  if(not oPly:CheckLimit("props")) then -- Check the props limit
    LogInstance("Prop limit reached"); return nil end
  if(not IsModel(sModel, true)) then
    LogInstance("Model invalid"); return nil end
  local stData = CacheQueryPiece(sModel) if(not IsHere(stData)) then
    LogInstance("Record missing "..GetReport(sModel)); return nil end
  local aAng = Angle(aAng or ANG_ZERO)
  if(InSpawnMargin(oPly, stData, vPos, aAng)) then
    LogInstance("Spawn margin stop "..GetReport(sModel)); return nil end
  local sClass = GetEmpty(stData.Unit, nil, ENTITY_DEFCLASS)
  local ePiece = ents.Create(sClass); if(not (ePiece and ePiece:IsValid())) then
    LogInstance("Piece invalid "..GetReport(sClass, sModel)); return nil end
  ePiece:SetCollisionGroup(GENV . COLLISION_GROUP_NONE)
  ePiece:SetSolid(GENV . SOLID_VPHYSICS)
  ePiece:SetMoveType(GENV . MOVETYPE_VPHYSICS)
  ePiece:SetNotSolid(false)
  ePiece:SetModel(sModel)
  if(not SetPosBound(ePiece,vPos,oPly,sMode)) then
    LogInstance("Misplaced "..GetReport(oPly:Nick(), sModel)); return nil end
  ePiece:SetAngles(aAng)
  ePiece:SetCreator(oPly) -- Who spawned the sandbox track
  ePiece:Spawn()
  ePiece:Activate()
  ePiece:SetRenderMode(GENV . RENDERMODE_TRANSALPHA)
  ePiece:SetColor(clColor or GetColor(255,255,255,255))
  ePiece:DrawShadow(true)
  ePiece:PhysWake()
  local pPiece = ePiece:GetPhysicsObject()
  if(not (pPiece and pPiece:IsValid())) then ePiece:Remove()
    LogInstance("Entity phys object invalid"); return nil end
  ePiece.owner, ePiece.Owner = oPly, oPly -- Some PPs actually use this value
  pPiece:EnableMotion(false) -- Spawn frozen by default to reduce lag
  local nMass = math.max(0, (tonumber(nMass) or 0))
  if(nMass > 0) then pPiece:SetMass(nMass) end -- Mass equal zero use model mass
  local tBgSk = OPSYM_DIRECTORY:Explode(sBgSkIDs or "")
  ePiece:SetSkin(math.Clamp(tonumber(tBgSk[2]) or 0, 0, ePiece:SkinCount()-1))
  if(not ApplyBodyGroups(ePiece, tBgSk[1])) then ePiece:Remove()
    LogInstance("Failed attaching bodygroups"); return nil end
  if(not AttachAdditions(ePiece)) then ePiece:Remove()
    LogInstance("Failed attaching additions"); return nil end
  oPly:AddCount(sLimit , ePiece); oPly:AddCleanup(sLimit , ePiece) -- This sets the ownership
  oPly:AddCount("props", ePiece); oPly:AddCleanup("props", ePiece) -- Deleted with clearing props
  LogInstance(GetReport(ePiece, sModel)); return ePiece
end

function UnpackPhysicalSettings(ePiece)
  if(CLIENT) then LogInstance("Working on client"); return true end
  if(not (ePiece and ePiece:IsValid())) then   -- Cannot manipulate invalid entities
    LogInstance("Piece entity invalid "..GetReport(ePiece)); return false end
  local pPiece = ePiece:GetPhysicsObject()    -- Get the physics object
  if(not (pPiece and pPiece:IsValid())) then -- Cannot manipulate invalid physics
    LogInstance("Piece physical object invalid "..GetReport(ePiece)); return false end
  local bPi, bFr = ePiece.PhysgunDisabled, (not pPiece:IsMotionEnabled())
  local bGr, sPh = pPiece:IsGravityEnabled(), pPiece:GetMaterial()
  return true, bPi, bFr, bGr, sPh -- Returns status and settings
end

function ApplyPhysicalSettings(ePiece,bPi,bFr,bGr,sPh)
  if(CLIENT) then LogInstance("Working on client"); return true end
  local bPi, bFr = (tobool(bPi) or false), (tobool(bFr) or false)
  local bGr, sPh = (tobool(bGr) or false),  tostring(sPh or "")
  LogInstance(GetReport(ePiece,bPi,bFr,bGr,sPh))
  if(not (ePiece and ePiece:IsValid())) then   -- Cannot manipulate invalid entities
    LogInstance("Piece entity invalid "..GetReport(ePiece)); return false end
  local pPiece = ePiece:GetPhysicsObject()    -- Get the physics object
  if(not (pPiece and pPiece:IsValid())) then -- Cannot manipulate invalid physics
    LogInstance("Piece physical object invalid "..GetReport(ePiece)); return false end
  local sToolPrefL = TOOLNAME_PL -- Use the general tool prefix for networking
  local arSettings = {bPi,bFr,bGr,sPh}  -- Initialize dupe settings using this array
  ePiece.PhysgunDisabled = bPi          -- If enabled stop the player from grabbing the track piece
  ePiece:SetNWBool(sToolPrefL.."physgundisabled", bPi) -- Disable drawing physgun grab and move
  ePiece:SetUnFreezable(bPi)            -- If enabled stop the player from hitting reload to mess it all up
  ePiece:SetMoveType(GENV . MOVETYPE_VPHYSICS) -- Moves and behaves like a normal prop
  -- Delay the freeze by a tiny amount because on physgun snap the piece
  -- is unfrozen automatically after physgun drop hook call
  timer.Simple(DELAY_ACTION, function() -- If frozen motion is disabled
    LogInstance("Freeze "..GetReport(ePiece,bPi,bFr,bGr,sPh), "*DELAY_ACTION");  -- Make sure that the physics are valid
    if(pPiece and pPiece:IsValid()) then pPiece:EnableMotion(not bFr) end end )
  construct.SetPhysProp(nil,ePiece,0,pPiece,{GravityToggle = bGr, Material = sPh})
  duplicator.StoreEntityModifier(ePiece,sToolPrefL.."dupe_phys_set",arSettings)
  LogInstance("Success"); return true
end

--[[
 * Creates anchor constraints between the piece and the base prop
 * ePiece > The piece entity to be attached
 * eBase  > Base entity the piece is attached to
 * bWe    > Weld constraint flag ( Weld )
 * bNc    > NoCollide constraint flag ( NoCollide )
 * bNw    > NoCollideWorld constraint flag ( AdvBallsocket )
 * nFm    > Force limit of the constraint created. Defaults to never break
]]
function ApplyPhysicalAnchor(ePiece,eBase,bWe,bNc,bNw,nFm)
  if(CLIENT) then LogInstance("Working on client"); return true end
  local bWe, bNc = (tobool(bWe) or false), (tobool(bNc) or false)
  local nFm, bNw = (tonumber(nFm)  or  0), (tobool(bNw) or false)
  LogInstance(GetReport(ePiece,eBase,bWe,bNc,bNw,nFm))
  local sPr, cnW, cnN, cnG = TOOLNAME_PL -- Create local references for constraints
  if(not (ePiece and ePiece:IsValid())) then
    LogInstance("Piece invalid "..GetReport(ePiece)); return false, cnW, cnN, cnG  end
  if(constraint.CanConstrain(ePiece, 0)) then -- Check piece for constraints
    -- Weld on pieces between each other
    if(bWe) then -- Weld using force limit given here
      if(eBase and (eBase:IsValid() or eBase:IsWorld())) then
        if(constraint.CanConstrain(eBase, 0)) then
          cnW = constraint.Weld(ePiece, eBase, 0, 0, nFm, false, false)
          if(cnW and cnW:IsValid()) then
            cnW:SetNWBool(sPr.."physanchor", true)
            ePiece:DeleteOnRemove(cnW); eBase:DeleteOnRemove(cnW)
          else LogInstance("Weld ignored "..GetReport(cnW)) end
        else LogInstance("Weld base unconstrained "..GetReport(eBase)) end
      else LogInstance("Weld base invalid "..GetReport(eBase)) end
    end
    -- NoCollide on pieces between each other made separately
    if(bNc) then -- NoCollide is separate from weld constraints
      if(eBase and (eBase:IsValid() or eBase:IsWorld())) then
        if(constraint.CanConstrain(eBase, 0)) then
          cnN = constraint.NoCollide(ePiece, eBase, 0, 0)
          if(cnN and cnN:IsValid()) then
            cnN:SetNWBool(sPr.."physanchor", true)
            ePiece:DeleteOnRemove(cnN); eBase:DeleteOnRemove(cnN)
          else LogInstance("NoCollide ignored "..GetReport(cnN)) end
        else LogInstance("NoCollide base unconstrained "..GetReport(eBase)) end
      else LogInstance("NoCollide base invalid "..GetReport(eBase)) end
    end
    -- NoCollide between piece and world
    if(bNw) then local eWorld = game.GetWorld()
      if(eWorld and eWorld:IsWorld()) then
        if(constraint.CanConstrain(eWorld, 0)) then
          local nA, vO = 180, Vector(VEC_ZERO)
          cnG = constraint.AdvBallsocket(ePiece, eWorld,
            0, 0, vO, vO, nFm, 0, -nA, -nA, -nA, nA, nA, nA, 0, 0, 0, 1, 1)
          if(cnG and cnG:IsValid()) then ePiece:DeleteOnRemove(cnG)
            cnG:SetNWBool(sPr.."physanchor", true)
          else LogInstance("AdvBallsocket ignored "..GetReport(cnG)) end
        else LogInstance("AdvBallsocket base unconstrained "..GetReport(eWorld)) end
      else LogInstance("AdvBallsocket base invalid "..GetReport(eWorld)) end
    end
  else LogInstance("Unconstrained "..GetReport(ePiece:GetModel())) end
  LogInstance("Success"); return true, cnW, cnN, cnG
end

function GetConstraintInfo(tC, iD)
  local iD = math.floor(tonumber(iD) or 0)
  if(IsHere(tC) and istable(tC) and iD > 0) then
    local eO, tO, iO = tC["Ent"..iD]
    if(IsOther(eO)) then tO = tC["Entity"]
      if(istable(tO) and tO[iD]) then tO = tO[iD]
        if(istable(tO)) then -- Try ENTS info
          eO, iO = tO["Entity"], tO["Index"]
          eO = (IsOther(eO) and Entity(iO) or eO)
        else LogInstance("Missing table "..GetReport(iD, 2)) end
      else LogInstance("Missing table "..GetReport(iD, 1)) end
    end
    -- When still empty extract from constraint
    if(IsOther(eO)) then
      if(tC.Constraint:IsConstraint()) then
        local E1, E2 = tC.Constraint:GetConstrainedEntities()
        local tE = {E1, E2}; eO = tE[iD]
        LogInstance("Obtained from "..GetReport(iD, tC.Type))
         -- Extract first constrained entity
      else LogInstance("Not constraint "..GetReport(tC.Constraint)) end
    end; return eO -- Return the entity fount for the constraint
  else LogInstance("Primary data missing "..GetReport(tC.Constraint)) end
end

function GetRecordOver(oEnt, tI, vD)
  if(not (oEnt and oEnt:IsValid())) then return nil end
  local tS, iD = {}, tonumber(vD)
  tS.Ovr, tS.Ent = false, oEnt
  tS.ID  = oEnt:EntIndex()
  tS.Key = oEnt:GetModel()
  if(istable(tI)) then
    tI[(iD or tS.ID)] = tS
  end
  return tS -- Return the created item
end

function SetRecordOver(tD, tS)
  tD.Ovr, tD.ID, tD.Ent = true, tS.ID, tS.Ent
end

function GetConstraintsEnt(oEnt)
  if(not (oEnt and oEnt:IsValid())) then return nil end
  local tO = {}; tO.Link = {}
        tO.Base = GetRecordOver(oEnt)
  local tC, nC = constraint.GetTable(oEnt), 0
  for iD = 1, #tC do local vC = tC[iD]
    local eOne = GetConstraintInfo(vC, 1)
    local eTwo = GetConstraintInfo(vC, 2)
    -- Mark entity IDs for flip over constraint pairs
    if(IsOther(eOne)) then LogInstance("One invalid "..GetReport(eOne)) else
      if(IsOther(eTwo)) then LogInstance("Two invalid "..GetReport(eTwo)) else
        if(eOne ~= oEnt) then GetRecordOver(eOne, tO.Link) end
        if(eTwo ~= oEnt) then GetRecordOver(eTwo, tO.Link) end
      end
    end
  end; return tO
end

--[[
 * Creates a table list of entities constrained to every entity in the list
 * tE > The entity/ID array to build the constrained entities list for
]]
function GetConstraintOver(tE)
  local sK = KEY_FLIPOVER; if(not istable(tE)) then
    LogInstance("Missing "..GetReport(tE)); return nil end
  local tC, nC, nF = {[sK] = {}}, 0, 1
  while(tE[nF]) do local vID, eID = tE[nF]
    if(isnumber(vID)) then eID = Entity(vID) else
      if(vID and vID:IsValid()) then eID = vID
      else LogInstance("Mismatch "..GetReport(vID)) end
    end -- Pass entity list or entity index list
    if(not IsOther(eID)) then nC = (nC + 1)
      tC[nC] = GetConstraintsEnt(eID)
    else LogInstance("Other "..GetReport(eID)) end
    nF, eID = (nF + 1), nil
  end; tC.Size = nC; return tC, nC
end

--[[
 * Registers constraint information for flip over mode
 * tC   > The general constrain information table
 * vK   > Key ( entity ID ) to store the flipped entity for
 * oEnt > The entity to be stored
]]
function RegConstraintOver(tC, vK, oEnt)
  if(not (oEnt and oEnt:IsValid())) then
    LogInstance("Invalid "..GetReport(oEnt)); return tC end
  local sK = KEY_FLIPOVER; if(not istable(tC)) then
    LogInstance("Mismatch "..GetReport(tC)); return tC end
  local iK = (tonumber(vK) or 0); if(iK <= 0) then
    LogInstance("Mismatch ID "..GetReport(vK)); return tC end
  local tO = tC[sK]; if(not istable(tO)) then
    LogInstance("Missing "..GetReport(sK, tO)); return tC end
  GetRecordOver(oEnt, tO, iK); return tC, tO
end
--[[
 * Processes the table of constrained entities information
 * tC > The table containing the constraint information
 * nC > Forced size for the entities array
]]
function SetConstraintOver(tC, nE)
  local sK = KEY_FLIPOVER; if(not istable(tC)) then
    LogInstance("Missing "..GetReport(tC)); return nil end
  local nC = (tonumber(nE or tC.Size) or 0); if(nC <= 0) then
    LogInstance("Nothing "..GetReport(nE)); return nil end
  local tO = tC[sK]; if(IsEmpty(tO)) then
    LogInstance("Empty "..GetReport(tO)); return tC, nC end
  for key, val in pairs(tO) do
    local oE, iD = val.Ent, val.ID
    if(IsOther(oE)) then tO[key] = nil
      LogInstance("Wipe hash "..GetReport(key))
    end
    if(oE:EntIndex() ~= iD) then tO[key] = nil
      LogInstance("Wipe hash ID "..GetReport(key))
    end
  end -- Flip over items are now entities
  for iD = 1, nC do
    local vC = tC[iD]
    local tB, tL = vC.Base, vC.Link
    if(IsHere(tO[tB.ID])) then
      SetRecordOver(tB, tO[tB.ID])
    end -- Replace the linked entities
    if(IsOther(tB.Ent)) then tC[iD] = nil
      LogInstance("Wipe link "..GetReport(iD))
    else
      for key, val in pairs(tL) do
        local vO = tO[key]
        if(IsHere(vO)) then
          if(vO.Key == val.Key) then
            SetRecordOver(val, vO)
          else
            LogInstance("Wipe model sors: "..GetReport(vO.ID ,  vO.Key))
            LogInstance("Wipe model dest: "..GetReport(val.ID, val.Key))
            tL[key] = nil -- Wipe the link information
          end
        end
        if(IsOther(val.Ent)) then
          LogInstance("Wipe entity: "..GetReport(val.ID, val.Key))
          tL[key] = nil -- Wipe the link information
        end
      end
    end
  end; return tC, nC
end

function NewAsmConvar(sName, vVal, tBord, vFlg, vInf)
  if(not isstring(sName)) then
    LogInstance("Mismatch "..GetReport(sName)); return nil end
  local sKey, cVal = GetNameExp(sName), (tonumber(vVal) or tostring(vVal))
  local sInf, nFlg, vMin, vMax = tostring(vInf or ""), math.floor(tonumber(vFlg) or 0), 0, 0
  if(IsHere(tBord)) then -- Read the minimum and maximum from convar border provided
    vMin, vMax = tBord[1], tBord[2]; SetBorder(sKey, vMin, vMax) -- Update border
  else vMin, vMax = GetBorder(sKey) end -- Border not provided read it from borders
  LogInstance("Create "..GetReport(sKey, cVal, vMin, vMax))
  return CreateConVar(sKey, cVal, nFlg, sInf, vMin, vMax)
end

function GetAsmConvar(sName, sMode)
  if(not isstring(sName)) then
    LogInstance("Name mismatch "..GetReport(sName)); return nil end
  if(not isstring(sMode)) then
    LogInstance("Mode mismatch "..GetReport(sMode)); return nil end
  local sKey = GetNameExp(sName)
  local CVar = GetConVar(sKey); if(not IsHere(CVar)) then
    LogInstance("Missing "..GetReport(sName, sKey, sMode)); return nil end
  if    (sMode == "INT") then return (tonumber(BorderValue(CVar:GetInt()   , sKey)) or 0)
  elseif(sMode == "FLT") then return (tonumber(BorderValue(CVar:GetFloat() , sKey)) or 0)
  elseif(sMode == "STR") then return (tostring(BorderValue(CVar:GetString(), sKey)) or "")
  elseif(sMode == "OBJ") then return CVar
  elseif(sMode == "MIN") then return CVar:GetMin()
  elseif(sMode == "MAX") then return CVar:GetMax()
  elseif(sMode == "NAM") then return CVar:GetName()
  elseif(sMode == "BUL") then return CVar:GetBool()
  elseif(sMode == "DEF") then return CVar:GetDefault()
  elseif(sMode == "INF") then return CVar:GetHelpText()
  end; LogInstance("Missed mode "..GetReport(sName, sKey, sMode)); return nil
end

function SetAsmConvar(oPly, sName, snVal)
  if(not isstring(sName)) then -- Make it like so the space will not be forgotten
    LogInstance("Name mismatch "..GetReport(sName)); return nil end
  local sFmt, sPrf = FORM_CONCMD, TOOLNAME_PL
  local sKey = GetNameExp(sName); if(IsPlayer(oPly)) then -- Use the player when available
    return oPly:ConCommand(sFmt:format(sKey, tostring(snVal or "")))
  end; return RunConsoleCommand(sKey, tostring(snVal or ""))
end

--[[
 * Checks if the ghosts stack contains items
 * Ghosting is client side only
 * Could you do it for a Scooby snacks?
]]
function HasGhosts()
  if(SERVER) then return false end
  local tGho = ARRAY_GHOST
  if(not IsHere(tGho)) then return false end
  local eGho, nSiz = tGho[1], tGho.Size
  return (eGho and eGho:IsValid() and nSiz and nSiz > 0)
end

--[[
 * Fades the ghosts stack and makes the elements invisible
 * bNoD > The state of the No-Draw flag
 * nMrF > Fade margin in range [0-1]
 * Wait a minute, ghosts can't leave fingerprints!
]]
function FadeGhosts(bNoD, nMrF)
  if(SERVER) then return true end
  if(not HasGhosts()) then return true end
  local tGho = ARRAY_GHOST
  local nMrF = (tonumber(nMrF) or 0)
  local nMar = math.Clamp(nMrF, 0, 1)
  if(not IsHere(tGho)) then return true end
  local cPal = GetContainer("COLORS_LIST")
  local sMis, sMo = MISS_NOMD, tGho.Slot
  for iD = 1, tGho.Size do local eGho = tGho[iD]
    if(eGho and eGho:IsValid()) then
      if(nMrF) then eGho.marginRender = nMar end
      eGho:SetNoDraw(bNoD); eGho:DrawShadow(false)
      eGho:SetColor(cPal:Select("gh"))
      if(sMo and sMo ~= sMis and sMo ~= eGho:GetModel()) then
        eGho:SetModel(tGho.Slot) end
    end
  end; return true
end

--[[
 * Clears the ghosts stack and deletes all the items
 * vSiz > The custom stack size. Nil makes it take the `tGho.Size`
 * bCol > When enabled calls the garbage collector
 * Well gang, I guess that wraps up the mystery.
]]
function ClearGhosts(vSiz, vStr, bCol)
  if(SERVER) then return true end
  local tGho = ARRAY_GHOST
  if(not IsHere(tGho)) then return true end
  if(tGho.Size == 0) then return true end
  local iStr = math.floor(tonumber(vStr) or 1)
  local iSiz = math.ceil(tonumber(vSiz) or tGho.Size)
  local nDer = DELAY_REMOVE
  for iD = iStr, iSiz do local eGho = tGho[iD]
    SafeRemoveEntityDelayed(eGho, nDer)
  end; tGho.Size, tGho.Slot = 0, MISS_NOMD
  if(bCol) then collectgarbage() end; return true
end

--[[
 * Helper function to handle models that do not support
 * color alpha channel have draw override. This is run
 * for all the ghosted props to draw all of them correctly
 * There is a very logical explanation for all this.
]]
function BlendGhost(self)
  local mar = self.marginRender
  local cur = render.GetBlend()
  render.SetBlend(mar)
  self:DrawModel()
  render.SetBlend(cur)
end

--[[
 * Creates a single ghost entity for populating the stack
 * sModel > The model which the creation is requested for
 * vPos   > Position for the entity, otherwise zero is used
 * aAng   > Angles for the entity, otherwise zero is used
 * It must have been our imagination.
]]
function NewEntityGhost(sModel, vPos, aAng)
  if(not IsModel(sModel)) then return nil end
  local cPal = GetContainer("COLORS_LIST")
  local eGho = ents.CreateClientProp(sModel)
  if(not (eGho and eGho:IsValid())) then eGho = nil
    LogInstance("Ghost invalid "..sModel); return nil end
  local vPos = Vector(vPos or VEC_ZERO)
  local aAng =  Angle(aAng or ANG_ZERO)
  eGho.marginRender = 1
  eGho.DoNotDuplicate = true -- Disable duping
  eGho.RenderOverride = BlendGhost
  eGho:SetModel(sModel)
  eGho:SetPos(vPos)
  eGho:SetAngles(aAng)
  eGho:PhysicsDestroy()
  eGho:SetNoDraw(true)
  eGho:SetNotSolid(true)
  eGho:DrawShadow(false)
  eGho:SetSolid(GENV . SOLID_NONE)
  eGho:SetMoveType(GENV . MOVETYPE_NONE)
  eGho:SetCollisionGroup(GENV . COLLISION_GROUP_NONE)
  eGho:SetRenderMode(GENV . RENDERMODE_TRANSALPHA)
  eGho:SetColor(cPal:Select("gh"))
  eGho:Spawn()
  return eGho
end

--[[
 * Populates the ghost stack with the requested number of items
 * nCnt   > The ghost stack requested depth
 * sModel > The model which the creation is requested for
 * Not until we walk around the ghost town and see what we can find.
]]
function NewGhosts(nCnt, sModel) -- Only he's not a shadow, he's a green ghost!
  if(SERVER) then return true end -- Leave it to Daphne to pick the wrong door!
  local tGho = ARRAY_GHOST -- Let's split up and look for clues!
  if(not IsHere(tGho)) then return true end -- Not available then nothing to do
  if(nCnt == 0 and tGho.Size == 0) then return true end -- Skip processing
  if(nCnt == 0 and tGho.Size ~= 0) then return ClearGhosts() end -- Disabled
  FadeGhosts(true); ClearGhosts(nil, nCnt + 1) -- Trim the current ghost stack
  for iD = 1, nCnt do local eGho = tGho[iD] -- Let's set a trap!
    if(eGho and eGho:IsValid()) then eGho:SetNoDraw(true)
      if(eGho:GetModel() ~= sModel) then eGho:SetModel(sModel) end
    else -- Great, but next time, please don't do me any favors.
      tGho[iD] = NewEntityGhost(sModel); eGho = tGho[iD]
      if(not (eGho and eGho:IsValid())) then ClearGhosts(nCnt)
        LogInstance("Invalid "..GetReport(iD, sModel)); return false end
    end -- Fade all the ghosts and refresh these that must be drawn
  end; tGho.Size, tGho.Slot = nCnt, sModel; return true
end

--[[
 * Retrieves hook information player and swep
 * sW > Swep class when different than the current tool is needed
 * Returns player the swep object and the tool object when available
]]
function GetHookInfo(sW)
  if(SERVER) then return nil end
  local oPly = LocalPlayer()
  if(not IsPlayer(oPly)) then return nil end
  local acSw = oPly:GetActiveWeapon() -- Get player weapon
  if(not IsValid(acSw)) then return nil end -- Swep invalid
  local sTo, sDe = TOOLNAME_NL, TOOL_DEFMODE -- Related vars
  local sWe = tostring(sW or sDe) -- Swep class or default
  local uWe = acSw:GetClass(); if(uWe ~= sWe) then return nil end
  if(sWe ~= sDe) then return oPly, acSw end -- Swep different
  local uTo = acSw:GetMode() -- Get player tool mode
  if(uTo ~= sTo) then return nil end -- Mode different
  -- Here player is holding the track assembly tool
  local acTo = acSw:GetToolObject() -- Get player tool
  if(not acTo) then return nil end -- Tool is invalid
  return oPly, acSw, acTo
end

--[[
 * Creates a linear set of numbers with borders and given amount
 * nBeg > The number to start from ( BEGIN )
 * nEnd > The number to end with ( END )
 * nAmt > Amount of middle points to be generated
 * Returns table with the numbers
]]
function GetLinearSpace(nBeg, nEnd, nAmt)
  local fAmt = math.floor(tonumber(nAmt) or 0); if(fAmt < 0) then
    LogInstance("Samples count invalid "..GetReport(fAmt)); return nil end
  local iAmt, dAmt = (fAmt + 1), (nEnd - nBeg)
  local fBeg, fEnd, nAdd = 1, (fAmt+2), (dAmt / iAmt)
  local tO = {[fBeg] = nBeg, [fEnd] = nEnd}
  while(fBeg <= fEnd) do fBeg, fEnd = (fBeg + 1), (fEnd - 1)
    tO[fBeg], tO[fEnd] = (tO[fBeg-1] + nAdd), (tO[fEnd+1] - nAdd)
  end return tO
end

--[[
 * Calculates Catmull-Rom curve tangent
 * cS > The start vector ( BEGIN )
 * cE > The end vector ( END )
 * nT > Amount of points to be calculated
 * nA > Parametric constant curve factor [0 ; 1]
 * Returns the value of the tangent
]]
function GetCatmullRomCurveTangent(cS, cE, nT, nA)
  local nL, nM = cE:Distance(cS), EPSILON_ZERO
  return ((((nL == 0) and nM or nL) ^ (tonumber(nA) or 0.5)) + nT)
end

--[[
 * Calculates Catmull-Rom curve segment on four points
 * https://en.wikipedia.org/wiki/Centripetal_Catmull%E2%80%93Rom_spline
 * vPN > The given anchor point N ( KNOTS )
 * nN  > Amount of points to be calculated
 * nA  > Parametric constant curve factor [0 ; 1]
 * Returns a table containing the generated sequence
]]
function GetCatmullRomCurveSegment(vP0, vP1, vP2, vP3, nN, nA)
  if(not isvector(vP0)) then
    LogInstance("Mismatch[0] "..GetReport(vP0)); return nil end
  if(not isvector(vP1)) then
    LogInstance("Mismatch[1] "..GetReport(vP1)); return nil end
  if(not isvector(vP2)) then
    LogInstance("Mismatch[2] "..GetReport(vP2)); return nil end
  if(not isvector(vP3)) then
    LogInstance("Mismatch[3] "..GetReport(vP3)); return nil end
  local nT0, tS = 0, {} -- Start point is always zero
  local nT1 = GetCatmullRomCurveTangent(vP0, vP1, nT0, nA)
  local nT2 = GetCatmullRomCurveTangent(vP1, vP2, nT1, nA)
  local nT3 = GetCatmullRomCurveTangent(vP2, vP3, nT2, nA)
  local tTN = GetLinearSpace(nT1, nT2, nN)
  local vB1, vB2 = Vector(), Vector()
  local vA1, vA2, vA3 = Vector(), Vector(), Vector()
  for iD = 1, #tTN do tS[iD] = Vector()
    local nTn, vTn = tTN[iD], tS[iD]
    local nD1, nD2, nD3 = (nT1-nT0), (nT2-nT1), (nT3-nT2)
    local nD4, nD5, nD6 = (nT2-nT0), (nT3-nT1), (nT2-nT1)
    vA1:Set(vP0); vA1:Mul((nT1-nTn)/nD1); vA1:Add(vP1 * ((nTn-nT0)/nD1))
    vA2:Set(vP1); vA2:Mul((nT2-nTn)/nD2); vA2:Add(vP2 * ((nTn-nT1)/nD2))
    vA3:Set(vP2); vA3:Mul((nT3-nTn)/nD3); vA3:Add(vP3 * ((nTn-nT2)/nD3))
    vB1:Set(vA1); vB1:Mul((nT2-nTn)/nD4); vB1:Add(vA2 * ((nTn-nT0)/nD4))
    vB2:Set(vA2); vB2:Mul((nT3-nTn)/nD5); vB2:Add(vA3 * ((nTn-nT1)/nD5))
    vTn:Set(vB1); vTn:Mul((nT2-nTn)/nD6); vTn:Add(vB2 * ((nTn-nT1)/nD6))
  end; return tS
end

--[[
 * Calculates a full Catmull-Rom curve when there are no repeating points
 * https://en.wikipedia.org/wiki/Centripetal_Catmull%E2%80%93Rom_spline
 * tV > A table containing the curve control points ( KNOTS )
 * nT > Amount of points to be calculated between the control points
 * nA > Parametric constant curve factor [0 ; 1] default [0.5]
        [0] : More sharp corners in the nodes. Can create self-intersections and loops
        [1] : More straight lines in the nodes. Can create tight sharp bends.
 * Returns a table containing the generated curve including the control points
]]
function GetCatmullRomCurve(tV, nT, nA, tO)
  if(not istable(tV)) then LogInstance("Vertices mismatch "..GetReport(tV)); return nil end
  if(IsEmpty(tV)) then LogInstance("Vertices missing "..GetReport(tV)); return nil end
  if(not (tV[1] and tV[2])) then LogInstance("Two vertices needed"); return nil end
  local vA = tonumber(nA); if(not vA) then vA = 0.5
    LogInstance("Factor default to [0.5] "..GetReport(nA)) end
  if(vA < 0 or vA > 1) then LogInstance("Factor mismatch "..GetReport(vA)); return nil end
  local vT = tonumber(nT); if(not vT) then vT = 100
    LogInstance("Samples default to [100] "..GetReport(nT)) end
  local nV, rT = #tV, math.floor(vT); if(rT < 0) then
    LogInstance("Samples mismatch "..GetReport(vT)); return nil end
  local vM, cS, cE, tN = CURVE_MARGIN, Vector(), Vector(), (tO or {})
  cS:Set(tV[ 1]); cS:Sub(tV[2])   ; cS:Normalize(); cS:Mul(vM); cS:Add(tV[1])
  cE:Set(tV[nV]); cE:Sub(tV[nV-1]); cE:Normalize(); cE:Mul(vM); cE:Add(tV[nV])
  table.insert(tV, 1, cS); table.insert(tV, cE); nV = (nV + 2); table.Empty(tN)
  for iD = 1, (nV-3) do
    local cA, cB, cC, cD = tV[iD], tV[iD+1], tV[iD+2], tV[iD+3]
    local tS = GetCatmullRomCurveSegment(cA, cB, cC, cD, rT, vA)
    for iK = 1, (rT+1) do table.insert(tN, tS[iK]) end
  end; table.insert(tN, Vector(tV[nV-1]))
  table.remove(tV, 1); table.remove(tV); return tN
end

--[[
 * Intersects a line with a sphere
 * vS > Line start point vector
 * vE > Line end point vector
 * vC > Sphere center vector
 * nR > Sphere radius number
 * Returns the vector position of intersection
]]
function IntersectLineSphere(vS, vE, vC, nR)
  local vD, nE = Vector(vE), EPSILON_ZERO; vD:Sub(vS)
  local nA = vD:LengthSqr(); if(nA < nE) then
    LogInstance("Norm less than margin"); return nil end
  local vR = Vector(vS) vR:Sub(vC)
  local nB, nC = 2 * vD:Dot(vR), (vR:LengthSqr() - nR^2)
  local nD = (nB^2 - 4*nA*nC); if(nD < 0) then
    LogInstance("Imaginary roots"); return nil end
  local dA = (1/(2*nA)); nD, nB = dA*math.sqrt(nD), -nB*dA
  local xP = Vector(vD); xP:Mul(nB + nD); xP:Add(vS)
  local xM = Vector(vD); xM:Mul(nB - nD); xM:Add(vS)
  return xP, xM -- Return the intersected +/- root point
end

--[[
 * Checks if a point exists on a given line
 * vO > The point position vector
 * vS > Line start point vector
 * vE > Line end point vector
 * Returns boolean if the condition is present
]]
function IsAmongLine(vO, vS, vE)
  local oS = Vector(vO); oS:Sub(vS)
  local oE = Vector(vO); oE:Sub(vE)
  local oR = Vector(vE); oR:Sub(vS)
  local nL = oR:LengthSqr() -- Squared distance
  if(nL < EPSILON_ZERO) then return false end
  local nC = (oS:Cross(oR):LengthSqr() / nL)
  -- Vectors are single precision
  if(nC > 0.01) then return false end
  local dS, dE = oS:Dot(oR), oE:Dot(oR)
  if(dS * dE > 0) then return false end
  return true
end

--[[
 * Populates one track location in the snapping stack
 * and prepares the coordinate location to be moved
 * iD  > The current snap ID being populated
 * vvS > Start location vector
 * vnS > Start normal vector
 * vvE > End location vector
 * vnE > End normal vector
 * vO  > Search sphere location vector
 * nD  > Search sphere radius
]]
function UpdateCurveNormUCS(oPly, vvS, vnS, vvE, vnE, vO, nD)
  if(not isvector(vvS)) then
    LogInstance("Start mismatch "..GetReport(vvS)); return nil end
  if(not isvector(vnS)) then
    LogInstance("End mismatch "..GetReport(vnS)); return nil end
  if(not isvector(vvE)) then
    LogInstance("Start mismatch "..GetReport(vvE)); return nil end
  if(not isvector(vnE)) then
    LogInstance("End mismatch "..GetReport(vnE)); return nil end
  if(not isvector(vO)) then
    LogInstance("End mismatch "..GetReport(vO)); return nil end
  local tC = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  local nR, tU = vvE:Distance(vvS), tC.Info.UCS
  local vP, vN = tU[1], tU[2] -- Index origin UCS
  local xP, xM = IntersectLineSphere(vvS, vvE, vO, nD)
  local bOn = (IsAmongLine(xP, vvS, vvE) or not IsAmongLine(xM, vvS, vvE))
  local xXX = (bOn and xP or xM) -- The nearest point has more weight
  local nF1 = xXX:Distance(vvS) -- Start point fraction
  local nF2 = xXX:Distance(vvE) -- End point fraction
  local vF1 = Vector(vnS); vF1:Mul(1 - (nF1 / nR))
  local vF2 = Vector(vnE); vF2:Mul(1 - (nF2 / nR))
  local xNN = Vector(vF1); xNN:Add(vF2); xNN:Normalize()
  local vF, vU = (xXX - vP), (vN + xNN) -- Spawn angle as FU
  local tS, tO = tC.Snap[tC.SSize], {Vector(vP), vF:AngleEx(vU)}
  tS.Size, tC.SKept = (tS.Size + 1), (tC.SKept + 1) -- Update snap and nodes
  tS[tS.Size] = tO; vP:Set(xXX); vN:Set(xNN) -- Update the new origin point
  return tS, vvE:Distance(vP) -- Return remaining length
end

--[[
 * Populates one node stack entry with segment snaps
 * oPly > Player to do the calculation for
 * iD   > Stack entry ID ( also the node segment ID )
 * nD   > The desired track interpolation length
]]
function UpdateCurveSnap(oPly, iD, nD)
  local tC = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  local iD = (tonumber(iD) or 0); if(iD <= 0) then
    LogInstance("Index mismatch "..GetReport(iD)); return nil end
  if(math.floor(iD) ~= math.ceil(iD)) then
    LogInstance("Index fraction "..GetReport(iD)); return nil end
  local vP0, vN0 = tC.Info.UCS[1], tC.Info.UCS[2]
  local vP1, vN1 = tC.CNode[iD + 0], tC.CNorm[iD + 0]
  local vP2, vN2 = tC.CNode[iD + 1], tC.CNorm[iD + 1]
  local nS, nE = vP0:Distance(vP1), vP0:Distance(vP2)
  if(nS <= nD and nE >= nD) then
    tC.SSize = (tC.SSize + 1)  tC.Snap[tC.SSize] = {Size = 0, ID = tC.SSize}
    local tO, nL = UpdateCurveNormUCS(oPly, vP1, vN1, vP2, vN2, vP0, nD)
    while(nL > nD) do -- First segment track is snapped but end is not reached
      tO, nL = UpdateCurveNormUCS(oPly, vP0, vN0, vP2, vN2, vP0, nD) end
    return tO, nL, tC.SSize -- Return the populated segment and the rest of the length
  end; return nil
end

--[[
 * Restarts the snapping of an already calculated curve
 * oPly > Player to reset the snapping for
]]
function ResetCurveSnap(oPly)
  local tC = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  if(not (tC.CNode[1] and tC.CNorm[1])) then
    LogInstance("Curve empty"); return nil end
  table.Empty(tC.Snap); tC.SSize, tC.SKept = 0, 0
  tC.Info.UCS[1]:Set(tC.CNode[1]) -- Put the first node in the UCS
  tC.Info.UCS[2]:Set(tC.CNorm[1]) -- Put the first normal in the UCS
  return tC -- Return the updated curve information reference
end

--[[
 * Calculates the curving factor for given curve sample
 * oPly > Player to do the calculation for
 * tS   > The snap list for the current iteration
 * iD   > Snap origin information ID
 * Returns the turn and lean curving factors
 * nF   > Turn factor. The smaller the value turns more
 * nU   > Lean factor. The smaller the value leans more
]]
function GetTurningFactor(oPly, tS, iD)
  local tC = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  if(not istable(tS)) then
    LogInstance("Snap mismatch "..GetReport(tS)); return nil end
  local iD = (tonumber(iD) or 0); if(iD <= 0) then
    LogInstance("Index mismatch "..GetReport(iD)); return nil end
  if(math.floor(iD) ~= math.ceil(iD)) then
    LogInstance("Index fraction "..GetReport(iD)); return nil end
  local tV = tS[iD]; if(not istable(tV)) then
    LogInstance("Snap mismatch "..GetReport(tV)); return nil end
  local tP = tS[iD - 1]; if(not IsHere(tP)) then
    tP = tC.Snap[tS.ID - 1]; tP = (tP and tP[tP.Size] or nil)
  end -- When a previous entry is not located return nothing
  if(not IsHere(tP)) then -- Previous entry being validated
    LogInstance("Prev mismatch "..GetReport(tP)); return nil end
  local nF = tV[2]:Forward():Dot(tP[2]:Forward())
  local nU = tV[2]:Up():Dot(tP[2]:Up())
  return nF, nU
end

--[[
 * Fills up the the general curve space for the given player
 * https://en.wikipedia.org/wiki/Centripetal_Catmull%E2%80%93Rom_spline
 * oPly > Player to fill the calculation for
 * nSmp > Amount of samples between each node
 * nFac > Parametric constant curve factor [0;1]
]]
function CalculateRomCurve(oPly, nSmp, nFac)
  local tC = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  table.Empty(tC.Snap) -- The size of all snaps
  tC.SSize, tC.SKept = 0, 0 -- Amount of snapped points
  table.Empty(tC.CNode) -- Reset the curve and snapping
  table.Empty(tC.CNorm); tC.CSize = 0 -- And normals
  GetCatmullRomCurve(tC.Node, nSmp, nFac, tC.CNode)
  GetCatmullRomCurve(tC.Norm, nSmp, nFac, tC.CNorm)
  tC.Info.UCS[1]:Set(tC.CNode[1]) -- Put the first node in the UCS
  tC.Info.UCS[2]:Set(tC.CNorm[1]) -- Put the first normal in the UCS
  tC.CSize = (tC.Size - 1) * nSmp + tC.Size -- Get stack depth
  return tC -- Return the updated curve information reference
end

--[[
 * Recursive helper function for Bezier curve vertices
 * https://en.wikipedia.org/wiki/B%C3%A9zier_curve
 * cT > Current sample direction multiplier
 * tV > A table of position vector vertices
 * Returns the calculated recursive control sample
]]
function GetBezierCurveVertex(cT, tV)
  local tD, tP, nD = {}, {}, (#tV - 1)
  for iD = 1, nD do
    tD[iD] = Vector(tV[iD+1])
    tD[iD]:Sub(tV[iD])
    tD[iD]:Mul(cT)
  end
  for iD = 1, nD do
    tP[iD] = Vector(tV[iD])
    tP[iD]:Add(tD[iD])
  end
  if(nD > 1) then
    return GetBezierCurveVertex(cT, tP) end
  return tP[1]
end

--[[
 * Bezier curve calculator
 * https://en.wikipedia.org/wiki/B%C3%A9zier_curve
 * tV > Array of Bezier control nodes
 * nT > Amount of samples between both ends
 * tO > When provided it is filled with the curve
 * Returns the table array of the calculated curve
]]
function GetBezierCurve(tV, nT, tO)
  if(not istable(tV)) then LogInstance("Vertices mismatch "..GetReport(tV)); return nil end
  if(IsEmpty(tV)) then LogInstance("Vertices missing "..GetReport(tV)); return nil end
  if(not (tV[1] and tV[2])) then LogInstance("Two vertices needed"); return nil end
  local vT = tonumber(nT); if(not vT) then vT = 100
    LogInstance("Samples default to [100] "..GetReport(nT)) end
  local rT = math.floor(vT); if(rT < 0) then
    LogInstance("Samples mismatch "..GetReport(vT)); return nil end
  local nV = #tV; if(nV <= 0) then
    LogInstance("Nodes missing "..GetReport(nV)); return nil end
  local vE, tB = (1 - EPSILON_ZERO), (tO or {})
  local cT, dT, vB = 0, (1 / (rT + 1)), nil -- Della is reasonable
  table.insert(tB, Vector(tV[1])); cT = (cT + dT)
  while(cT < vE) do -- Recursively populate all the node segments
    table.insert(tB, GetBezierCurveVertex(cT, tV)) -- Recursive calculation
    cT = (cT + dT) -- Prepare for next segment and adjust the delta
  end; table.insert(tB, Vector(tV[nV])) -- Bezier must include both ends
  return tB -- Return the calculated curve table array
end

--[[
 * Fills up the the general curve space for the given player
 * https://en.wikipedia.org/wiki/B%C3%A9zier_curve
 * oPly > Player to fill the calculation for
 * nSmp > Amount of samples between each node
]]
function CalculateBezierCurve(oPly, nSmp)
  local tC = GetCacheCurve(oPly)
  if(not tC) then LogInstance("Curve missing"); return nil end
  local nC = #tC.Node; if(nC <= 0) then
    LogInstance("Nodes missing"); return nil end
  local iSmp = math.floor((nC - 1) * nSmp)
  table.Empty(tC.Snap) -- The size of all snaps
  tC.SSize, tC.SKept = 0, 0 -- Amount of snapped points
  table.Empty(tC.CNode) -- Reset the curve and snapping
  table.Empty(tC.CNorm); tC.CSize = 0 -- And normals
  GetBezierCurve(tC.Node, iSmp, tC.CNode)
  GetBezierCurve(tC.Norm, iSmp, tC.CNorm)
  tC.Info.UCS[1]:Set(tC.CNode[1]) -- Put the first node in the UCS
  tC.Info.UCS[2]:Set(tC.CNorm[1]) -- Put the first normal in the UCS
  tC.CSize = iSmp + 2 -- Get stack depth total samples including ends
  return tC -- Return the updated curve information reference
end

--[[
 * Fills up the the general curve space for the given player
 * https://jpop.fandom.com/wiki/STYX_HELIX
 * https://en.wikipedia.org/wiki/Helix
 * oPly > Player to fill the calculation for
 * vO > Origin position as a world space vector
 * aO > Origin angle as a world space orientation
 * nR > Radius margin used for resize the circle
 * vT > Amount of samples to calculate the curve for
 * vD > Displacement for every full turn given by X/Y/Z offsets
 * aD > Total turning angle (Y) and direction bend for every full turn (P/R)
]]
function CalculateHelixCurve(oPly, vOrg, aOrg, nRad, nSmp, vDsp, aDsp)
  local tC, nAng = GetCacheCurve(oPly); if(not tC) then
    LogInstance("Curve missing"); return nil end
  table.Empty(tC.Snap) -- The size of all snaps
  tC.SSize, tC.SKept, tC.MSize = 0, 0, 0 -- Amount of snapped points
  table.Empty(tC.Base) -- Reset the curve and snapping
  table.Empty(tC.Node) -- Reset the curve and snapping
  table.Empty(tC.Norm); tC.Size = 0 -- And normals
  table.Empty(tC.CNode) -- Reset the curve and snapping
  table.Empty(tC.CNorm); tC.CSize = 0 -- And normals
  tC.Info.Ors[1]:Zero(); tC.Info.Ors[2]:Zero()
  tC.Info.Ore[1]:Zero(); tC.Info.Ore[2]:Zero()
  -- Yaw is unused anyway so scale it and apply end angle
  local aDsp = (IsHere(aDsp) and Angle(aDsp) or Angle(tC.Info.HADsp))
  local noP, noY, noR = aDsp:Unpack(); nAng = noY
  if(nAng == 0) then LogInstance("Helix new arc is zero "..GetReport(aDsp)); return nil end
  -- Update linear offsets
  local vDsp = (IsHere(vDsp) and Vector(vDsp) or Vector(tC.Info.HVDsp))
  -- Check radius and fallback to the last one
  local nRad = (tonumber(nRad) or tonumber(tC.Info.HNRad) or 0)
  if(nRad == 0) then LogInstance("Radius margin is zero"); return nil end
  -- Read curve samples and fallback to the last one
  local vT = (tonumber(nSmp) or tonumber(tC.Info.HNSmp) or 0); if(vT <= 0) then
    vT = 100; LogInstance("Samples default to [100] "..GetReport(nSmp)) end
  -- Check curve samples value sanity
  local rT = math.floor(vT); if(rT < 2) then
    LogInstance("Samples mismatch "..GetReport(vT, rT)); return nil end
  -- Store the last call parameters if the helix generation
  tC.Info.HNRad, tC.Info.HNSmp = nRad, rT
  tC.Info.HVDsp, tC.Info.HADsp = vDsp, aDsp
  -- When new origin is given use it otherwise use the last one
  local vOrg = Vector(vOrg or tC.Info.Oro[1]); tC.Info.Oro[1]:Set(vOrg)
  local aOrg = Angle (aOrg or tC.Info.Oro[2]); tC.Info.Oro[2]:Set(aOrg)
  -- The actual helix internals calculation for building
  local tH , tN, tB = tC.Node, tC.Norm, tC.Base
  local tcH, tcN = tC.CNode, tC.CNorm
  local vF, vR = aOrg:Forward(), aOrg:Right()
  local vU, dA = aOrg:Up(), -(nAng / (rT - 1))
  -- Pitch and roll bend the helix direction for every full turn
  noP, noR = math.NormalizeAngle(noP), math.NormalizeAngle(noR)
  local vB = (vR * noP) + (vF * noR) -- Bend axis relative to the origin
  local nB = vB:Length(); vB:Normalize() -- Bend degrees per turn
  if(nRad < 0) then nRad = math.abs(nRad); dA = -dA; vR:Negate() end
  local nN = math.ceil(nRad * math.rad(math.abs(dA))) -- Ark length
  local nC, nD = rT + (rT - 1) * nN, (nN + 1) -- Total points
  tC.Size = rT; tC.CSize = nC; tC.MSize = nN
  local vx, vy, vz = vDsp:Unpack(); dA = dA / nD
  -- Linear offsets are applied for every full turn (360 degrees)
  local nT = math.abs(nAng) / (360 * (rT - 1) * nD) -- Turns per sample
  vx, vy, vz = vx * nT, vy * nT, vz * nT
  nB = nB * nT -- Bend degrees per sample
  local vS = (vF * vx) + (vR * vy) + (vU * vz)
  local nS, aS = vS:Length(), vS:Angle() -- Center step length and direction
  local vP = Vector(vR) vP:Mul(nRad)
  table.Empty(tcH); table.Empty(tcN)
  local oO = Vector(vOrg); oO:Add(vP)
  local oB = Vector(oO); vP:Negate()
  -- Yaw is the total end angle
  local oA = vP:AngleEx(vU)
  local vA, vT = Vector(), Vector()
  local aF, aR, aU = Vector(), Vector(), Vector()
  local oH = BasisVector(Vector(vP), oA)
  local aO, aC = Angle(oA), Angle(aS) -- Used to avoid accumulating errors
  table.insert(tcH, Vector(oO)); tcH[1]:Add(vP)
  table.insert(tH , Vector(oO)); tH [1]:Add(vP)
  table.insert(tcN, vU); table.insert(tN, vU)
  tC.Info.Ors[1]:Set(oO)
  tC.Info.Ors[2]:Set(oA)
  for iC = 2, rT do
    for iN = 1, nD do
      local iP = ((iC-2) * nD + iN) -- Previous curve point
      -- Turn around the origin direction then bend the result
      oA:Set(aO); oA:RotateAroundAxis(vU, dA * iP)
      aC:Set(aS); if(nB > 0) then
        oA:RotateAroundAxis(vB, nB * iP)
        aC:RotateAroundAxis(vB, nB * iP)
      end -- The center moves along the bent direction
      vS:Set(aC:Forward()); vS:Mul(nS); oO:Add(vS)
      local vV = Vector(oO)
      aF:Set(oA:Forward()) aF:Mul(oH.x)
      aR:Set(oA:Right())   aR:Mul(oH.y)
      aU:Set(oA:Up())      aU:Mul(oH.z)
      vV:Add(aF); vV:Add(aR); vV:Add(aU)
      vA:Set(vV); vA:Sub(tcH[iP])
      vT:Set(oO); vT:Sub(vV)
      local vN = vT:Cross(vA); vN:Normalize()
      -- Make the sample direction independent
      if(vN:Dot(oA:Up()) < 0) then vN:Negate() end
      table.insert(tcH, vV)
      table.insert(tcN, vN)
      if(iN == nD) then
        table.insert(tB, Vector(oO))
        table.insert(tH, vV)
        table.insert(tN, vN)
      end
    end
  end
  tC.Info.Ore[1]:Set(oO)
  tC.Info.Ore[2]:Set(oA)
  tC.Info.UCS[1]:Set(tC.CNode[1]) -- Put the first node in the UCS
  tC.Info.UCS[2]:Set(tC.CNorm[1]) -- Put the first normal in the UCS
  return tC -- Return the updated curve information reference
end

function GetToolInformation()
  local cWM = GetContainer("WORK_MODE")
  local nWM = (cWM and cWM:GetSize() or 0); if(nWM <= 0) then
    LogInstance("Mismatch "..GetReport(nWM)); return nil end
  local tD, tO = TABLE_TOOLINF, {}
  local tH, iO, snAV = TABLE_IHEADER, 0, MISS_NOAV
  for iD = 1, #tD do local vD = tD[iD]
    for iW = 1, nWM do
      iO = iO + 1; tO[iO] = table.Copy(tH)
      for k, v in pairs(vD) do tO[iO][k] = v end
      tO[iO].op   = iW -- Transfer mandatory values
      tO[iO].name = GetConcat(tO[iO].name, ".", tostring(iW))
      if(vD.name == "workmode") then
        local sW = tostring(cWM:Select(iW) or snAV):lower()
        tO[iO].icon = ToIcon("workmode_"..sW)
      end
    end
  end; return tO
end
