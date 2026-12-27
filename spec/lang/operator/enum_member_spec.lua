local tl = require("tl")
local util = require("spec.util")

local direction = [[
local enum Direction
   "north"
   "south"
   "due-west"
   "end"
end
]]

describe("qualified string enum members", function()
   it("emits literal values for locals, aliases and nested enum types", function()
      for _, target in ipairs({ "5.1", "5.4" }) do
         local env = assert(tl.new_env({ defaults = { gen_target = target, gen_compat = "off" } }))
         local code, result = tl.gen(direction .. [[
            local type Alias = Direction
            local record Api
               enum Side
                  "left"
               end
            end
            local function accepts(d: Direction): boolean
               return d == Direction.north
            end
            local m: {Direction:integer} = { [Alias.south] = 9 }
            local side: Api.Side = Api.Side.left
            local literal: Direction = "due-west"
            return accepts(Alias.north), m[Direction.south], side, literal, Direction.north:upper()
         ]], env)
         assert.same({}, result.syntax_errors)
         assert.same({}, result.type_errors)
         assert.is_nil(code:match("Direction"))
         assert.is_nil(code:match("Alias"))
         assert.is_nil(code:match("%.left"))
         local run = assert((loadstring or load)(code))
         assert.same({true, 9, "left", "due-west", "NORTH"}, {run()})
      end
   end)

   it("resolves predeclared enums without a runtime global", function()
      util.mock_io(finally, {
         ["sdk.d.tl"] = [[global enum State "ready" "busy" end]],
      })
      local env = assert(tl.new_env({ predefined_modules = {"sdk"} }))
      local code, result = tl.gen("local state: State = State.ready; return state", env)
      assert.same({}, result.type_errors)
      assert.is_nil(code:match("State"))
      assert.same("ready", assert((loadstring or load)(code))())
   end)

   it("distinguishes overlapping enum types", util.check_type_error(direction .. [[
local enum Other "north" end
local other: Other = Direction.north
]], { { y = 8, msg = "Direction is not a Other" } }))

   it("preserves nominal inference and checks literal spelling", util.check_type_error(direction .. [[
local d = Direction.north
return d == "nroth"
]], { { y = 8, msg = 'string "nroth" is not a member of Direction' } }))

   it("diagnoses missing members on the identifier", util.check_type_error(direction .. [[
local d = Direction.nroth
]], { { y = 7, x = 21, msg = "unknown enum member: nroth" } }))

   it("does not allow assignments", util.check_type_error(direction .. [[
Direction.north = "south"
]], { { y = 7, msg = "cannot assign to an enum member" } }))

   it("does not turn a type into a value", util.check_type_error(direction .. [[
local function take(d: Direction) print(d) end
take(Direction)
]], { { y = 8, msg = "cannot use a type definition as a concrete value" } }))

   it("does not erase a call on the left of a nested member", util.check_type_error([[
      local record Api
         enum Side "left" end
      end
      local function get(): Api return {} end
      return get().Side.left
   ]], { { y = 5, msg = "enum member requires a static type path" } }))

   it("leaves shadowing table receivers alone", function()
      local code, result = tl.gen(direction .. [[
         local function get(Direction: {string:integer}): integer
            return Direction.north
         end
         return get({north = 7})
      ]])
      assert.same({}, result.type_errors)
      assert.same(7, assert((loadstring or load)(code))())
   end)
end)
