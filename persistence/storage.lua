local profile = require "persistence.profile"
local M = {}
local function path(slot)
    return sys.get_save_file("exodus", "profile_" .. slot)
end
local function read(slot)
    local ok, value = pcall(sys.load, path(slot))
    return ok and value or nil
end
function M.load()
    return profile.select(read("a"), read("b"))
end
function M.save(p)
    if not profile.valid(p) or p.revision >= 2147483646 then return false end
    local next_p = profile.copy(p)
    next_p.revision = p.revision + 1
    local slot = next_p.revision % 2 == 0 and "a" or "b"
    local ok, saved = pcall(sys.save, path(slot), next_p)
    if not ok or not saved then return false end
    local check = read(slot)
    if not profile.valid(check) or check.revision ~= next_p.revision
        or check.seed ~= next_p.seed or check.credits ~= next_p.credits
        or check.expeditions ~= next_p.expeditions or check.module ~= next_p.module
        or check.active ~= next_p.active then return false end
    p.revision = next_p.revision
    return true
end
return M
