-- Eridan II's buried listening station: a single power circuit, not two relays.
local random=require "visual_core.random"
local M={value=22, pressure_value=30, radius=36, anchor_x=438}
local exits={
    airlock={junction=true},
    junction={airlock=true,console=true,cache=true,pressure=true},
    console={junction=true},
    cache={junction=true}, pressure={junction=true},
}

function M.new(seed,ship_y,pressure_enabled)
    local rng=random.new(seed):fork("exodus.ruin.ice.station.v1")
    return {
        anchor={x=M.anchor_x,y=ship_y}, room="airlock", sign=rng:integer(1,3),
        offset=rng:integer(1,2), left=1, right=1, powered=false, retrieved=false,
        pressure=pressure_enabled and {step=0,taken=false} or nil,
    }
end

function M.targets(station)
    return station.sign, (station.sign - 1 + station.offset) % 3 + 1
end

function M.move(station,room)
    if not exits[station.room][room] then return false,"route" end
    if room=="pressure" and not station.pressure then return false,"route" end
    if (room=="cache" or room=="pressure") and not station.powered then return false,"unpowered" end
    station.room=room
    return true
end

function M.turn(station,side)
    if station.room~="console" or station.powered or (side~="left" and side~="right") then return false end
    station[side]=station[side]%3+1
    return true
end

function M.energize(station)
    if station.room~="console" or station.powered then return false,"console" end
    local left,right=M.targets(station)
    if station.left~=left or station.right~=right then return false,"mismatch" end
    station.powered=true
    return true
end

function M.take(station,world,capacity)
    if station.room~="cache" or not station.powered or station.retrieved then return false,"cache" end
    if world.cargo>=capacity then return false,"capacity" end
    station.retrieved=true
    world.cargo,world.value=world.cargo+1,world.value+M.value
    return true
end

function M.vent(station,index)
    local p=station.pressure
    if station.room~="pressure" or not station.powered or not p or p.step>=3
        or (index~=1 and index~=2 and index~=3) then return false,"valve" end
    local expected=(station.sign-1+p.step*station.offset)%3+1
    if index~=expected then p.step=0; return false,"reset" end
    p.step=p.step+1
    return true
end
function M.take_pressure(station,world,capacity)
    local p=station.pressure
    if station.room~="pressure" or not station.powered or not p or p.step~=3 or p.taken then return false,"vault" end
    if world.cargo>=capacity then return false,"capacity" end
    p.taken=true
    world.cargo,world.value=world.cargo+1,world.value+M.pressure_value
    return true
end
function M.capture(station)
    local p=station.pressure
    return {left=station.left,right=station.right,powered=station.powered,retrieved=station.retrieved,
        pressure=p and {step=p.step,taken=p.taken} or nil}
end

local function valid_dial(n)
    return n==1 or n==2 or n==3
end
function M.restore(station,data)
    if type(data)~="table" or not valid_dial(data.left) or not valid_dial(data.right)
        or type(data.powered)~="boolean" or type(data.retrieved)~="boolean" then return false end
    local left,right=M.targets(station)
    if data.retrieved and not data.powered then return false end
    if data.powered and (data.left~=left or data.right~=right) then return false end
    if (data.pressure~=nil)~=(station.pressure~=nil) then return false end
    if station.pressure then
        local p=data.pressure
        if type(p)~="table" or (p.step~=0 and p.step~=1 and p.step~=2 and p.step~=3)
            or type(p.taken)~="boolean" or (p.taken and p.step~=3) or (p.step>0 and not data.powered) then return false end
        station.pressure.step,station.pressure.taken=p.step,p.taken
    end
    station.left,station.right,station.powered,station.retrieved=data.left,data.right,data.powered,data.retrieved
    return true
end

return M
