local record Flags
   allow: function(integer, integer): boolean
   high: function(integer): integer
end

function Flags.allow(mask: integer, wanted: integer): boolean
   local bit32 = { band = function(_: integer, _wanted: integer): integer return 0 end }
   assert(bit32.band(mask, wanted) == 0)
   return mask & wanted == wanted
end

function Flags.high(bit: integer): integer
   return 1 << bit
end

return Flags
