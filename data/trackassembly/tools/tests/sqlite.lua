--[[
 * Replaces the `sql` library with an in-memory database
 * Uses the system SQLite via LuaJIT FFI. Returns nil when there is none
]]
local ffi = require("ffi")
ffi.cdef[[
int sqlite3_open(const char*, void**); int sqlite3_close(void*);
int sqlite3_prepare_v2(void*, const char*, int, void**, const char**);
int sqlite3_step(void*); int sqlite3_finalize(void*); int sqlite3_column_count(void*);
const char* sqlite3_column_name(void*, int); const char* sqlite3_column_text(void*, int);
const char* sqlite3_errmsg(void*);]]
local C; for _, n in ipairs({"libsqlite3.so.0", "sqlite3", "sqlite3.dll", "winsqlite3"}) do
  local ok, l = pcall(ffi.load, n); if(ok) then C = l; break end end
if(not C) then return nil end
return function()
  local p = ffi.new("void*[1]"); C.sqlite3_open(":memory:", p)
  local db, sErr = p[0], nil
  local S = {}
  function S.LastError() return sErr end
  function S.Query(q) local st = ffi.new("void*[1]")
    if(C.sqlite3_prepare_v2(db, q, -1, st, nil) ~= 0) then sErr = ffi.string(C.sqlite3_errmsg(db)); return false end
    local r = {}; while(true) do local n = C.sqlite3_step(st[0])
      if(n == 100) then local t = {}
        for i = 0, C.sqlite3_column_count(st[0]) - 1 do local v = C.sqlite3_column_text(st[0], i)
          if(v ~= nil) then t[ffi.string(C.sqlite3_column_name(st[0], i))] = ffi.string(v) end end
        r[#r + 1] = t
      elseif(n == 101) then break
      else sErr = ffi.string(C.sqlite3_errmsg(db)); C.sqlite3_finalize(st[0]); return false end
    end; C.sqlite3_finalize(st[0]); return (r[1] and r or nil) end
  function S.TableExists(n) return S.Query("SELECT 1 FROM sqlite_master WHERE name = '"..n.."' COLLATE NOCASE") ~= nil end
  function S.Begin() S.Query("BEGIN;") end
  function S.Commit() S.Query("COMMIT;") end
  return S
end
