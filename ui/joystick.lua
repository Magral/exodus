-- Sampling the stick is independent of the platform input and render adapter.
local M = { radius = 52, dead_zone = 9 }

function M.sample(base_x, base_y, x, y)
    local dx, dy = x-base_x, y-base_y
    local length = math.sqrt(dx*dx+dy*dy)
    if length <= M.dead_zone then return 0, 0, 0, 0 end
    local cap = math.min(length, M.radius)
    local strength = (cap-M.dead_zone)/(M.radius-M.dead_zone)
    return dx/length*strength, dy/length*strength, dx/length*cap, dy/length*cap
end

return M
