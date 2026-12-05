-- Optional ancient machine in a fictional forest sector. Its shield drops
-- between two clearly marked pulses. All state is local to the expedition.
local random=require "visual_core.random"
local M={hp=96, threshold=48, activate=190, pickup=26, cycle=3.6,
    warning=1.2, recovery=1.55, inner=57, outer=94}

function M.available(p,planet)
    return p.eridan_signal_done==true and p.eridan_thermal_done==true and planet and planet.starter==true
end

function M.new(seed,ship_y)
    local r=random.new(seed):fork("exodus.forest.guardian.v1")
    return {x=r:integer(791,828), y=ship_y+r:integer(-14,14), hp=M.hp, age=0,
        kind=3, value=32, story="guardian_core"}
end

function M.phase(g)
    return g.hp>M.threshold and 1 or 2
end

function M.cue(g)
    if g.hp<=0 then return "clear" end
    if not g.near then return "idle" end
    if g.age<M.warning then return "warn" end
    if g.age<M.recovery then return "pulse" end
    return "open"
end

function M.update(g,p,dt)
    local x,y=g.x-p.x,g.y-p.y
    local d=x*x+y*y
    g.near=d<=M.activate^2
    if g.hp<=0 or not g.near then return d,false end
    local age=g.age+dt
    local strikes=g.age<M.warning and age>=M.warning
    g.age=age%M.cycle
    local danger=M.phase(g)==1 and d<=M.inner^2 or
        M.phase(g)==2 and d>=M.inner^2 and d<=M.outer^2
    return d,strikes and danger
end

function M.damage(g,amount)
    if M.cue(g)~="open" then return false end
    local floor=g.hp>M.threshold and M.threshold or 0
    g.hp=math.max(floor,g.hp-amount)
    if g.hp==M.threshold and floor==M.threshold then g.age=0 end
    return true
end
return M
