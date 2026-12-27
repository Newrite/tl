## Enums

Enums are a restricted type of string value, which represent a common practice
in Lua code: using a limited set of string constants to describe an
enumeration of possible values.

You describe an enum like this:

```lua
local type Direction = enum
   "north"
   "south"
   "east"
   "west"
end
```

or like this:

```lua
local enum Direction
   "north"
   "south"
   "east"
   "west"
end
```

Variables and arguments of this type will only accept values from the declared
list. Enums are freely convertible to strings, but not the other way around.
You can of course promote an arbitrary string to an enum with a cast.

## Qualified members in the Newrite fork

A checked expression can use a member with an exact identifier spelling.
For example, with the declaration above:

```lua
local type Heading = Direction
local facing: Direction = Heading.north
if facing == Direction.north then
   print(facing)
end
```

The checker infers the enum type even without an annotation. A qualified
member is read-only. Use string literals for keywords or names such as
`"due-west"`. Nested declarations also work through a module variable,
for example `api.Direction.north`. Bind the module first. A call or an
indexed expression cannot serve as a static qualifier.

Checked generation emits a string literal, with no lookup or additional
table for the member. Use `tl gen --check` or `tl.gen`. An unchecked
parse tree alone cannot distinguish a type from a shadowing variable.
