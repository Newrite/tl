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

## Extending a string enum (Newrite)

Use `is` in an enum declaration to add alternatives to an existing vocabulary.

```lua
local enum Refusal
   "busy"
   "unavailable"
end

local enum PurchaseFailure is Refusal
   "missing_receipt"
end

local function report(reason: Refusal): PurchaseFailure
   return reason
end

local failure: PurchaseFailure = report(Refusal.busy)
assert(failure == PurchaseFailure.busy)
```

A base value fits the wider type. A variable of the wider type cannot be
assigned back to the base. Two independent declarations stay distinct even
if their strings are identical. Use the same type or a type alias when the
whole vocabulary is identical.

Bases may be qualified names or aliases. Separate multiple bases with commas,
as in `enum Outcome is api.Refusal, LocalFailure`. Declare bases first.
A common ancestor reached by two paths contributes a member once. Redeclaring
an inherited code or inheriting it from two independent declarations is an
error. A `<total>` map keyed by the wider type must cover inherited values too.

Extensions add no runtime conversion. A Lua string from an untyped caller
still needs validation. An expression such as `value is Refusal` checks the
string representation only.
