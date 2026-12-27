local compiler, source = ...
local teal = assert(loadfile(compiler))()
package.path = source .. "/?.lua"
local previous = assert(teal.new_env({
   defaults = { feat_lax = "off", feat_arity = "on", gen_target = "5.1", gen_compat = "off" },
}))
for _, module in ipairs({ "flags", "dispatch" }) do
   local input = assert(io.open(source .. "/" .. module .. ".tl", "rb"))
   local contents = input:read("*a")
   input:close()
   local code, result = teal.gen(contents, previous)
   for _, group in ipairs({ result.syntax_errors, result.type_errors }) do
      for _, diagnostic in ipairs(group) do
         io.stderr:write(("%s:%d:%d: %s\n"):format(module, diagnostic.y, diagnostic.x, diagnostic.msg))
      end
      assert(#group == 0)
   end
   assert(code, result.gen_error)
   local target = assert(io.open(module .. ".lua", "wb"))
   assert(target:write(code))
   assert(target:close())
end
