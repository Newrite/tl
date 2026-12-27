local tl = require("teal.api.v2")
local util = require("spec.util")

describe("tl.generate", function()
   it("supports runtime primitive type tests on a parse-only AST", function()
      local source = [[
         return function(value: any)
            return value is integer, value is nil, value is number, value is string
         end
      ]]
      local output = [[
         return function(value)
            return math.type(value) == "integer", value == nil, type(value) == "number", type(value) == "string"
         end
      ]]
      local ast, errors = tl.parse(source, "parse-only.tl")
      assert.same({}, errors)
      for _, target in ipairs({ "5.1", "5.3", "5.4" }) do
         util.assert_line_by_line(output, assert(tl.generate(ast, target)))
      end
   end)
end)

describe("tl.gen", function()
   it("checks each anonymous input even when reusing the environment", function()
      local env = assert(tl.new_env())
      local first = assert(tl.gen("return 1", env))
      local second = assert(tl.gen("return 2", env))
      assert.equal(1, assert((loadstring or load)(first))())
      assert.equal(2, assert((loadstring or load)(second))())

      local bad = tl.check_string("local =", env)
      assert.is_true(#bad.syntax_errors > 0)
      local good = tl.check_string("return 3", env)
      assert.same({}, good.syntax_errors)
      assert.same({}, good.type_errors)
      local entries = 0
      for _, filename in ipairs(env.loaded_order) do
         if filename == good.filename then entries = entries + 1 end
      end
      assert.equal(1, entries)
      assert.equal(good, env.loaded[good.filename])
   end)

   it("can deal with semicolons to address grammar ambiguity", function()
      local input = [[
         local function f<A>(g: A): A return g end
         local function g<A>(h: A): A return h end
         local h = {}
         local i = 1
         local a = f(g);
         (h)[i] = 1
      ]]

      local expected_output = [[
         local function f(g) return g end
         local function g(h) return h end
         local h = {}
         local i = 1
         local a = f(g);
         (h)[i] = 1
      ]]

      local output = tl.gen(input)
      util.assert_line_by_line(expected_output, output)
   end)

   it("deals with complex if statements in a single line", function()
      local input = [[
         local x = 0; if x then print("hi") elseif x < 2 then print("wat") else print("hello") end if x < 1 then x = 2 end print("hello")
      ]]

      local expected_output = [[
         local x = 0; if x then print("hi") elseif x < 2 then print("wat") else print("hello") end; if x < 1 then x = 2 end; print("hello")
      ]]

      local output = tl.gen(input)
      util.assert_line_by_line(expected_output, output)
   end)

   it("can process tl strings", function()
      local input = [[
         local movie:string = "Star Wars: Episode"
         local episode: number = 4
      ]]

      local expected_output = [[
         local movie = "Star Wars: Episode"
         local episode = 4
      ]]

      local output = tl.gen(input)
      util.assert_line_by_line(expected_output, output)
   end)

   it("returns result on type errors", function()
      local input = [[
         local movie:string = 1
      ]]

      local output, result = tl.gen(input)

      assert.equal('local movie = 1', output)
      assert.match("expected string", result.type_errors[1].msg, 1, true)
   end)

   it("can skip compat53 output given an env", function()
      local input = [[
         print(math.floor(2))
      ]]

      local env = tl.new_env({ defaults = { feat_lax = true, gen_compat = "off" } })
      local output, result = tl.gen(input, env)

      assert.equal('print(math.floor(2))', output)
   end)

   it("preserves initial newlines #226", function()
      local input = [[




print(math.floor(2))]]

      local env = tl.new_env({ defaults = { feat_lax = true, gen_compat = "off" } })
      local output, result = tl.gen(input, env)

      assert.equal(input, output)
   end)

   it("does not crash on inference errors due to a lack of a filename", function()
      local input = [[
          local type Point = record
             x: number
             y: number
          end

          function Point.new(p: string|Point)
             print("hello")
             if p is Point then
                print("hello")
             else
                print(p.x)
             end
          end
      ]]

      local output, result = tl.gen(input)

      assert.match("inferred at <input>.tl:", result.type_errors[1].msg, 1, true)
   end)

   it("returns error on syntax errors", function()
      local input = [[
         local movie:string =
      ]]

      local output, result = tl.gen(input)

      assert.is_nil(output)
      assert.same({}, result.type_errors)
      assert.is_not_nil(result.syntax_errors)
   end)
end)
