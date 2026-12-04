-- First seeded ruin. Surface simulation is separate from the room graph.
local random=require "visual_core.random"
local M={ value=18, glyphs={"Волна","Кольцо","Клин"} }
local exits={
    entry={hall=true},
    hall={entry=true,west=true,east=true,vault=true},
    west={hall=true}, east={hall=true}, vault={hall=true},
}
function M.new(seed)
    local rng=random.new(seed):fork("exodus.ruin-relays.v1")
    return {room="entry",west_key=rng:integer(1,3),east_key=rng:integer(1,3),
        west=false,east=false,retrieved=false}
end
function M.move(r,to)
    if not exits[r.room][to] then return false,"route" end
    if to=="vault" and not (r.west and r.east) then return false,"sealed" end
    r.room=to
    return true
end
function M.align(r,glyph)
    local room=r.room
    if room~="west" and room~="east" then return false end
    if glyph~=r[room.."_key"] then return false end
    r[room]=true
    return true
end
function M.take(r,w,capacity)
    if r.room~="vault" or not r.west or not r.east or r.retrieved or w.cargo>=capacity then return false end
    r.retrieved=true
    w.cargo,w.value=w.cargo+1,w.value+M.value
    return true
end
function M.capture(r)
    return {west=r.west,east=r.east,retrieved=r.retrieved}
end
function M.restore(r,data)
    if type(data)~="table" or type(data.west)~="boolean" or type(data.east)~="boolean"
        or type(data.retrieved)~="boolean" or (data.retrieved and not (data.west and data.east)) then return false end
    r.west,r.east,r.retrieved=data.west,data.east,data.retrieved
    return true
end
return M
