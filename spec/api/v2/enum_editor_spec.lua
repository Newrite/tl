local tl = require("teal.api.v2")
local util = require("spec.util")

describe("editor integration", function()
   it("exports the type codes used in type reports", function()
      assert.is_number(tl.typecodes.FUNCTION)
      assert.is_number(tl.typecodes.ENUM)
   end)

   it("scopes unsaved enum declarations to their checking environment", function()
      util.mock_io(finally, {
         ["compass.tl"] = [[local record Api
            enum Direction "south" end
         end
         return Api]],
      })
      local env = assert(tl.new_env({
         module_source = function(filename)
            if filename:match("compass%.tl$") then
               return [[local record Api
                  enum Direction "north" end
               end
               return Api]]
            end
         end,
      }))
      local source = [[local api = require("compass")
         return api.Direction.north]]
      local code, result = tl.gen(source, env)
      assert.same({}, result.type_errors)
      assert.matches('"north"', code)
      local disk = tl.check_string(source, assert(tl.new_env()))
      assert.same(1, #disk.type_errors)
      assert.matches("unknown enum member: north", disk.type_errors[1].msg)
   end)
end)
