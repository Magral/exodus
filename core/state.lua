local M = {}
local edges = {
    BOOT = { SHIP = true },
    SHIP = { STAR_MAP = true, LOADING = true },
    STAR_MAP = { SHIP = true, LOADING = true },
    LOADING = { EXPEDITION = true, SHIP = true },
    EXPEDITION = { EXTRACTION = true, DEATH = true },
    EXTRACTION = { SETTLEMENT = true },
    DEATH = { SETTLEMENT = true },
    SETTLEMENT = { SHIP = true },
}
function M.new()
    return { current = "BOOT", paused = false }
end
function M.transition(s, target)
    if s.paused or not (edges[s.current] and edges[s.current][target]) then
        return false
    end
    s.current = target
    return true
end
function M.pause(s, value)
    s.paused = value == true
end
return M
