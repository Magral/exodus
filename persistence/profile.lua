local M = { schema = 1 }
local function uint(v)
    return type(v) == "number" and v >= 0 and v <= 2147483646 and v % 1 == 0
end
function M.new(seed)
    assert(uint(seed))
    return { schema = M.schema, seed = seed, credits = 0, revision = 0 }
end
function M.valid(p)
    return type(p) == "table" and p.schema == M.schema
        and uint(p.seed) and uint(p.credits) and uint(p.revision)
end
function M.select(a, b)
    if M.valid(a) and M.valid(b) then
        return a.revision >= b.revision and a or b
    end
    if M.valid(a) then return a end
    if M.valid(b) then return b end
end
return M
