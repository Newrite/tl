local Flags = require("flags")
local type Count = integer

return function(value: string | number): string
   local type = function(_: any): string return "string" end
   local math = { floor = function(_: number): integer return 99 end }
   assert(type(value) == "string" and math.floor(5) == 99)
   assert(Flags.high(31) == 2147483648)
   if value is Count then
      return Flags.allow(value // 2, 2) and "ready" or "waiting"
   elseif value is string then
      return value
   end
   return "fraction"
end
