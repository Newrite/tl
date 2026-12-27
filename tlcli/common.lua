local _tl_compat; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = pcall(require, 'compat53.module'); if p then _tl_compat = m end end; local _tl_io = _tl_compat and _tl_compat.io or io; local _tl_os = _tl_compat and _tl_compat.os or os; local _tl_package = _tl_compat and _tl_compat.package or package; local _tl_pairs = _tl_compat and _tl_compat.pairs or pairs; local _tl_table = _tl_compat and _tl_compat.table or table; local common = {}



common.sep = _tl_package.config:sub(1, 1)

function common.keys(m)
   local keys = {}
   for k, _ in _tl_pairs(m) do
      _tl_table.insert(keys, k)
   end
   _tl_table.sort(keys)
   return keys
end

do
   local function split_drive(filename)
      if common.sep == "\\" then
         local d, r = filename:match("^(.:)(.*)$")
         if d then
            return d, r
         end
      end
      return "", filename
   end

   local cd_cache
   local function cd()
      if cd_cache then
         return cd_cache
      end
      local wd = _tl_os.getenv("PWD")
      if not wd then
         local pd = _tl_io.popen("cd", "r")
         wd = pd:read("*l")
         pd:close()
      end
      cd_cache = wd
      return wd
   end

   function common.normalize(filename)
      local drive = ""

      if common.sep == "\\" then
         filename = filename:gsub("\\", "/")
         drive, filename = split_drive(filename)
      end

      if filename:sub(1, 1) ~= "/" then
         filename = cd() .. "/" .. filename
         drive, filename = split_drive(filename)
      end

      local root = ""
      if filename:sub(1, 1) == "/" then
         root = "/"
      end

      local pieces = {}
      for piece in filename:gmatch("[^/]+") do
         if piece == ".." then
            local prev = pieces[#pieces]
            if not prev or prev == ".." then
               _tl_table.insert(pieces, "..")
            elseif prev ~= "" then
               _tl_table.remove(pieces)
            end
         elseif piece ~= "." then
            _tl_table.insert(pieces, piece)
         end
      end

      filename = (drive .. root .. _tl_table.concat(pieces, "/")):gsub("/*$", "")

      if common.sep == "\\" then
         filename = filename:gsub("/", "\\")
      end

      return filename, drive .. common.sep
   end
end

function common.get_output_filename(file_name, root, outdir, custom_ext)
   if file_name == "-" then return "-" end

   local tail
   if root then
      file_name = common.normalize(file_name)
      root = common.normalize(root)
      if file_name:sub(1, #root) == root then
         tail = file_name:sub(#root + 1):gsub("^" .. common.sep .. "+", "")
      end
   end
   if not tail then
      tail = file_name:match("[^%" .. common.sep .. "]+$")
   end
   if not tail then
      return
   end
   if outdir then
      tail = outdir .. common.sep .. tail
   end

   local name, ext = tail:match("(.+)%.([a-zA-Z]+)$")
   if not name then name = tail end

   if custom_ext then
      return name .. custom_ext
   elseif ext ~= "lua" then
      return name .. ".lua"
   else
      return name .. ".out.lua"
   end
end

function common.printerr(s)
   _tl_io.stderr:write(s .. "\n")
end

function common.die(msg)
   common.printerr(msg)
   _tl_os.exit(1)
end

return common
