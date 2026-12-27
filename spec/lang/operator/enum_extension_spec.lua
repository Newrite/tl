local tl = require("tl")

local function check(source, target)
   local env = assert(tl.new_env({ defaults = { gen_target = target or "5.1", gen_compat = "off" } }))
   local code, result = tl.gen(source, env)
   assert.same({}, result.syntax_errors)
   return code, result.type_errors
end

describe("explicit enum extensions", function()
   it("widens through aliases, qualified bases and a diamond without runtime conversions", function()
      for _, target in ipairs({ "5.1", "5.4" }) do
         local code, errors = check([[
            local record Api
               enum Common
                  "missing"
               end
               enum Refusal is Common
                  "busy"
               end
            end
            local type Alias = Api.Common
            local enum Visit is Alias
               "moved"
            end
            local enum Outcome is Api.Refusal, Visit
               "done"
            end
            local function widen(reason: Api.Common): Outcome
               return reason
            end
            local result: Outcome = Api.Refusal.busy
            local all <total>: {Outcome:integer} = { missing = 1, busy = 2, moved = 3, done = 4 }
            return all[widen(Api.Common.missing)], all[result], all[Outcome.moved]
         ]], target)
         assert.same({}, errors)
         assert.falsy(code:find("Outcome%."))
         assert.falsy(code:find("Api%.Refusal"))
         assert.same({ 1, 2, 3 }, { assert((loadstring or load)(code))() })
      end
   end)

   it("rejects narrowing, unrelated lookalikes, unknown values and incomplete maps", function()
      for _, line in ipairs({
         'local bad: Base = wide',
         'local bad: Peer = base',
         'local bad: Wide = peer',
         'local bad: Wide = "other"',
         'local bad <total>: {Wide:integer} = { extra = 1 }',
      }) do
         local _, errors = check([[
            local enum Base "shared" end
            local enum Peer "shared" end
            local enum Wide is Base "extra" end
            local base: Base = "shared"
            local peer: Peer = "shared"
            local wide: Wide = "extra"
         ]] .. line)
         assert.equal(1, #errors, line)
      end
   end)

   it("diagnoses invalid parents and ambiguous member origins", function()
      for _, case in ipairs({
         { 'local enum E is string "x" end', "not an enum" },
         { 'local enum E is E "x" end', "declared before" },
         { 'local record R end local enum E is R "x" end', "not an enum" },
         { 'local enum E is Absent "x" end', "Absent" },
         { 'local enum E is A, A "x" end', "repeated enum base" },
         { 'local enum E is A "shared" end', "conflicting enum member" },
         { 'local enum E is A, B "x" end', "conflicting enum member" },
      }) do
         local _, errors = check('local enum A "shared" end local enum B "shared" end ' .. case[1])
         assert.truthy(errors[1] and errors[1].msg:find(case[2], 1, true), case[1])
      end
   end)
end)
