local loadout = require "world.loadout"
local M = { schema = 2 }
local LIMIT = 2147483646
local function uint(v)
    return type(v) == "number" and v >= 0 and v <= LIMIT and v % 1 == 0
end
function M.new(seed)
    assert(uint(seed))
    return { schema = M.schema, seed = seed, credits = 0, revision = 0, expeditions = 0 }
end
function M.valid(p)
    return type(p) == "table" and p.schema == M.schema
        and uint(p.seed) and uint(p.credits) and uint(p.revision) and uint(p.expeditions)
end
function M.copy(p)
    return { schema = p.schema, seed = p.seed, credits = p.credits, archives = uint(p.archives) and p.archives or 0,
        revision = p.revision, expeditions = p.expeditions, module = loadout.id(p.module),
        active = type(p.active)=="string" and #p.active<=8192 and p.active or nil }
end
function M.migrate(p)
    if M.valid(p) then return p end
    if type(p) == "table" and p.schema == 1 and uint(p.seed)
        and uint(p.credits) and uint(p.revision) then
        return { schema = 2, seed = p.seed, credits = p.credits,
            revision = p.revision, expeditions = 0 }
    end
end
function M.select(a, b)
    a, b = M.migrate(a), M.migrate(b)
    if a and b then return a.revision >= b.revision and a or b end
    return a or b
end
return M
