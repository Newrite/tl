local util = require("spec.util")
local tl = require("tl")

describe("^", function()
   it("binds more tightly than prefix operators and associates to the right", function()
      local code, result = tl.gen("return -2^2, (-2)^2, 2^-2^2, 2^3^2, not 2^2")
      assert.same({}, result.syntax_errors)
      assert.same({}, result.type_errors)
      local lua = assert((loadstring or load)(assert(code)))
      assert.same({ -4, 4, 0.0625, 512, false }, { lua() })
   end)

   it("keeps adjacent unary minuses separate when generating Lua", function()
      local input = [[
         local function plain(n: integer): integer return - -n end
         local function power(n: integer): number return - -n^2 end
         local function grouped(n: integer): number return -(-n as number)^2 end
         local function exponent(n: integer): number return 2^- -n^2 end
         return plain, power, grouped, exponent
      ]]
      local code, result = tl.gen(input)
      assert.same({}, result.syntax_errors)
      assert.same({}, result.type_errors)
      local plain, power, grouped, exponent = assert((loadstring or load)(assert(code)))()
      assert.same({ 5 }, { plain(5) })
      assert.same({ 25 }, { power(5) })
      assert.same({ -25 }, { grouped(5) })
      assert.same({ 33554432 }, { exponent(5) })
   end)

   it("pass", util.check([[
      local x = 1
      local y = 2
      local z: number = 3
      z = x ^ y ^ 0.5
   ]]))

   it("fail", util.check_type_error([[
      local x = 1
      local y = 2
      local z = 3
      z = x ^ y ^ 0.5
   ]], {
      { y = 4, msg = "got number, expected integer" },
   }))

end)
