-- Focused check of the new graph, re-entry and one-time archive accounting.
local station=require "world.frozen_station"
local navigation=require "world.sector_navigation"
local expedition=require "world.expedition"

local variants={}
for seed=1,24 do
    local s=station.new(seed,expedition.ship_y)
    local shelves=navigation.ice(seed,expedition.width,expedition.height)
    assert(not navigation.blocked(shelves,s.anchor.x,s.anchor.y,navigation.padding))
    assert(navigation.clear_segment(shelves,expedition.ship_x,expedition.ship_y,s.anchor.x,s.anchor.y))
    local left,right=station.targets(s)
    variants[left..":"..right]=true
    assert(left~=right and not station.move(s,"cache"))
    assert(station.move(s,"junction"))
    assert(not station.move(s,"cache"))
    assert(station.move(s,"console"))
    assert(not station.energize(s))
    for _=1,(left-1) do assert(station.turn(s,"left")) end
    for _=1,(right-1) do assert(station.turn(s,"right")) end
    assert(station.energize(s) and not station.turn(s,"left"))
    assert(station.move(s,"junction") and station.move(s,"cache"))
    local cargo={cargo=3,value=6}
    assert(not station.take(s,cargo,3) and cargo.value==6)
    cargo.cargo=2
    assert(station.take(s,cargo,3) and not station.take(s,cargo,3))
    assert(cargo.cargo==3 and cargo.value==6+station.value)
    assert(station.move(s,"junction") and station.move(s,"airlock"))
    local cold=station.new(seed,expedition.ship_y)
    assert(station.restore(cold,station.capture(s)) and cold.powered and cold.retrieved)
    assert(station.move(cold,"junction") and station.move(cold,"cache"))
    assert(not station.take(cold,{cargo=0,value=0},3))
    assert(not station.restore(cold,{left=left,right=right,powered=false,retrieved=true}))
end
local n=0
for _ in pairs(variants) do n=n+1 end
assert(n>=3)
print("EXODUS: frozen station graph OK (24 seeds)")

-- New fields distinguish a new landing from an old active expedition.
local genesis=require "world.genesis"
local profile=require "persistence.profile"
local checkpoint=require "world.checkpoint"
local pilot=profile.new(4322)
pilot.expeditions=2
local catalog=genesis.catalog(pilot.seed)
local ice=catalog[1].planets[2]
local world=expedition.new(genesis.expedition_seed(pilot.seed,ice,2),ice)
local site=assert(world.frozen_station)
assert(station.move(site,"junction") and station.move(site,"console"))
local left,right=station.targets(site)
for _=2,left do assert(station.turn(site,"left")) end
for _=2,right do assert(station.turn(site,"right")) end
assert(station.energize(site) and station.move(site,"junction") and station.move(site,"cache"))
assert(station.take(site,world,expedition.capacity))
local data=assert(checkpoint.capture(world,2))
local restored=assert(checkpoint.restore(data,pilot,catalog))
assert(restored.frozen_station.retrieved and restored.frozen_station.room=="airlock")
assert(restored.cargo==1 and restored.value==22 and expedition.inventory(restored)[1].kind==6)
data.frozen_station=nil
local old=assert(checkpoint.restore(data,pilot,catalog))
assert(old.frozen_station==nil and old.cargo==0 and old.value==0)
assert(checkpoint.capture(old,2).frozen_station==nil)
restored.outcome="abandoned"
assert(expedition.reward(restored)==0)
restored.outcome="extracted"
assert(expedition.reward(restored)==22)
