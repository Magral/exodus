-- Targeted EX-08/13 sweep; no rendering, combat claims, or game-state edits.
local E=require "world.expedition"
local G=require "world.genesis"
local N=require "world.sector_navigation"
local S=require "presentation.surface"

local function clear_with_padding(shelves,ax,ay,bx,by)
    local dx,dy=bx-ax,by-ay
    local len=dx*dx+dy*dy
    for _,s in ipairs(shelves) do
        local t=len>0 and math.max(0,math.min(1,((s.x-ax)*dx+(s.y-ay)*dy)/len)) or 0
        local x,y=ax+t*dx-s.x,ay+t*dy-s.y
        if x*x+y*y<(s.r+N.padding)^2 then return false end
    end
    return true
end
local known={}

for i=1,1000 do
    local pilot=i*104729
    local planets=G.catalog(pilot)[1].planets
    local forest,ice=planets[4],planets[2]
    local seed=G.expedition_seed(pilot,forest,i%7+1)
    local f=E.new(seed,forest,nil,false,false,false,i%2==0)
    local ax,ay,bx,by,compact=S.landmark_positions(f)
    assert(ax and ay and ax>35 and ax<S.width-35 and ay>35 and ay<S.height-12,
        "missing forest entrance on seed "..seed)
    assert(bx and by,"missing basin")
    if seed==204487820 then known.forest=true end
    if compact then
        local x,y=ax*2,(S.height-ay)*2
        for _,r in ipairs(f.resources) do
            assert((r.x-x)^2+(r.y-y)^2>=29^2,"compact entrance covers a pickup")
        end
    end

    local ice_seed=G.expedition_seed(pilot,ice,i%7+1)
    local w=E.new(ice_seed,ice,nil,false,true,false,false,false,false,false,true,true)
    for _,target in ipairs({w.resources[1],w.frozen_station.anchor,w.beacon,w.anomaly,w.echo}) do
        assert(clear_with_padding(w.ice_shelves,w.ship.x,w.ship.y,target.x,w.ship.y)
            and clear_with_padding(w.ice_shelves,target.x,w.ship.y,target.x,target.y),
            "ice route traverses a shelf on seed "..ice_seed)
    end
end

assert(known.forest,"missing previous failure from sweep")
print("EXODUS: 1000 forest entrances and 1000 ice placement routes checked")
