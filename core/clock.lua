local M = {}
function M.new()
    return { accumulator = 0, tick = 0 }
end
function M.advance(c, dt, step)
    local fixed = 1 / 30
    c.accumulator = c.accumulator + math.min(math.max(dt, 0), 0.15)
    local n = 0
    while c.accumulator >= fixed and n < 4 do
        c.accumulator = c.accumulator - fixed
        c.tick = c.tick + 1
        step(fixed, c.tick)
        n = n + 1
    end
    if n == 4 then c.accumulator = c.accumulator % fixed end
    return c.accumulator / fixed
end
return M
