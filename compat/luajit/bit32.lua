-- SPDX-License-Identifier: MIT
-- Six bit32 operations for LuaJIT's bundled Lua BitOp module.
local bit = require("bit")
local abs, floor, type, error, select = math.abs, math.floor, type, error, select
local domain = 2251799813685248 -- 2^51, excluded
local modulus = 4294967296 -- 2^32

local function integer(value)
   if type(value) ~= "number" or not (abs(value) < domain) or value ~= floor(value) then
      error("bit32 operand must be a finite integer with magnitude below 2^51", 3)
   end
   return value
end

local function word(value)
   return integer(value) % modulus
end

local function fold(operation, initial)
   return function(...)
      local result = initial
      for i = 1, select("#", ...) do
         result = operation(result, word((select(i, ...))))
      end
      return result % modulus
   end
end

local function shift(operation, reverse)
   return function(value, count)
      local input, distance = word(value), integer(count)
      if abs(distance) >= 32 then
         return 0
      end
      if distance < 0 then
         return reverse(input, -distance) % modulus
      end
      return operation(input, distance) % modulus
   end
end

return {
   band = fold(bit.band, -1),
   bor = fold(bit.bor, 0),
   bxor = fold(bit.bxor, 0),
   bnot = function(value) return bit.bnot(word(value)) % modulus end,
   lshift = shift(bit.lshift, bit.rshift),
   rshift = shift(bit.rshift, bit.lshift),
}
