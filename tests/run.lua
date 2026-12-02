local state = require "core.state"
local clock = require "core.clock"
local profile = require "persistence.profile"
local s = state.new()
assert(not state.transition(s, "EXPEDITION"))
assert(state.transition(s, "SHIP"))
state.pause(s, true)
assert(not state.transition(s, "STAR_MAP"))
state.pause(s, false)
for _, target in ipairs({"STAR_MAP", "LOADING", "EXPEDITION", "EXTRACTION", "SETTLEMENT", "SHIP"}) do
    assert(state.transition(s, target))
end
local c = clock.new()
local ticks = 0
for i = 1, 60 do clock.advance(c, 1/60, function() ticks = ticks + 1 end) end
assert(ticks == 30)
clock.advance(c, 10, function() ticks = ticks + 1 end)
assert(ticks <= 34)
local a, b = profile.new(123), profile.new(123)
b.revision = 2
assert(profile.select(a, b) == b)
assert(profile.select(a, { schema = 0 }) == a)
assert(not profile.valid({ schema = 1, seed = -1 }))
print("EXODUS: Lua regression OK")
