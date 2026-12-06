-- First seeded ruin. Surface simulation is separate from the room graph.
local random=require "visual_core.random"
local M={ value=18, chart_value=26, glyphs={"Волна","Кольцо","Клин"} }
local exits={
    entry={hall=true},
    hall={entry=true,west=true,east=true,vault=true,observatory=true},
    west={hall=true}, east={hall=true}, vault={hall=true}, observatory={hall=true},
}
function M.new(seed)
    local rng=random.new(seed):fork("exodus.ruin-relays.v1")
    return {room="entry",west_key=rng:integer(1,3),east_key=rng:integer(1,3),
        west=false,east=false,retrieved=false}
end
-- Only new, eligible forest expeditions get this optional branch. Its
-- independent RNG stream never changes the two older relay signs.
function M.enable_observatory(r,seed)
    if r.observatory then return end
    local rng=random.new(seed):fork("exodus.ruin-observatory.v1")
    local target={rng:integer(1,3),rng:integer(1,3),rng:integer(1,3)}
    local turns=(target[1]>1 and 1 or 0)+(target[2]>1 and 1 or 0)+(target[3]>1 and 1 or 0)
    for i=3,1,-1 do
        if turns>=2 then break end
        if target[i]==1 then target[i],turns=2,turns+1 end
    end
    r.observatory={target=target,rings={1,1,1},taken=false}
end
function M.chart_aligned(o)
    return o.rings[1]==o.target[1] and o.rings[2]==o.target[2] and o.rings[3]==o.target[3]
end
function M.turn_ring(r,index)
    local o=r.observatory
    if r.room~="observatory" or not o or o.taken or (index~=1 and index~=2 and index~=3) then return false end
    o.rings[index]=o.rings[index]%3+1
    return true
end
function M.take_chart(r,w,capacity)
    local o=r.observatory
    if r.room~="observatory" or not r.west or not r.east or not o or o.taken
        or not M.chart_aligned(o) or w.cargo>=capacity then return false end
    o.taken=true
    w.cargo,w.value=w.cargo+1,w.value+M.chart_value
    return true
end
function M.move(r,to)
    if not exits[r.room][to] then return false,"route" end
    if (to=="vault" or to=="observatory") and not (r.west and r.east) then return false,"sealed" end
    if to=="observatory" and not r.observatory then return false,"route" end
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
    local data={west=r.west,east=r.east,retrieved=r.retrieved}
    local o=r.observatory
    if o then data.observatory={rings={o.rings[1],o.rings[2],o.rings[3]},taken=o.taken} end
    return data
end
function M.restore(r,data)
    if type(data)~="table" or type(data.west)~="boolean" or type(data.east)~="boolean"
        or type(data.retrieved)~="boolean" or (data.retrieved and not (data.west and data.east)) then return false end
    local chart=data.observatory
    if chart~=nil then
        local o=r.observatory
        if not o or type(chart)~="table" or type(chart.rings)~="table" or #chart.rings~=3
            or type(chart.taken)~="boolean" then return false end
        local changed=false
        for i=1,3 do
            local ring=chart.rings[i]
            if ring~=1 and ring~=2 and ring~=3 then return false end
            if chart.taken and ring~=o.target[i] then return false end
            changed=changed or ring~=1
        end
        if (changed or chart.taken) and not (data.west and data.east) then return false end
        o.rings,o.taken={chart.rings[1],chart.rings[2],chart.rings[3]},chart.taken
    elseif r.observatory then return false end
    r.west,r.east,r.retrieved=data.west,data.east,data.retrieved
    return true
end
return M
