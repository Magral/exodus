-- Echo of the Eridan II station. Fixed, visible attack lanes leave room to
-- dodge in the central corridor without running through a shelf or rift.
local random=require "visual_core.random"
local M={hp=84, threshold=42, activate=157, pickup=26, cycle=3.45,
    warning=1.22, recovery=1.58, half_length=68, center_half=22, side_half=16, offset=40}

function M.available(p,planet)
    return p.eridan_signal_done==true and p.eridan_thermal_done==true and p.guardian_core_logged==true
        and planet and planet.id=="1:2" and planet.biome=="frozen"
end

function M.new(seed,ship_y)
    local r=random.new(seed):fork("exodus.ice.echo.v1")
    return {x=r:integer(1025,1039),y=ship_y+r:integer(-5,5),hp=M.hp,age=0,
        kind=2,value=38,story="ice_echo"}
end

function M.phase(g) return g.hp>M.threshold and 1 or 2 end
function M.cue(g)
    if g.hp<=0 then return "clear" end
    if not g.near then return "idle" end
    if g.age<M.warning then return "warn" end
    if g.age<M.recovery then return "pulse" end
    return "open"
end

function M.update(g,p,dt)
    local x,y=math.abs(g.x-p.x),math.abs(g.y-p.y)
    local d=x*x+y*y
    g.near=d<=M.activate^2
    if g.hp<=0 or not g.near then return d,false end
    local next_age=g.age+dt
    local strike=g.age<M.warning and next_age>=M.warning
    g.age=next_age%M.cycle
    local in_lane=M.phase(g)==1 and y<=M.center_half or
        M.phase(g)==2 and math.abs(y-M.offset)<=M.side_half
    return d,strike and in_lane and x<=M.half_length
end

function M.damage(g,amount)
    if M.cue(g)~="open" then return false end
    local floor=g.hp>M.threshold and M.threshold or 0
    g.hp=math.max(floor,g.hp-amount)
    if g.hp==M.threshold and floor==M.threshold then g.age=0 end
    return true
end
return M
