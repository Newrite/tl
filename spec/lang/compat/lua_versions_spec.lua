local util = require("spec.util")

describe("Lua version compatibility", function()
   -- integral operators
   it("generates compat code for // operator", util.gen([[
      local function hello(n: number): number
         return 9
      end

      local x = 124 // 3
      local x = hello(12) // hello(hello(12) // 12)
   ]], [[
      local _tl_floor = math.floor; local function hello(n)
         return 9
      end

      local x = _tl_floor(124 / 3)
      local x = _tl_floor(hello(12) / hello(_tl_floor(hello(12) / 12)))
   ]], "5.1"))

   it("generates compat code for bitwise operators", util.gen([[


      local c = 0xcafebabe
      local x = 2 & (c >> ~4 | 0xff)
   ]], [[
      local _tl_bit32 = bit32; if not _tl_bit32 then local p, m = pcall(require, 'bit32'); if p then _tl_bit32 = m end end

      local c = 0xcafebabe
      local x = _tl_bit32.band(2, (_tl_bit32.bor(_tl_bit32.rshift(c, (_tl_bit32.bnot(4))), 0xff)))
   ]], "5.1"))

   it("distinguishes unary and binary '~' operators", util.gen([[


      local c = 0xcafebabe
      local x = c ~ 0xff
      local y = ~c ~ c
   ]], [[
      local _tl_bit32 = bit32; if not _tl_bit32 then local p, m = pcall(require, 'bit32'); if p then _tl_bit32 = m end end

      local c = 0xcafebabe
      local x = _tl_bit32.bxor(c, 0xff)
      local y = _tl_bit32.bxor(_tl_bit32.bnot(c), c)
   ]], "5.1"))

   it("generates compat code for bitwise unary operator metamethods", util.gen([[

      local type Rec = record
         x: number
         metamethod __bnot: function(Rec): number
      end

      local rec_mt: metatable<Rec> = {
         __bnot = function(self: Rec): number
            return -self.x
         end
      }

      local r = setmetatable({} as Rec, rec_mt)

      print((~r) * 2)
   ]], [[
      local _tl_mt; do local gm = getmetatable; _tl_mt = function(m, s, a, b) if s == 0 then return (gm(a)[m](a)) end; if s == 1 then return (gm(a)[m](a, b)) end; return (gm(b)[m](a, b)) end end





      local rec_mt = {
         __bnot = function(self)
            return -self.x
         end,
      }

      local r = setmetatable({}, rec_mt)

      print((_tl_mt("__bnot", 0, r)) * 2)
   ]], "5.1"))

   it("generates compat code for bitwise binary operator metamethods", util.gen([[

      local type Rec = record
         x: number
         metamethod __shl: function(Rec, Rec): number
      end

      local rec_mt: metatable<Rec> = {
         __shl = function(a: Rec, b: Rec): number
            return a.x + b.x
         end
      }

      local r = setmetatable({} as Rec, rec_mt)
      local s = setmetatable({} as Rec, rec_mt)

      print(r << s)
   ]], [[
      local _tl_mt; do local gm = getmetatable; _tl_mt = function(m, s, a, b) if s == 0 then return (gm(a)[m](a)) end; if s == 1 then return (gm(a)[m](a, b)) end; return (gm(b)[m](a, b)) end end





      local rec_mt = {
         __shl = function(a, b)
            return a.x + b.x
         end,
      }

      local r = setmetatable({}, rec_mt)
      local s = setmetatable({}, rec_mt)

      print(_tl_mt("__shl", 1, r, s))
   ]], "5.1"))

   it("generates compat code for the binary '~' operator metamethod", util.gen([[

      local type Rec = record
         x: number
         metamethod __bxor: function(Rec, Rec): number
      end

      local rec_mt: metatable<Rec> = {
         __bxor = function(a: Rec, b: Rec): number
            return a.x + b.x
         end
      }

      local r = setmetatable({} as Rec, rec_mt)
      local s = setmetatable({} as Rec, rec_mt)

      print(r ~ s)
   ]], [[
      local _tl_mt; do local gm = getmetatable; _tl_mt = function(m, s, a, b) if s == 0 then return (gm(a)[m](a)) end; if s == 1 then return (gm(a)[m](a, b)) end; return (gm(b)[m](a, b)) end end





      local rec_mt = {
         __bxor = function(a, b)
            return a.x + b.x
         end,
      }

      local r = setmetatable({}, rec_mt)
      local s = setmetatable({}, rec_mt)

      print(_tl_mt("__bxor", 1, r, s))
   ]], "5.1"))

   -- varargs
   it("generates compatibility code for named varargs with Lua 5.1", util.gen([[

      local function test(...args: boolean): integer, boolean
         return args.n, args[1]
      end
   ]], [[
      local _tl_table_pack = table.pack or function(...) return { n = select("#", ...), ... } end
      local function test(...) local args = _tl_table_pack(...)
         return args.n, args[1]
      end
   ]], "5.1"))

   it("generates compatibility code for named varargs with Lua 5.3", util.gen([[

      local function test(...args: boolean): integer, boolean
         return args.n, args[1]
      end
   ]], [[
      local _tl_table_pack = table.pack or function(...) return { n = select("#", ...), ... } end
      local function test(...) local args = _tl_table_pack(...)
         return args.n, args[1]
      end
   ]], "5.3"))

   it("generates compatibility code for named varargs with Lua 5.4", util.gen([[

      local function test(...args: boolean): integer, boolean
         return args.n, args[1]
      end
   ]], [[
      local _tl_table_pack = table.pack or function(...) return { n = select("#", ...), ... } end
      local function test(...) local args = _tl_table_pack(...)
         return args.n, args[1]
      end
   ]], "5.4"))

   it("does not generate compatibility code for named varargs with Lua 5.5", util.gen([[

      local function test(...args: boolean): integer, boolean
         return args.n, args[1]
      end
   ]], [[

      local function test(...args)
         return args.n, args[1]
      end
   ]], "5.5"))
end)
