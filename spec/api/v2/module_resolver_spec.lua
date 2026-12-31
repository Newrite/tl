local tl = require("teal.api.v2")

describe("tl.new_env module_resolver", function()
   it("resolves nested imports, remembers filenames and reuses checked modules", function()
      local calls = {}
      local env = assert(tl.new_env({
         module_resolver = function(name)
            calls[name] = (calls[name] or 0) + 1
            if name == "pkg.main" then
               return "virtual/main.tl", [[local data = require("pkg.data")
                  local n: integer = data.n
                  return n]]
            elseif name == "pkg.data" then
               return "virtual/data.d.tl", [[local record Data
                  n: integer
               end
               return Data]]
            end
         end,
         predefined_modules = {"pkg.main"},
      }))
      local r = tl.check_string([[local n: integer = require("pkg.main")
         return n]], env, "consumer.tl")
      assert(#r.type_errors == 0)
      assert(#env.loaded["virtual/main.tl"].type_errors == 0)
      assert(r.dependencies["pkg.main"] == "virtual/main.tl")
      assert(env.loaded["virtual/main.tl"].dependencies["pkg.data"] == "virtual/data.d.tl")
      assert(calls["pkg.main"] == 1 and calls["pkg.data"] == 1)
   end)

   it("keeps module_source as an overlay on resolved code", function()
      local env = assert(tl.new_env({
         module_resolver = function() return "mem.tl", "return 42" end,
         module_source = function(path)
            assert(path == "mem.tl")
            return "return false"
         end,
      }))
      local r = tl.check_string([[local n: integer = require("mem")
         return n]], env)
      assert(#r.type_errors == 1 and r.type_errors[1].msg:match("boolean"))
   end)

   it("does not share module results between environments", function()
      for _, code in ipairs({"return true", "return 1"}) do
         local env = assert(tl.new_env({
            module_resolver = function() return "same.tl", code end,
         }))
         local r = tl.check_string([[local n: integer = require("same")
            return n]], env, "main.tl")
         assert(#r.type_errors == (code == "return 1" and 0 or 1))
      end
   end)
end)
