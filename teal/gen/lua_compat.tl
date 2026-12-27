local tldebug = require("teal.debug")
local TL_DEBUG = tldebug.TL_DEBUG

local type environment = require("teal.environment")
local type GenCompat = environment.GenCompat
local type Result = environment.Result

local parser = require("teal.parser")
local type Node = parser.Node
local type NodeKind = parser.NodeKind
local node_at = parser.node_at

local metamethods = require("teal.metamethods")
local unop_to_metamethod = metamethods.unop_to_metamethod
local binop_to_metamethod = metamethods.binop_to_metamethod

local traversal = require("teal.traversal")
local type Visitor = traversal.Visitor
local traverse_nodes = traversal.traverse_nodes

local util = require("teal.util")
local sorted_keys = util.sorted_keys

local types = require("teal.types")
local type NominalType = types.NominalType
local type TypeDeclType = types.TypeDeclType

local record lua_compat
end

local function add_compat_entries(program: Node, gen_compat: GenCompat)
   local tl_debug = TL_DEBUG
   TL_DEBUG = nil

   local names: {string:boolean} = {}
   local refs: {string:{Node}} = {}
   traverse_nodes(nil, program, {
      allow_missing_cbs = true,
      after = function(_: nil, node: Node, _children: {nil}, _ret: nil): nil
         if node.tk then
            names[node.tk] = true
         end
         local nt = node.newtype
         if node.kind == "newtype" and nt is TypeDeclType then
            local def = nt.def
            if def is NominalType then
               names[def.names[1]] = true
            end
         end
         if node.compat_ref then
            local key = node.compat_ref
            refs[key] = refs[key] or {}
            table.insert(refs[key], node)
         end
      end,
   }, {})

   local function fresh(key: string): string
      local base = "_tl_" .. key:gsub("[^%w_]", "_")
      local name = base
      local suffix = 1
      while names[name] do
         name = base .. "_" .. suffix
         suffix = suffix + 1
      end
      names[name] = true
      return name
   end

   -- Each generated snippet is parsed independently. Sharing a checked AST
   -- across chunks would also share its aliases and optional/required mode.
   local n = 1
   local function prepend(text: string)
      local program_node, errors = parser.parse(text, "@internal", "lua")
      assert(#errors == 0, "invalid compiler-generated Lua: " .. text)
      local code = program_node as Node
      for _, c in ipairs(code) do
         table.insert(program, n, c)
         n = n + 1
      end
   end

   local function req(m: string): string
      return (gen_compat == "optional")
             and "pcall(require, '" .. m .. "')"
             or  "true, require('" .. m .. "')"
   end

   local compat_module: string
   local function get_compat_module(): string
      if not compat_module then
         compat_module = fresh("compat")
         prepend("local " .. compat_module .. "; if (tonumber((_VERSION or ''):match('[%d.]*$')) or 0) < 5.3 then local p, m = " ..
            req("compat53.module") .. "; if p then " .. compat_module .. " = m end end")
      end
      return compat_module
   end
   for _, key in ipairs(sorted_keys(refs)) do
      local alias = fresh(key)
      for _, node in ipairs(refs[key]) do
         node.compat_alias = alias
      end
      local declaration = "local " .. alias
      if key == "table.unpack" then
         prepend(declaration .. " = unpack or table.unpack")
      elseif key == "table.pack" then
         prepend(declaration .. [[ = table.pack or function(...) return { n = select("#", ...), ... } end]])
      elseif key == "bit32" then
         prepend(declaration .. " = bit32")
         if gen_compat ~= "off" then
            prepend("if not " .. alias .. " then local p, m = " .. req("bit32") .. "; if p then " .. alias .. " = m end end")
         end
      elseif key == "mt" then
         prepend(declaration .. "; do local gm = getmetatable; " .. alias .. " = function(m, s, a, b) " ..
            "if s == 0 then return (gm(a)[m](a)) end; " ..
            "if s == 1 then return (gm(a)[m](a, b)) end; " ..
            "return (gm(b)[m](a, b)) end end")
      elseif key == "math.maxinteger" then
         prepend(declaration .. " = math.maxinteger or 9007199254740992")
      elseif key == "math.mininteger" then
         prepend(declaration .. " = math.mininteger or -9007199254740992")
      elseif key == "floor" then
         prepend(declaration .. " = math.floor")
      elseif key == "type" then
         prepend(declaration .. " = type")
      elseif key == "native_integer" then
         if gen_compat == "off" then
            prepend(declaration .. " = math.type")
         else
            local module = get_compat_module()
            prepend(declaration .. " = (" .. module .. " and " .. module .. ".math or math).type")
         end
      elseif key == "integer" then
         prepend(declaration .. "; do local ty, floor = type, math.floor; " .. alias .. " = function(v) " ..
            'return ty(v) == "number" and v >= -9007199254740992 and v <= 9007199254740992 and v == floor(v) end end')
      else
         local module = get_compat_module()
         prepend(declaration .. " = " .. module .. " and " .. module .. "." .. key .. " or " .. key)
      end
   end
   if n > 1 then
      program.y = 1
   end

   TL_DEBUG = tl_debug
end

local function one_result(node: Node): Node
   local exp = node
   while exp.kind == "op" and exp.op.op == "as" do
      exp = exp.e1
   end
   if exp.tk == "..." or (exp.kind == "op" and exp.op.op == "@funcall") then
      return node_at(node, { kind = "paren", e1 = node })
   end
   return node
end

local function convert_node_to_compat_call(node: Node, key: string, fn_name: string, e1: Node, e2?: Node)
   node.op.op = "@funcall"
   node.op.arity = 2
   node.op.prec = 100
   local binding = node_at(node, { kind = "identifier", tk = key, compat_ref = key })
   if fn_name then
      node.e1 = node_at(node, { kind = "op", op = parser.operator(node, 2, "."), e1 = binding,
                              e2 = node_at(node, { kind = "identifier", tk = fn_name }) })
   else
      node.e1 = binding
   end
   node.e2 = node_at(node, { kind = "expression_list" })
   -- Lua passes every result of the last argument to a called function.
   -- Operators only consume one result from each operand.
   node.e2[1] = e2 and e1 or one_result(e1)
   node.e2[2] = e2 and one_result(e2)
end

local function convert_node_to_compat_mt_call(node: Node, mt_name: string, which_self: integer, e1: Node, e2?: Node)
   node.op.op = "@funcall"
   node.op.arity = 2
   node.op.prec = 100
   node.e1 = node_at(node, { kind = "identifier", tk = "mt", compat_ref = "mt" })
   node.e2 = node_at(node, { kind = "expression_list" })
   node.e2[1] = node_at(node, { kind = "string", tk = "\"" .. mt_name .. "\"" })
   node.e2[2] = node_at(node, { kind = "integer", tk = tostring(which_self) })
   node.e2[3] = e2 and e1 or one_result(e1)
   node.e2[4] = e2 and one_result(e2)
end

local bit_operators: {string:string} = {
   ["&"] = "band",
   ["|"] = "bor",
   ["~"] = "bxor",
   [">>"] = "rshift",
   ["<<"] = "lshift",
}

-- shadow var function
local function shadow_control_var(node: Node, control_var: string)
   if #node.body == 0 then
      return
   end
   local stmt = node_at(node, {
      kind = "local_declaration",
      vars = node_at(node, {
         kind = "variable_list",
         node_at(node, { kind = "variable", is_lvalue = true, tk = control_var }),
      }),
      exps = node_at(node, {
         kind = "expression_list",
         node_at(node, { kind = "variable", tk = control_var }),
      }),
   })
   table.insert(node.body, 1, stmt)
end

local function adjust_code(ast: Node, gen_compat: GenCompat, gen_target: string)
   local visit = false

   local visit_node: Visitor<nil, NodeKind, Node, nil> = {
      cbs = {}
   }

   -- Statements that aren't supported in compat have already had errors raised or are ignored:
   --
   -- 5.1-only: Goto statements (and labels) aren't supported
   --           (This isn't errored, since LuaJIT supports goto, but still reports as 5.1)
   -- 5.1-5.3:  <close> on variables isn't supported
   --
   -- (search for gen_target under teal/check/visitors.tl)

   -- Other items that are done below are:
   --
   -- 5.1-only: Various library functions and math operations are emulated with compat53
   -- 5.1-5.4: Named varargs are emulated with table.pack
   -- 5.4+: For loop control variables have an extra local declaration to allow modification

   -- compat for named varargs
   if gen_target < "5.5" then
      visit = true
      local functionvisit = {
         after = function(_self: nil, node: Node, _children: {nil}): nil
            local last_arg = node.args[#node.args]
            if last_arg and last_arg.tk == "..." and last_arg.name then

               -- named varargs are new in Lua 5.5

               local fnname = node_at(last_arg, {
                  kind = "variable",
                  tk = "pack",
                  compat_ref = "table.pack",
               })

               local stmt = node_at(last_arg, {
                  kind = "local_declaration",
                  vars = node_at(last_arg, {
                     kind = "variable_list",
                     node_at(last_arg, { kind = "variable", is_lvalue = true, tk = last_arg.name.tk }),
                  }),
                  exps = node_at(last_arg, {
                     kind = "expression_list",
                     node_at(last_arg, {
                        kind = "op",
                        op = parser.operator(last_arg, 2, "@funcall"),
                        e1 = fnname,
                        e2 = node_at(last_arg, { kind = "expression_list", node_at(last_arg, { kind = "...", tk = "..." }) }),
                     }),
                  }),
               })
               table.insert(node.body, 1, stmt)
            end
         end
      }
      visit_node.cbs["function"] = functionvisit
      visit_node.cbs["global_function"] = functionvisit
      visit_node.cbs["record_function"] = functionvisit
      visit_node.cbs["local_function"] = functionvisit
   end

   if gen_target == "5.1" or gen_compat ~= "off" then
      visit = true
      visit_node.cbs["op"] = {
         after = function(_: nil, node: Node, _children: {nil}): nil
            if node.op.op == "." and node.op.needs_compat then
               if node.e1.kind == "variable" and node.e2.kind == "identifier" then
                  node.kind = "variable"
                  node.compat_ref = node.e1.tk .. "." .. node.e2.tk
               end
            -- unary '~' only; binary '~' is bxor, handled below
            elseif node.op.op == "~" and node.op.arity == 1 and gen_target == "5.1" then
               if node.op.meta_on_operand then
                  convert_node_to_compat_mt_call(node, unop_to_metamethod[node.op.op], 0, node.e1)
               else
                  convert_node_to_compat_call(node, "bit32", "bnot", node.e1)
               end
            elseif node.op.op == "//" and gen_target == "5.1" then
               if node.op.meta_on_operand then
                  convert_node_to_compat_mt_call(node, "__idiv", node.op.meta_on_operand, node.e1, node.e2)
               else
                  local div: Node = node_at(node, { kind = "op", op = parser.operator(node, 2, "/"), e1 = node.e1, e2 = node.e2 })
                  convert_node_to_compat_call(node, "floor", nil, div)
               end
            elseif bit_operators[node.op.op] and gen_target == "5.1" then
               if node.op.meta_on_operand then
                  convert_node_to_compat_mt_call(node, binop_to_metamethod[node.op.op], node.op.meta_on_operand, node.e1, node.e2)
               else
                  convert_node_to_compat_call(node, "bit32", bit_operators[node.op.op], node.e1, node.e2)
               end
            end
         end
      }
   end

   -- compat for forin control variable modification
   if gen_target == "5.4" or gen_target == "5.5" then
      visit = true
      visit_node.cbs["forin"] = {
         after = function(_: nil, node: Node, _children: {nil}): nil
            if node.forin_modifies_control_var then
               shadow_control_var(node, node.vars[1].tk)
            end
         end,
      }
      visit_node.cbs["fornum"] = {
         after = function(_: nil, node: Node, _children: {nil}): nil
            if node.fornum_modifies_control_var then
               shadow_control_var(node, node.var.tk)
            end
         end,
      }
   end

   if visit then
      traverse_nodes(nil, ast, visit_node, {})
   end

   add_compat_entries(ast, gen_compat)
end

function lua_compat.apply(result: Result)
   if not (result and result.ast) then
      return
   end

   if result.compat_applied then
      return
   end
   result.compat_applied = true

   local gen_compat = result.env.opts.gen_compat or environment.DEFAULT_GEN_COMPAT
   local gen_target = result.env.opts.gen_target or environment.DEFAULT_GEN_TARGET

   adjust_code(result.ast, gen_compat, gen_target)
end

return lua_compat
