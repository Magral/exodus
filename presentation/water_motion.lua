-- Decoration only. Coordinates are in the terrain raster, top to bottom.
-- The immutable slots share the simulation clock, so pause freezes the water.
local M={streaks=12,foam=9,mist=6}
local sin,pi=math.sin,math.pi
local function unit(x) return math.max(0,math.min(1,x)) end

function M.slots(basin,seed)
    local result={}
    local offset=(seed%997)/997
    for i=1,M.streaks+M.foam+M.mist do
        local group=i<=M.streaks and "streak" or (i<=M.streaks+M.foam and "foam" or "mist")
        result[i]={
            group=group, phase=(offset+i*.61803398875)%1, rate=.62+(i%7)*.078,
            x=basin.flow, top=basin.lip, bottom=basin.pool,
            lane=((i*5)%13-6)/6, variation=((i*7)%11)/10
        }
    end
    return result
end

function M.sample(slot,time)
    local speed=slot.group=="streak" and 1 or (slot.group=="foam" and .48 or .32)
    local u=(slot.phase+time*slot.rate*speed)%1
    local fade=sin(pi*u)
    local lane,k=slot.lane,slot.variation
    if slot.group=="streak" then
        local y=slot.top+u*(slot.bottom-slot.top)
        return slot.x+lane*(6+4*u)+sin(u*9+k*3)*1.15+u*2,y,
            .7+k*.75,4+u*7,fade*.33
    elseif slot.group=="foam" then
        return slot.x+lane*(8+26*u),slot.bottom+1+u*8+3*k,
            5+u*(7+k*10),1.2+fade,fade*(1-u)*.55
    end
    local rise=u*(9+8*k)
    return slot.x+lane*12+u*14,slot.bottom-rise+4*k,
        9+u*22,3+u*8,unit(fade*.20*(1-u))
end
return M
