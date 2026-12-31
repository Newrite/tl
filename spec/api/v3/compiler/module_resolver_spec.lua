local teal = require("teal")

describe("teal.compiler module_resolver", function()
   it("loads virtual modules without consulting package.path", function()
      local compiler = teal.compiler({
         module_resolver = function(name)
            if name == "memory.file" then
               return "memory/file.tl", [[local value: integer = "bad"
                  return value]]
            end
         end,
      })
      local module, errors = compiler:require("memory.file")
      assert(module.filename == "memory/file.tl")
      assert(#errors.type_errors == 1)
      assert(errors.type_errors[1].filename == "memory/file.tl")
   end)

   it("treats a miss as final even when the file exists on disk", function()
      local disk = teal.compiler()
      assert(disk:require("teal.gen.targets"))
      local isolated = teal.compiler({ module_resolver = function() return nil, nil end })
      local module, _, err = isolated:require("teal.gen.targets")
      assert(not module and err == "could not load module 'teal.gen.targets'")
   end)
end)
