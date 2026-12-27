local mode = ... or "off"
assert(jit, "run with LuaJIT")
package.path, package.cpath = "./?.lua", ""
assert(not package.loaded.tl, "the preparation compiler must be absent")
if mode == "off" then
   bit32 = require("bit32")
else
   assert(mode == "optional" or mode == "required", "unknown compatibility mode")
end
local function validate(provider)
   assert(provider.bnot(0) == 4294967295, "expected unsigned bit32 results")
   assert(provider.lshift(1, 31) == 2147483648, "expected unsigned high bit")
   assert(provider.lshift(8, -1) == 4, "expected negative shifts to reverse")
   assert(provider.rshift(1, -32) == 0, "expected out-of-width shifts to return zero")
end
if bit32 then
   validate(bit32)
else
   validate(require("bit32"))
end
local dispatch = require("dispatch")
assert(dispatch(5) == "ready")
assert(dispatch(0) == "waiting")
assert(dispatch(5.25) == "fraction")
assert(dispatch("text") == "text")
assert(not pcall(require, "tl"), "runtime must not be able to load the preparation compiler")
print("ready, waiting, fraction, text")
