local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local _tl_io = _tl_compat and _tl_compat.io or io; local _tl_ipairs = _tl_compat and _tl_compat.ipairs or ipairs; local _tl_os = _tl_compat and _tl_compat.os or os; local _tl_pairs = _tl_compat and _tl_compat.pairs or pairs; local _tl_table = _tl_compat and _tl_compat.table or table




local teal = require("teal.init")

local function right_pad(str, wid)
   return (" "):rep(wid - #str) .. str
end

return function(tlconfig)
   local w = {}
   local longest = 0
   for warning, _ in _tl_pairs(teal.warning_set()) do
      if #warning > longest then
         longest = #warning
      end
      _tl_table.insert(w, warning)
   end
   _tl_table.sort(w)

   print("Compiler warnings:")
   for _, v in _tl_ipairs(w) do
      _tl_io.write(" ", right_pad(v, longest), " : ")
      local status = tlconfig._disabled_warnings_set[v] and "disabled" or
      tlconfig._warning_errors_set[v] and "promoted to error" or
      "enabled"
      print(status)
   end

   _tl_os.exit(0)
end
