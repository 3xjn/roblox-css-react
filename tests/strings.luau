--!optimize 2
--!strict
local Strings = require("../src/Strings")
assert(Strings.lastIndexOf("12.3.4", ".") == 4)
assert(Strings.lastIndexOf("aaaa", "aa", 1) == 1)
assert(Strings.lastIndexOf("😀x", "x") == 2)
assert(Strings.lastIndexOf("😀x", "x", 1) == -1)
assert(Strings.lastIndexOf("abc", "", 0/0) == 3)
assert(Strings.lastIndexOf("abc", "a", -2) == 0)
assert(Strings.lastIndexOf("ab", "c") == -1)
