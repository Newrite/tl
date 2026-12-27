# Teal on LuaJIT

This example compiles two independent modules. It uses bit masks in one module and dispatches a string/number union in the other. The local variables `math`, `type`, and `bit32` still serve the explicit calls written in the source.

## CLI

Use the `tl` CLI and `tl.lua` from the same checkout. Run the CLI with Lua 5.4, LuaFileSystem and [argparse 0.7.1](https://luarocks.org/modules/mpeterv/argparse/0.7.1-1). The library API can load `tl.lua` directly. These commands start in the checkout and put preparation and execution in separate directories. They use `lua` and `luajit` on PATH and accept an absolute path to the directory containing `argparse.lua`.

~~~powershell
$repo = (Get-Location).Path
$sources = Join-Path $repo 'examples/lua51-compat'
$stage = Join-Path (Get-Location) 'lua51-example-build'
$argparseDirectory = 'C:/path/to/argparse/share/lua/5.4'
New-Item -ItemType Directory -Path "$stage/cli","$stage/run","$stage/embedded" | Out-Null
Copy-Item "$sources/*.tl" "$stage/cli"
foreach ($name in 'LUA_INIT','LUA_INIT_5_1','LUA_INIT_5_4','TL_PATH') {
    Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
}
$env:LUA_PATH = "./?.lua;$repo/?.lua;$argparseDirectory/?.lua"
Push-Location "$stage/cli"
lua "$repo/tl" gen --check --gen-target=5.1 --gen-compat=off flags.tl dispatch.tl
Pop-Location
Copy-Item "$stage/cli/*.lua" "$stage/run"
Copy-Item "$repo/compat/luajit/bit32.lua" "$stage/run"
Push-Location "$stage/run"
$env:LUA_CPATH = './unavailable/?.dll'
$env:LUA_PATH = './?.lua'
luajit "$sources/run.lua" off
luajit -joff "$sources/run.lua" off
Pop-Location
~~~

Both executions print `ready, waiting, fraction, text`. Only the generated modules and `bit32.lua` belong in the application's runtime directory. The runner asserts the compiler is outside its module path.

## Compiler library

The same project can load the compiler directly at preparation time and publish the resulting Lua files. `compile.lua` uses `tl.new_env` and `tl.gen`, checks syntax and type diagnostics before writing products, and keeps dependency lookup in the supplied source directory. Use the same options and effective dependency declarations for each module.

~~~powershell
Push-Location "$stage/embedded"
luajit "$sources/compile.lua" "$repo/tl.lua" "$sources"
Copy-Item "$repo/compat/luajit/bit32.lua" .
luajit "$sources/run.lua" off
Pop-Location
~~~

## Runtime dependencies

| Target 5.1 mode | Compiler-introduced imports | Application provisioning |
|---|---|---|
| `off` | None | Supply a compatible `bit32` table before loading a generated module that uses bit operators, as the runner does. Floor division and integer tests use `math.floor` and `type`. A lowered operator metamethod uses `getmetatable`. |
| `optional` | A protected `require("bit32")` if the table is missing. A protected `require("compat53.module")` on a host below Lua 5.3 when a used standard-library binding requests it. | Expose the bit32 module on the runtime module path or provide the table. Install Compat53 when the program actually requires one of its library functions. |
| `required` | The same dependency paths, with an ordinary `require` that fails at module load when a required provider is absent. | For this example supply `bit32.lua` plus `compat53/module.lua` and `compat53/file_mt.lua` from [lua-compat-5.3 0.14.4](https://github.com/lunarmodules/lua-compat-5.3/tree/v0.14.4). The example's authored use of `assert` selects the optional standard-library compatibility path. |

For the other modes, recompile with `--gen-compat=optional` or `--gen-compat=required`, and pass the same mode to `run.lua`. An embedding may bind generated dependencies at module initialization without granting authored imports. The compiler does not implement application import policy. The generated aliases are per chunk and can change when author identifiers change, so use the options, compiler bytes and emitted product digest to identify a prepared build.

On LuaJIT, `compat/luajit/bit32.lua` provides the six operations needed by the generator. It uses the platform's bundled [Lua BitOp](https://bitop.luajit.org/) and returns unsigned 32-bit results. Negative shifts reverse direction. A shift with absolute displacement at least 32 gives zero. Inputs must be finite integers of magnitude less than 2^51, including shift counts. The module refuses fractions and inputs outside this range. Raw BitOp has different signed results and shift semantics. Use this adapter or a provider with the same contract. The runner checks decisive boundary values. The adapter uses the repository's [MIT license](../../LICENSE). LuaJIT, BitOp, Compat53 and argparse retain their own licenses. They are separate prerequisites.

Ordinary numbers on the demonstrated LuaJIT build are binary64. Floor division applies `floor` after division and rounds toward negative infinity. There is no exact wide-integer guarantee for intermediate values. The consecutive safe-integer range ends at 2^53−1 in magnitude. A 5.1 integer test accepts finite integral numbers within ±2^53, and accepts both `5` and `5.0` on this host. This runtime classification is independent of Teal's static integer and number types. Usual category tests check Lua values, such as a table for an array. A record's explicit discriminant can refine the check. A cast erases without converting the value.

On Lua 5.1, the lowered metamethod path uses the metatable visible to `getmetatable`. A protected metatable is outside that compatibility path. Native Lua 5.3 and 5.4 keep their operators, integer and metamethod semantics. The example uses compatible LuaJIT modules and does not rely on every newer standard-library feature being installed.
