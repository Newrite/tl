local tl = require("tl")

local function generate(input, mode)
   local env = assert(tl.new_env({ defaults = {
      feat_lax = "off", feat_arity = "on", gen_target = "5.1", gen_compat = mode,
   } }))
   local code, result = tl.gen(input, env)
   assert.same({}, result.syntax_errors)
   assert.same({}, result.type_errors)
   return assert(code, result.gen_error)
end

local function sandbox(code, globals)
   local env = setmetatable(globals, { __index = _G })
   if setfenv then
      return setfenv(assert(loadstring(code)), env)
   end
   return assert(load(code, "compatibility test", "t", env))
end

describe("Lua 5.1 compatibility bindings", function()
   it("resolves generated bindings independently of local names and preserves ordinary calls", function()
      local input = [[
         local _tl_floor: integer = 71
         local record MockMath
            floor: function(number): integer
         end
         local function run(math: MockMath, value: string | number): integer
            local type = function(_: string | number): string return "string" end
            local _tl_floor_1: integer = 7
            assert(math.floor(2.5) == 1 and type(value) == "string")
            return (value is string) and _tl_floor_1 or 5 // 2
         end
         local _tl_type = 3
         return run({ floor = function(_: number): integer return 1 end }, 5),
                _tl_floor + _tl_type
      ]]
      for _, mode in ipairs({ "off", "optional" }) do
         local globals = { require = function() error("unavailable compatibility module") end }
         local a, b = sandbox(generate(input, mode), globals)()
         assert.same({ 2, 74 }, { a, b })
      end
   end)

   it("uses a single operand result and keeps dependencies tied to each mode", function()
      local builds = {}
      local input = [[
         local calls = 0
         local function pair(): integer, integer
            calls = calls + 1
            return 4, 0
         end
         local record MockBit
            band: function(integer, integer): integer
         end
         local function run(bit32: MockBit): integer
            local _tl_bit32 = 12
            local _tl_bit32_1 = 13
            if bit32.band(5, 4) ~= 0 then error("lost local call") end
            local result = 5 & pair()
            if calls ~= 1 or _tl_bit32 + _tl_bit32_1 ~= 25 then error("lost operand or local") end
            return result
         end
         return run({ band = function(_: integer, _mask: integer): integer return 0 end })
      ]]
      for _, mode in ipairs({ "optional", "required", "off", "required", "optional" }) do
         builds[mode] = generate(input, mode)
      end
      local bit = { band = function(a, b, ...)
         assert.equal(0, select("#", ...))
         assert.same({ 5, 4 }, { a, b })
         return 4
      end }
      local calls = {}
      local function dependency(name)
         calls[#calls + 1] = name
         error("dependency is unavailable")
      end
      assert.equal(4, sandbox(builds.off, { bit32 = bit, require = dependency })())
      assert.same({}, calls)
      assert.has_error(sandbox(builds.optional, { bit32 = false, require = dependency }))
      assert.same({ "bit32" }, calls)
      local ok, err = pcall(sandbox(builds.required, { bit32 = false, require = dependency }))
      assert.is_false(ok)
      assert.matches("dependency is unavailable", err, 1, true)
      assert.same({ "bit32", "bit32" }, calls)
   end)

   it("classifies integer and nil aliases and union constituents without math.type", function()
      local classify = sandbox(generate([[
         local type Count = integer
         local type Missing = nil
         return function(value: string | number | nil): integer
            local math = 4
            if value is Count | Missing then
               return (value is Missing) and 1 or math - 2
            elseif value is number then
               return 3
            end
            return 4
         end
      ]], "off"), {})()
      assert.same({ 2, 2, 3, 1, 4 }, {
         classify(5), classify(5.0), classify(5.25), classify(nil), classify("text"),
      })
   end)

   it("uses the bound integer helper when the emitter target differs from the checker", function()
      -- Cyan run type checks for the project target but emits for the host.
      local input = [[
         return function(value: string | number): boolean
            return value is integer
         end
      ]]
      for _, target in ipairs({ "5.1", "5.3", "5.4" }) do
         local env = assert(tl.new_env({ defaults = {
            feat_lax = "off", gen_target = target, gen_compat = "off",
         } }))
         local _, result = tl.gen(input, env)
         assert.same({}, result.syntax_errors)
         assert.same({}, result.type_errors)
         for _, host in ipairs({ "5.1", "5.3", "5.4" }) do
            local code = assert(tl.generate(result.ast, host))
            local globals = { math = {
               floor = math.floor,
               type = function(v)
                  if type(v) == "number" then
                     return v == math.floor(v) and "integer" or "float"
                  end
               end,
            } }
            local check = sandbox(code, globals)()
            assert.is_true(check(2200), target .. " -> " .. host)
            assert.is_false(check(2.5), target .. " -> " .. host)
            assert.is_false(check("2200"), target .. " -> " .. host)
         end
      end
   end)

   it("lowers floor and unary bit metamethods with one result on either receiver", function()
      local code = generate([[
         local record Left
            value: integer
            metamethod __idiv: function(Left, integer): (integer, integer)
            metamethod __bnot: function(Left): (integer, integer)
         end
         local record Right
            value: integer
            metamethod __idiv: function(integer, Right): (integer, integer)
         end
         local function left(a: Left, b: integer): integer, integer
            return a.value + b, 90
         end
         local function inverse(a: Left): integer, integer
            return -a.value, 91
         end
         local function right(a: integer, b: Right): integer, integer
            return a - b.value, 92
         end
         local a = setmetatable({ value = 5 } as Left, { __idiv = left, __bnot = inverse })
         local b = setmetatable({ value = 4 } as Right, { __idiv = right })
         local getmetatable = function(_: any): nil return nil end
         local function count(...: integer): integer return select("#", ...) end
         assert(getmetatable(a) == nil)
         return a // 2, 2 // b, count(a // 2), count(2 // b), count(~a), ~a
      ]], "off")
      assert.same({ 7, -2, 1, 1, 1, -5 }, { sandbox(code, {})() })
   end)
end)
