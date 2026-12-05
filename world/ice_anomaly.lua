-- Optional fictional encounter. Time and the ordinary cargo taken flag are
-- sufficient to restore its phase and reward; no extra mutable timers.
local M={planet="1:2", cycle=5, warning=1.35, recovery=2.05, radius=65, pickup=24}
local random=require "visual_core.random"

function M.new(seed,ship_y)
    local rng=random.new(seed):fork("exodus.ice.anomaly.v1")
    return {x=rng:integer(845,905),y=ship_y+rng:integer(-24,24),
        kind=2,value=28,story="ice_anomaly"}
end

function M.phase(time)
    local age=time%M.cycle
    if age<M.warning then return "warn",age end
    if age<M.recovery then return "burst",age end
    return "recover",age
end

function M.crossed_pulse(before,after)
    return math.floor((before-M.warning)/M.cycle)<math.floor((after-M.warning)/M.cycle)
end
return M
