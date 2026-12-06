local state = require "core.state"
local clock = require "core.clock"
local profile = require "persistence.profile"
local s = state.new()
assert(not state.transition(s, "EXPEDITION"))
assert(state.transition(s, "SHIP"))
state.pause(s, true)
assert(not state.transition(s, "STAR_MAP"))
state.pause(s, false)
for _, target in ipairs({"STAR_MAP", "LOADING", "EXPEDITION", "EXTRACTION", "SETTLEMENT", "SHIP"}) do
    assert(state.transition(s, target))
end
local c = clock.new()
local ticks = 0
for i = 1, 60 do clock.advance(c, 1/60, function() ticks = ticks + 1 end) end
assert(ticks == 30)
clock.advance(c, 10, function() ticks = ticks + 1 end)
assert(ticks <= 34)
local a, b = profile.new(123), profile.new(123)
b.revision = 2
assert(profile.select(a, b) == b)
assert(profile.select(a, { schema = 0 }) == a)
assert(not profile.valid({ schema = 1, seed = -1 }))
local e=require "world.expedition"
local p=assert(profile.migrate({schema=1,seed=12,credits=3,revision=9}))
assert(p.schema==2 and p.expeditions==0 and p.credits==3)
for seed=1,40 do
    local a,b=e.new(seed),e.new(seed)
    assert(a.resources[4].x==b.resources[4].x and a.enemies[3].hp==b.enemies[3].hp)
    e.target(a,245,255)
    for i=1,90 do e.step(a,1/30) end
    assert(a.cargo>=1 and not a.outcome)
    e.target(a,e.ship_x,e.ship_y)
    for i=1,150 do e.step(a,1/30) end
    assert(a.outcome=="extracted" and e.reward(a)>0)
end
local w=e.new(21)
local enemy=w.enemies[1]
enemy.x,enemy.y=w.player.x+80,w.player.y
for i=1,60 do e.step(w,1/30) end
assert(enemy.hp==0)
w.player.hp=0; e.step(w,1/30)
assert(w.outcome=="dead" and e.reward(w)==0)
local function encounter(seed)
    local world=e.new(seed)
    local guard=world.enemies[2]
    world.enemies={guard}
    world.player.x,world.player.y=guard.x-20,guard.y
    world.player.cooldown=2
    return world,guard
end
local guarded,guard=encounter(21)
assert(guard.family=="sentinel")
e.step(guarded,1/30)
assert(guard.windup and guarded.player.shield==e.max_shield and e.threatens_player(guarded,guard))
for _=1,20 do e.step(guarded,1/30) end
assert(guarded.player.shield<e.max_shield and not guard.exposed)
local dodged,other=encounter(21)
e.step(dodged,1/30)
e.drive(dodged,-1,0)
for _=1,52 do e.step(dodged,1/30) end
assert(dodged.player.shield==e.max_shield and not other.active)
local countered,open_guard=encounter(21)
e.step(countered,1/30)
countered.player.x=open_guard.x-65
assert(not e.threatens_player(countered,open_guard))
for _=1,20 do e.step(countered,1/30) end
assert(open_guard.exposed and open_guard.recovery>0 and countered.player.shield==e.max_shield)
countered.player.cooldown=0
local old_hp=open_guard.hp
e.step(countered,1/30)
assert(old_hp-open_guard.hp==18 and not open_guard.exposed and countered.shot.counter)
for _=1,5 do e.step(countered,1/30) end
assert(not countered.shot)
local function module_encounter(id,shelves,exposed,moving)
    local world=e.new(21,nil,id)
    world.player.x,world.player.y=390,255
    world.ice_shelves=shelves
    local primary,secondary,passive=world.enemies[1],world.enemies[2],world.enemies[3]
    primary.x,primary.y,primary.home=440,255,{x=440,y=255}
    secondary.x,secondary.y,secondary.home=490,255,{x=490,y=255}
    passive.x,passive.y,passive.home,passive.family=445,266,{x=445,y=266},"drifter"
    world.enemies={primary,secondary,passive}
    if exposed then primary.exposed,primary.recovery=true,.5 end
    local before1,before2,before3=primary.hp,secondary.hp,passive.hp
    if moving then e.target(world,410,255) end
    e.step(world,1/30)
    assert(world.shot and passive.hp==before3)
    return before1-primary.hp,before2-secondary.hp,world.shot.jump,world.shot.focused
end
local impact,spread=module_encounter(nil)
assert(impact==12 and spread==0)
local jump
impact,spread,jump=module_encounter("arc")
assert(impact==10 and spread==7 and jump)
impact,spread,jump=module_encounter("arc",{{x=465,y=255,r=15}})
assert(impact==10 and spread==0 and not jump)
assert(profile.copy(p).module=="pulse")
local changed=profile.copy(p)
changed.module="arc"
assert(profile.copy(changed).module=="arc" and profile.copy(changed).credits==p.credits)
impact,spread=module_encounter("resonator")
assert(impact==8 and spread==0)
impact,spread=module_encounter("resonator",nil,true)
assert(impact==23 and spread==0)
do
    local pilot=profile.new(22)
    assert(not profile.equip(pilot,"ring"))
    pilot.eridan_signal_done=true
    assert(not profile.equip(pilot,"ring"))
    pilot.eridan_thermal_done=true
    local owner=assert(profile.equip(pilot,"ring"))
    assert(profile.equipped(owner)=="ring" and owner.credits==0)
    local refactor=profile.copy(owner)
    refactor.eridan_signal_done=false
    assert(profile.equipped(refactor)=="pulse")
    local w=e.new(21,nil,"ring")
    local p=w.player
    p.x,p.y=390,255
    local function foe(x,y,family)
        return {x=x,y=y,hp=30,speed=0,cooldown=1,active=true,family=family,home={x=x,y=y}}
    end
    local nearest,second,third,fourth,covered,passive=foe(435,255),foe(442,285),foe(337,255),foe(456,260),
        foe(390,191),foe(415,265,"drifter")
    w.enemies={fourth,third,covered,passive,second,nearest}
    w.ice_shelves={{x=390,y=221,r=8}}
    e.step(w,1/30)
    assert(nearest.hp==20 and second.hp==22 and third.hp==22)
    assert(fourth.hp==30 and covered.hp==30 and passive.hp==30)
    assert(#w.shot.ring==2 and p.cooldown==.66)
    e.step(w,1/30)
    assert(nearest.hp==20 and second.hp==22 and third.hp==22)
end
do
    local genesis=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(62)
    pilot.eridan_signal_done,pilot.eridan_thermal_done=true,true
    assert(not profile.equip(pilot,"chill"))
    pilot.guardian_core_logged,pilot.expeditions=true,1
    pilot=assert(profile.equip(pilot,"chill"))
    assert(pilot.module=="chill" and pilot.credits==0)
    local catalog=genesis.catalog(pilot.seed)
    local forest=catalog[1].planets[4]
    local seed=genesis.expedition_seed(pilot.seed,forest,pilot.expeditions)
    local w=e.new(seed,forest,"chill")
    local target=w.enemies[1]
    w.player.x,w.player.y=390,255
    target.x,target.y,target.home=482,255,{x=482,y=255}
    local before=target.hp
    e.step(w,1/30)
    assert(w.shot.chilled and target.chill and target.hp==before-8)
    local saved=assert(checkpoint.capture(w,pilot.expeditions))
    local cold=assert(checkpoint.restore(saved,pilot,catalog))
    local resumed=cold.enemies[1]
    assert(resumed.chill==target.chill)
    local fast=assert(checkpoint.restore(saved,pilot,catalog))
    fast.enemies[1].chill=nil
    e.step(cold,1/30); e.step(fast,1/30)
    assert(resumed.x>fast.enemies[1].x,"chilled enemy must move more slowly")
    for i=1,20 do e.step(cold,1/30) end
    assert(not resumed.chill and cold.player.cooldown>0)
    saved.enemies[1][9]=1
    assert(not checkpoint.restore(saved,pilot,catalog))
end
do
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(62)
    local catalog=g.catalog(pilot.seed)
    local forest=catalog[1].planets[4]
    assert(not profile.select_clamp(pilot,true))
    pilot.archives,pilot.credits,pilot.expeditions=1,30,1
    assert(not profile.select_clamp(pilot,true))
    local loot={outcome="dead",resources={{kind=2,taken=true},{kind=2,taken=true,story="beacon"},{kind=2,taken=false}}}
    assert(profile.bank_parts(pilot,loot)==0 and not pilot.parts)
    loot.outcome="extracted"
    assert(profile.bank_parts(pilot,loot)==1 and pilot.parts==1)
    local selected,built=profile.select_clamp(pilot,true)
    assert(built and profile.clamp_installed(selected) and pilot.parts==1 and pilot.credits==30)
    assert(selected.parts==0 and selected.credits==12)
    local seed=g.expedition_seed(selected.seed,forest,selected.expeditions)
    local w=e.new(seed,forest,nil,false,false,false,false,false,false,true)
    assert(w.capacity==7 and math.abs(w.extract_time-1.08)<1e-8)
    local data=assert(checkpoint.capture(w,selected.expeditions))
    assert(checkpoint.restore(data,selected,catalog).capacity==7)
    assert(not checkpoint.restore(data,pilot,catalog))
    selected.active="running"
    assert(not profile.select_clamp(selected,false))
    selected.active=nil
    local removed=assert(profile.select_clamp(selected,false))
    assert(not profile.clamp_installed(removed))
    local again,paid=profile.select_clamp(removed,true)
    assert(profile.clamp_installed(again) and not paid and again.credits==12 and again.parts==0)
end
local steady
impact,spread,jump,steady=module_encounter("focus")
assert(impact==17 and spread==0 and not jump and steady)
impact,spread,jump,steady=module_encounter("focus",nil,nil,true)
assert(impact==7 and spread==0 and not jump and not steady)
do
    local newcomer=profile.new(22)
    local failed,why=profile.equip(newcomer,"focus")
    assert(not failed and why=="contract")
    newcomer.module="focus"
    assert(profile.equipped(newcomer)=="pulse")
    newcomer.eridan_signal_done=true
    local reward,charged=profile.equip(newcomer,"focus")
    assert(not charged and reward.credits==0 and profile.copy(reward).module=="focus")
end
do
    local low=profile.new(22)
    low.credits=17
    local invalid,why=profile.equip(low,"resonator")
    assert(not invalid and why=="credits" and low.credits==17 and not low.resonator_owned)
    assert(not profile.equip(low,"unrecognized"))
    low.credits=24
    local bought,charged=profile.equip(low,"resonator")
    assert(charged and bought.credits==6 and bought.resonator_owned and profile.equipped(bought)=="resonator")
    assert(low.credits==24 and not low.resonator_owned)
    local fallback=assert(profile.equip(bought,"pulse"))
    local selected,charged_again=profile.equip(fallback,"resonator")
    assert(not charged_again and selected.credits==6 and profile.equipped(selected)=="resonator")
    low.module="resonator"
    assert(profile.equipped(low)=="pulse" and profile.copy(low).module=="pulse")
end
local stick=require "ui.joystick"
local x,y,dx,dy=stick.sample(100,200,105,205)
assert(x==0 and y==0 and dx==0 and dy==0)
x,y,dx,dy=stick.sample(100,200,200,300)
assert(math.abs(x*x+y*y-1)<1e-8)
assert(math.abs(dx*dx+dy*dy-stick.radius^2)<1e-8)
x,y=stick.sample(100,200,130,200)
assert(x>0 and x<1 and y==0)
local driven=e.new(21)
e.drive(driven,x,y)
e.step(driven,1/30)
assert(driven.player.x>e.ship_x and driven.player.x<e.ship_x+148/30)
local stopped=driven.player.x
e.stop(driven); e.step(driven,1/30)
assert(driven.player.x==stopped)
e.drive(driven,-1,0)
for i=1,30 do e.step(driven,1/30) end
assert(driven.player.x==20)
local viewport=require "presentation.viewport"
local field_w,field_h=viewport.aperture(e.width,e.height,viewport.safe_width(1280,720))
local wide_w,wide_h=viewport.aperture(e.width,e.height,viewport.safe_width(1600,720))
assert(field_w>e.width and field_h>e.height and wide_w>field_w and wide_h==field_h)
local h_w,h_h=field_w/(2*viewport.zoom),field_h/(2*viewport.zoom)
local cx,cy=viewport.follow(nil,nil,0,0,e.width,e.height,0,field_w,field_h)
for i=0,20 do
    local x,y=viewport.target(e.width*i/20,e.height*(20-i)/20,e.width,e.height,field_w,field_h)
    assert(x>=h_w and x<=e.width-h_w and y>=h_h and y<=e.height-h_h)
end
local same_x,same_y=viewport.follow(cx,cy,e.width,e.height,e.width,e.height,0,field_w,field_h)
assert(cx==same_x and cy==same_y)
local next_x=viewport.follow(cx,cy,e.width,e.height,e.width,e.height,1/60,field_w,field_h)
assert(next_x>cx and next_x<e.width-h_w)
local wide_x=viewport.follow(cx,cy,0,0,e.width,e.height,0,wide_w,wide_h)
assert(wide_x==wide_w/(2*viewport.zoom))
local genesis=require "world.genesis"
local a,b=genesis.catalog(4322),genesis.catalog(4322)
assert(#a==3 and #a[1].planets==4)
for i,system in ipairs(a) do
    for j,item in ipairs(system.planets) do
        assert(item.seed==b[i].planets[j].seed and item.biome==b[i].planets[j].biome)
        assert(item.landable==(i==1 and (j==2 or j==4)))
    end
end
assert(genesis.expedition_seed(4322,a[1].planets[4],1)==75556465)
local ice=a[1].planets[2]
assert(ice.biome=="frozen" and not ice.starter)
local snow=require "presentation.spindrift"
local wind=snow.new(123,ice,e.width,e.height)
local same=snow.new(123,ice,e.width,e.height)
local gust=snow.gust(wind,0)
assert(#wind.bands==12 and gust==snow.gust(same,0))
local x,y,width,height,opacity=snow.position(wind,wind.bands[1],0,gust)
assert(x==snow.position(same,same.bands[1],0,gust) and x~=snow.position(wind,wind.bands[1],1,gust))
assert(y>0 and width>0 and height>0 and opacity>0 and opacity<=.26)

local seed=genesis.expedition_seed(4322,ice,1)
assert(seed~=75556465 and seed==genesis.expedition_seed(4322,b[1].planets[2],1))
local cold=e.new(seed,ice)
assert(cold.speed>=148*.90 and cold.speed<=148*1.14 and cold.extract_time>e.extract_seconds)
assert(e.new(75556465,a[1].planets[4]).speed==148)
e.target(cold,245,255)
for i=1,90 do e.step(cold,1/30) end
assert(cold.cargo==1)
e.target(cold,e.ship_x,e.ship_y)
for i=1,150 do e.step(cold,1/30) end
assert(cold.outcome=="extracted" and e.reward(cold)==8)
local release_check=require "core.release_check"
local function reported(code, item)
    local result, version, requests
    requests=0
    release_check.check("Magral","exodus","1.9.9",function(url,method,receive,_,body,options)
        requests=requests+1
        assert(url=="https://api.github.com/repos/Magral/exodus/releases/latest" and method=="GET")
        assert(body==nil and options.path==nil and options.timeout>0)
        receive(nil,nil,{status=code,response="test"})
    end,function() return item end,function(status,latest) result,version=status,latest end)
    assert(requests==1)
    return result,version
end
local status,version=reported(200,{draft=false,prerelease=false,tag_name="v1.10.0",
    assets={{browser_download_url="unused"}}})
assert(status=="available" and version=="1.10.0")
assert(reported(200,{draft=false,prerelease=false,tag_name="v1.9.9"})=="current")
assert(reported(200,{draft=false,prerelease=true,tag_name="v2.0.0-rc.1"})=="invalid")
assert(reported(404)=="unpublished" and reported(0)=="network")
local exp=require "world.expedition"
local nav=require "world.sector_navigation"
local ice={biome="frozen",gravity=.75,pressure=.23}
assert(exp.new(7).ice_shelves==nil)
for _,seed in ipairs({1,7,1636322549}) do
    local w=exp.new(seed,ice)
    assert(#w.ice_shelves==10)
    for i=1,3 do assert(w.resources[i].vein and w.resources[i].kind==1) end
    assert(w.resources[1].value==8 and w.resources[2].value>=10 and w.resources[2].value<=14)
    assert(exp.new(seed,ice).resources[2].vein==w.resources[2].vein)
    for _,r in ipairs(w.resources) do assert(not nav.blocked(w.ice_shelves,r.x,r.y,nav.padding)) end
    for _,enemy in ipairs(w.enemies) do assert(not nav.blocked(w.ice_shelves,enemy.x,enemy.y,nav.padding)) end
    for x=100,1100 do assert(not nav.blocked(w.ice_shelves,x,255,24)) end
    exp.target(w,245,255)
    for _=1,70 do exp.step(w,1/30) end
    assert(w.cargo==1)
    exp.target(w,110,255)
    for _=1,120 do exp.step(w,1/30) end
    assert(w.outcome=="extracted" and exp.reward(w)==8)
end
local beacon_run=exp.new(1636322549,ice)
local point=beacon_run.beacon
assert(point.value==14 and not exp.new(7).beacon)
assert(exp.new(1636322549,ice).beacon.x==point.x)
for y=math.min(point.y,255),math.max(point.y,255) do
    assert(not nav.blocked(beacon_run.ice_shelves,point.x,y,nav.padding))
end
local function walk(x,y)
    exp.target(beacon_run,x,y)
    for _=1,170 do exp.step(beacon_run,1/30) end
end
walk(point.x,255)
exp.target(beacon_run,point.x,point.y)
for _=1,math.floor((math.abs(point.y-255)-10)/(beacon_run.speed/30)) do exp.step(beacon_run,1/30) end
assert(point.near and not point.taken and (point.scan or 0)==0)
for _=1,14 do exp.step(beacon_run,1/30) end
assert(point.scan>0 and not point.taken)
exp.drive(beacon_run,0,point.y>255 and -1 or 1)
exp.step(beacon_run,1/30)
assert(point.scan==0 and not point.taken)
walk(point.x,point.y)
assert(point.taken and beacon_run.cargo>=2 and beacon_run.value>=22)
walk(point.x,255)
walk(exp.ship_x,exp.ship_y)
assert(beacon_run.outcome=="extracted" and exp.reward(beacon_run)>=22)
local w=exp.new(7,ice)
local p=w.player
local s=w.ice_shelves[3]
p.x,p.y=s.x,s.y+s.r+20
exp.drive(w,0,-1)
for _=1,30 do exp.step(w,1/30) end
assert(p.y>s.y+s.r and p.y<s.y+s.r+12)
exp.drive(w,1,0)
for _=1,30 do exp.step(w,1/30) end
assert(p.x>s.x+s.r)


local fauna=exp.new(7,ice)
local predator,drifter=fauna.enemies[1],fauna.enemies[2]
assert(predator.family=="warden" and drifter.family=="drifter")
fauna.enemies={drifter}
fauna.player.x,fauna.player.y=390,255
drifter.x,drifter.y=430,255
exp.step(fauna,1/30)
assert(drifter.x>430 and not fauna.shot and fauna.player.shield==exp.max_shield)
fauna.enemies={predator}
fauna.ice_shelves={{x=421,y=255,r=18}}
predator.x,predator.y=455,255
predator.home={x=455,y=255}
exp.step(fauna,1/30)
assert(not predator.active and not predator.windup and not fauna.shot)
fauna.ice_shelves={}
fauna.player.x=424
fauna.player.cooldown=10
exp.step(fauna,1/30)
assert(predator.windup and fauna.player.shield==exp.max_shield)
for _=1,24 do exp.step(fauna,1/30) end
assert(fauna.player.shield<exp.max_shield)

-- A live warden startles a drifter in the same tick, even if its slot is later.
-- The suit is out of the drifter's own avoidance range; shelves screen both.
local function drifter_encounter(shelf,reverse)
    local run=exp.new(7,ice)
    local guard,animal=run.enemies[1],run.enemies[2]
    run.enemies=reverse and {animal,guard} or {guard,animal}
    run.ice_shelves=shelf and {{x=434,y=255,r=18}} or {}
    run.player.x,run.player.y,run.player.cooldown=360,255,1
    guard.x,guard.y,guard.home=395,255,{x=395,y=255}
    animal.x,animal.y,animal.home=480,255,{x=480,y=255}
    exp.step(run,1/30)
    assert(guard.windup and animal.hp>0 and not run.shot)
    return run,guard,animal
end
local free,guard,animal=drifter_encounter(false,false)
local _,_,reordered=drifter_encounter(false,true)
assert(animal.x>480 and animal.x==reordered.x and animal.fleeing_warden)
local _,_,screened=drifter_encounter(true,true)
assert(screened.x==480 and not screened.fleeing_warden)
-- Keep a reaction through the exit band, but never start it there.
animal.x=guard.x+96
local held=animal.x
exp.step(free,1/30)
assert(animal.x>held and animal.fleeing_warden)
reordered.x=guard.x+96
reordered.home.x=reordered.x
reordered.fleeing_warden=nil
local held_without_alarm=reordered.x
local cold_run=exp.new(7,ice)
cold_run.enemies={reordered,guard}; cold_run.ice_shelves={}
cold_run.player.x,cold_run.player.y,cold_run.player.cooldown=360,255,1
exp.step(cold_run,1/30)
assert(reordered.x==held_without_alarm and not reordered.fleeing_warden)
local retreated=animal.x
guard.windup,guard.x=nil,320
exp.step(free,1/30)
assert(animal.x<retreated and not animal.fleeing_warden)

print("EXODUS: Lua regression OK")

-- An ice checkpoint resumes the same route, cargo and suit conditions.
do
    local checkpoint=require "world.checkpoint"
    local g=require "world.genesis"
    local p=profile.new(4322)
    p.expeditions,p.module=2,"arc"
    local catalog=g.catalog(p.seed)
    local ice=catalog[1].planets[2]
    local w=e.new(g.expedition_seed(p.seed,ice,p.expeditions),ice,p.module)
    e.target(w,245,255)
    for _=1,90 do e.step(w,1/30) end
    w.player.shield=32
    assert(w.cargo==1 and w.value==8 and w.beacon==w.resources[#w.resources])
    local data=assert(checkpoint.capture(w,p.expeditions))
    local restored=assert(checkpoint.restore(data,p,catalog))
    assert(restored.module=="arc" and restored.resources[1].taken and restored.value==8)
    assert(restored.player.x==w.player.x and restored.player.shield==32 and not restored.target_x)
    for _=1,60 do e.step(restored,1/30) end
    assert(restored.cargo==1)
    e.target(restored,e.ship_x,e.ship_y)
    for _=1,150 do e.step(restored,1/30) end
    assert(e.reward(restored)==8 and not checkpoint.capture(restored,p.expeditions))
    data.seed=data.seed+1
    assert(not checkpoint.restore(data,p,catalog))
end

-- A delivered archive unlocks the optional scanner without being consumed.
do
    local old=profile.new(4322)
    old.credits=12
    local missing,reason=profile.select_survey(old,true)
    assert(not missing and reason=="archive")
    old.archives,old.credits=1,11
    missing,reason=profile.select_survey(old,true)
    assert(not missing and reason=="credits")
    old.credits,old.module=24,"arc"
    local new,bought=profile.select_survey(old,true)
    assert(bought and new.credits==12 and new.archives==1 and new.module=="arc")
    local off=assert(profile.select_survey(new,false))
    assert(not profile.survey_enabled(off) and off.survey_owned and off.credits==12)
    local on,paid=profile.select_survey(off,true)
    assert(profile.survey_enabled(on) and not paid and on.credits==12)
    on.active="checkpoint"
    assert(not profile.select_survey(on,false))
    on.active=nil

    local checkpoint=require "world.checkpoint"
    local g=require "world.genesis"
    on.expeditions=2
    local catalog=g.catalog(on.seed)
    local ice=catalog[1].planets[2]
    local seed=g.expedition_seed(on.seed,ice,on.expeditions)
    local standard=e.new(seed,ice,on.module)
    local survey=e.new(seed,ice,on.module,true)
    assert(survey.speed==standard.speed and survey.extract_time==standard.extract_time*1.25)
    for _,w in ipairs({standard,survey}) do
        w.player.x,w.player.y=w.beacon.x,w.beacon.y
        for _=1,12 do e.step(w,1/30) end
    end
    local data=assert(checkpoint.capture(survey,on.expeditions))
    local restored=assert(checkpoint.restore(data,on,catalog))
    assert(restored.survey and restored.beacon.scan==survey.beacon.scan and restored.scan_time==.75)
    data.survey=nil
    assert(not checkpoint.restore(data,on,catalog))
    for _,w in ipairs({standard,restored}) do
        for _=1,12 do e.step(w,1/30) end
    end
    assert(restored.beacon.taken and restored.value==14 and not standard.beacon.taken)
end

-- Both verified terminal slots carry the same credits and no active run.
do
    local old_sys=sys
    local disk, blocked={}
    sys={
        get_save_file=function(_,slot) return slot end,
        save=function(slot,data)
            if slot==blocked then return false end
            disk[slot]=profile.copy(data)
            return true
        end,
        load=function(slot) return disk[slot] end,
    }
    local storage=require "persistence.storage"
    local pilot=profile.new(93)
    pilot.active,pilot.expeditions,pilot.credits="checkpoint",1,14
    assert(storage.save(pilot))
    local settled=profile.copy(pilot)
    settled.active=nil
    settled.credits=20
    blocked="profile_a"
    assert(not storage.save(settled,true))
    assert(storage.load().credits==14 and storage.load().active=="checkpoint")
    blocked=nil
    local saved,mirror=storage.save(settled,true)
    assert(saved and mirror and settled.revision==2)
    disk.profile_a={schema=-1}
    assert(storage.load().credits==20 and not storage.load().active)
    -- Same revision remains on disk; loading both doesn't replay the award.
    assert(storage.load().revision==2)
    sys=old_sys
end

do
    local w=e.new(21)
    w.resources[1].taken=true
    w.resources[2].taken=true
    w.resources[2].story="beacon"
    local rows=e.inventory(w)
    assert(#rows==2 and rows[1].kind==1 and rows[1].value==6 and rows[2].kind==4)
    w.outcome="abandoned"
    assert(e.reward(w)==0)
end

do
    local R=require "world.ruins"
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(4322)
    pilot.expeditions=1
    local catalog=g.catalog(pilot.seed)
    local planet=catalog[1].planets[4]
    local seed=g.expedition_seed(pilot.seed,planet,pilot.expeditions)
    local w=e.new(seed,planet)
    local r=w.ruin
    assert(R.move(r,"hall") and not R.move(r,"vault"))
    assert(R.move(r,"west") and not R.align(r,r.west_key%3+1) and R.align(r,r.west_key))
    assert(R.move(r,"hall") and not R.move(r,"vault") and R.move(r,"east") and R.align(r,r.east_key))
    assert(R.move(r,"hall") and R.move(r,"vault") and R.take(r,w,e.capacity))
    assert(w.cargo==1 and w.value==R.value and not R.take(r,w,e.capacity))
    local data=assert(checkpoint.capture(w,1))
    local restored=assert(checkpoint.restore(data,pilot,catalog))
    assert(restored.ruin.retrieved and restored.ruin.room=="entry")
    assert(restored.cargo==1 and restored.value==R.value and e.inventory(restored)[1].kind==5)
    data.ruin=nil -- profiles from the initial checkpoint implementation still resume
    local older=assert(checkpoint.restore(data,pilot,catalog))
    assert(not older.ruin.retrieved and older.cargo==0)
    restored.outcome="abandoned"
    assert(e.reward(restored)==0)
end

dofile("tests/frozen_station.lua")

-- Fill the optional cargo budget, resume from an unchanged checkpoint and
-- collect both protected objectives in order without dropping anything.
do
    local contracts=require "world.contracts"
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local station=require "world.frozen_station"
    local pilot=profile.new(4322)
    pilot.expeditions=1
    local catalog=g.catalog(pilot.seed)
    local ice=catalog[1].planets[2]
    local seed=g.expedition_seed(pilot.seed,ice,1)
    local function fill(contract)
        local w=e.new(seed,ice)
        if contract then w.contract=contracts.id end
        for _,foe in ipairs(w.enemies) do foe.hp=0 end
        for _,r in ipairs(w.resources) do
            if not r.story then
                w.player.x,w.player.y=r.x,r.y
                e.step(w,1/30)
            end
        end
        return w
    end
    local normal=fill(false)
    assert(normal.cargo==normal.capacity and contracts.reserved_cargo(normal)==0)
    local limited=fill(true)
    assert(limited.cargo==limited.capacity-2 and contracts.reserved_cargo(limited)==2)
    -- A saved older full backpack remains valid; the change never removes cargo.
    normal.contract=contracts.id
    local legacy=assert(checkpoint.restore(assert(checkpoint.capture(normal,1)),pilot,catalog))
    assert(legacy.cargo==normal.capacity)
    local resumed=assert(checkpoint.restore(assert(checkpoint.capture(limited,1)),pilot,catalog))
    assert(resumed.cargo==limited.cargo and resumed.value==limited.value and contracts.reserved_cargo(resumed)==2)
    resumed.player.x,resumed.player.y=resumed.beacon.x,resumed.beacon.y
    for _=1,math.ceil(resumed.scan_time*30)+3 do e.step(resumed,1/30) end
    assert(resumed.beacon.taken and resumed.cargo==resumed.capacity-1 and contracts.reserved_cargo(resumed)==1)
    local frozen=resumed.frozen_station
    frozen.room="console"
    frozen.left,frozen.right=station.targets(frozen)
    assert(station.energize(frozen))
    frozen.room="cache"
    assert(station.take(frozen,resumed,contracts.cargo_limit(resumed,"station_record")))
    assert(resumed.cargo==resumed.capacity and contracts.reserved_cargo(resumed)==0)
    assert(resumed.value==limited.value+resumed.beacon.value+station.value)
    resumed.outcome="extracted"
    assert(contracts.payout(pilot,resumed)==contracts.bonus)
end

-- One-time optional contract: ordinary rewards are unchanged and only
-- a terminal return carrying both discoveries qualifies for the bonus.
do
    local contracts=require "world.contracts"
    local g=require "world.genesis"
    local check=require "world.checkpoint"
    local pilot=profile.new(4322)
    pilot.expeditions=1
    local catalog=g.catalog(pilot.seed)
    local ice,forest=catalog[1].planets[2],catalog[1].planets[4]
    assert(not contracts.available(pilot,forest) and contracts.available(pilot,ice))
    local w=e.new(g.expedition_seed(pilot.seed,ice,1),ice)
    w.contract=contracts.id
    local data=assert(check.capture(w,1))
    pilot.eridan_signal_done=true
    assert(not check.restore(data,pilot,catalog))
    pilot.eridan_signal_done=nil
    assert(assert(check.restore(data,pilot,catalog)).contract==contracts.id)
    data.contract="unknown"
    assert(not check.restore(data,pilot,catalog))
    data.contract=nil
    assert(not assert(check.restore(data,pilot,catalog)).contract)
    w.outcome="extracted"
    assert(contracts.payout(pilot,w)==0)
    w.beacon.taken=true
    assert(contracts.payout(pilot,w)==0)
    w.frozen_station.retrieved=true
    for _,outcome in ipairs({"dead","abandoned"}) do
       w.outcome=outcome
       assert(contracts.payout(pilot,w)==0)
    end
    w.outcome="extracted"
    assert(contracts.payout(pilot,w)==12)
    w.contract=nil
    assert(contracts.payout(pilot,w)==0)
    w.contract=contracts.id
    pilot.eridan_signal_done=true
    assert(profile.copy(pilot).eridan_signal_done and contracts.payout(pilot,w)==0)
    local storage=require "persistence.storage"
    local old_sys=sys
    local disk={}
    sys={get_save_file=function(_,slot) return slot end,
         save=function(slot,record) disk[slot]=profile.copy(record); return true end,
         load=function(slot) return disk[slot] end}
    pilot.credits=56
    local saved,mirror=storage.save(pilot,true)
    assert(saved and mirror and storage.load().eridan_signal_done and storage.load().credits==56)
    disk.profile_b={schema=-1}
    assert(storage.load().eridan_signal_done and storage.load().credits==56)
    sys=old_sys
end

do
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local anomaly=require "world.ice_anomaly"
    local p=profile.new(75556465)
    p.expeditions=3
    p.eridan_signal_done=true
    local catalog=g.catalog(p.seed)
    local ice=catalog[1].planets[2]
    local seed=g.expedition_seed(p.seed,ice,p.expeditions)
    local old=e.new(seed,ice)
    local legacy=assert(checkpoint.restore(checkpoint.capture(old,p.expeditions),p,catalog))
    assert(not legacy.anomaly)
    local w=e.new(seed,ice,nil,false,true)
    assert(w.anomaly and w.beacon.x==old.beacon.x and w.beacon.y==old.beacon.y)
    assert(not require("world.sector_navigation").blocked(w.ice_shelves,w.anomaly.x,w.anomaly.y,7))
    w.player.x,w.player.y=w.anomaly.x,w.anomaly.y
    local sample=w.anomaly
    w.time=anomaly.warning-1/60
    local initial_shield=w.player.shield
    e.step(w,1/30)
    assert(w.player.shield==initial_shield-24 and not sample.taken)
    e.step(w,1/30)
    assert(w.player.shield==initial_shield-24 and not sample.taken)
    w.time=anomaly.recovery+1/60
    e.step(w,1/30)
    assert(sample.taken and w.value>=sample.value)
    local captured=checkpoint.capture(w,p.expeditions)
    local resumed=assert(checkpoint.restore(captured,p,catalog))
    assert(resumed.anomaly.taken and resumed.value==w.value and resumed.time==w.time)
    p.eridan_signal_done=false
    assert(not checkpoint.restore(captured,p,catalog))
    assert(e.reward(w)==0)
    w.outcome="extracted"
    assert(e.reward(w)==w.value)
end

do
    local contracts=require "world.contracts"
    local g=require "world.genesis"
    local check=require "world.checkpoint"
    local profile=require "persistence.profile"
    local p=profile.new(75556465)
    p.expeditions=3
    local catalog=g.catalog(p.seed)
    local ice,forest=catalog[1].planets[2],catalog[1].planets[4]
    assert(contracts.next(p,ice)==contracts.id and not contracts.available(p,ice,contracts.thermal))
    p.eridan_signal_done=true
    assert(contracts.next(p,ice)==contracts.thermal and not contracts.next(p,forest))
    local seed=g.expedition_seed(p.seed,ice,p.expeditions)
    local w=e.new(seed,ice,nil,false,true)
    w.contract=contracts.thermal
    local anomaly=require "world.ice_anomaly"
    local sample=w.anomaly
    for _,foe in ipairs(w.enemies) do foe.hp=0 end
    for _,r in ipairs(w.resources) do
        if not r.story then
            w.player.x,w.player.y=r.x,r.y
            e.step(w,1/30)
        end
    end
    assert(w.cargo==w.capacity-1 and contracts.reserved_cargo(w)==1)
    w.time=anomaly.warning-1/60
    w.player.x,w.player.y=sample.x,sample.y
    e.step(w,1/30)
    assert(w.anomaly_hit and not sample.taken)
    w.time=anomaly.recovery+1/60
    e.step(w,1/30)
    assert(w.anomaly.taken)
    local captured=assert(check.capture(w,p.expeditions))
    local reopened=assert(check.restore(captured,p,catalog))
    assert(reopened.contract==contracts.thermal and reopened.anomaly_hit and reopened.anomaly.taken)
    reopened.outcome="extracted"
    assert(contracts.payout(p,reopened)==0 and e.reward(reopened)>=28)
    captured.anomaly_hit=false
    assert(not check.restore(captured,p,catalog))
    captured.anomaly_hit=nil
    local clean=assert(check.restore(captured,p,catalog))
    clean.outcome="extracted"
    assert(contracts.payout(p,clean)==16)
    clean.outcome="abandoned"
    assert(contracts.payout(p,clean)==0)
    clean.outcome="extracted"
    p.eridan_thermal_done=true
    assert(profile.copy(p).eridan_thermal_done and contracts.payout(p,clean)==0 and not contracts.next(p,ice))
    assert(not check.restore(captured,p,catalog))
    local storage=require "persistence.storage"
    local old_sys,disk=sys,{}
    sys={get_save_file=function(_,slot) return slot end,
         save=function(slot,record) disk[slot]=profile.copy(record); return true end,
         load=function(slot) return disk[slot] end}
    p.credits=e.reward(clean)+16
    local saved,mirror=storage.save(p,true)
    assert(saved and mirror and storage.load().eridan_thermal_done)
    disk.profile_a={schema=-1}
    local banked=assert(storage.load())
    assert(banked.eridan_thermal_done and banked.credits==p.credits and contracts.payout(banked,clean)==0)
    sys=old_sys
end

do
    local genesis=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(75556465)
    pilot.expeditions=1
    pilot.credits=121
    local catalog=genesis.catalog(pilot.seed)
    local forest=catalog[1].planets[4]
    local seed=genesis.expedition_seed(pilot.seed,forest,pilot.expeditions)
    local none,reason=profile.select_specialization(pilot,"cargo")
    assert(not none and reason=="contract")
    assert(not profile.select_specialization(pilot,"scout"))
    local original=e.new(seed,forest,nil,true)
    local legacy=assert(checkpoint.capture(original,pilot.expeditions))
    pilot.eridan_signal_done=true
    assert(profile.scout_rig(assert(profile.select_specialization(pilot,"scout"))))
    assert(not profile.select_specialization(pilot,"cargo"))
    pilot.eridan_thermal_done=true
    pilot.survey_owned=true
    pilot.survey_active=true
    assert(checkpoint.restore(legacy,pilot,catalog))
    local carrier=assert(profile.select_specialization(pilot,"cargo"))
    assert(profile.cargo_rig(carrier) and profile.survey_enabled(carrier) and carrier.credits==121)
    local enhanced=e.new(seed,forest,nil,true,false,true)
    assert(original.capacity==8 and enhanced.capacity==10 and math.abs(enhanced.speed-original.speed*.88)<1e-8)
    assert(enhanced.extract_time==original.extract_time and enhanced.module==original.module)
    for i=1,10 do
        original.player.x,original.player.y=original.resources[i].x,original.resources[i].y
        enhanced.player.x,enhanced.player.y=enhanced.resources[i].x,enhanced.resources[i].y
        e.step(original,1/30)
        e.step(enhanced,1/30)
    end
    assert(original.cargo==8 and enhanced.cargo==10 and enhanced.value>original.value)
    local data=assert(checkpoint.capture(enhanced,carrier.expeditions))
    local resumed=assert(checkpoint.restore(data,carrier,catalog))
    assert(resumed.cargo_rig and resumed.capacity==10 and resumed.cargo==10 and resumed.value==enhanced.value)
    assert(not checkpoint.restore(data,pilot,catalog) and not checkpoint.restore(legacy,carrier,catalog))
    carrier.active="active sortie"
    assert(not profile.select_specialization(carrier,"standard"))
    carrier.active=nil
    assert(not profile.cargo_rig(assert(profile.select_specialization(carrier,"standard"))))
    local scout=assert(profile.select_specialization(carrier,"scout"))
    assert(profile.scout_rig(scout) and not profile.cargo_rig(scout))
    assert(scout.credits==121 and profile.survey_enabled(scout))
    local light=e.new(seed,forest,nil,true,false,false,false,true)
    assert(light.capacity==6 and math.abs(light.speed-original.speed*1.15)<1e-8)
    assert(light.extract_time==original.extract_time and light.module==original.module)
    for i=1,7 do
        light.player.x,light.player.y=light.resources[i].x,light.resources[i].y
        e.step(light,1/30)
    end
    assert(light.cargo==6 and not light.resources[7].taken)
    local light_save=assert(checkpoint.capture(light,scout.expeditions))
    local restored=assert(checkpoint.restore(light_save,scout,catalog))
    assert(restored.scout_rig and restored.capacity==6 and restored.cargo==6)
    assert(not checkpoint.restore(light_save,pilot,catalog))
    light_save.scout_rig=nil
    assert(not checkpoint.restore(light_save,scout,catalog))
    local switched=assert(profile.select_specialization(scout,"cargo"))
    assert(profile.cargo_rig(switched) and not profile.scout_rig(switched))
    assert(not profile.select_specialization(switched,"guard"))
    switched.guardian_core_logged=true
    local armored=assert(profile.select_specialization(switched,"guard"))
    assert(profile.guard_rig(armored) and not profile.cargo_rig(armored) and not profile.scout_rig(armored))
    assert(armored.credits==121 and profile.survey_enabled(armored))
    local heavy=e.new(seed,forest,nil,true,false,false,false,false,true)
    assert(heavy.capacity==5 and heavy.shield_limit==75 and heavy.player.shield==75)
    assert(heavy.speed==original.speed and heavy.extract_time==original.extract_time and heavy.module==original.module)
    heavy.player.shield=68
    local armor_save=assert(checkpoint.capture(heavy,armored.expeditions))
    local armor_restore=assert(checkpoint.restore(armor_save,armored,catalog))
    assert(armor_restore.guard_rig and armor_restore.player.shield==68 and armor_restore.capacity==5)
    assert(not checkpoint.restore(armor_save,switched,catalog) and not checkpoint.restore(legacy,armored,catalog))
    armor_save.player[4]=76
    assert(not checkpoint.restore(armor_save,armored,catalog))
    local back=assert(profile.select_specialization(armored,"standard"))
    assert(not profile.guard_rig(back) and checkpoint.restore(legacy,back,catalog))

end

do
    local e=require "world.expedition"
    local g=require "world.forest_guardian"
    local genesis=require "world.genesis"
    local profile=require "persistence.profile"
    local check=require "world.checkpoint"
    local p=profile.new(62)
    local catalog=genesis.catalog(p.seed)
    local forest=assert(catalog[1].planets[4])
    p.expeditions=1
    local seed=genesis.expedition_seed(p.seed,forest,p.expeditions)
    local old=e.new(seed,forest,"pulse")
    local legacy=check.capture(old,1)
    assert(not g.available(p,forest))
    local unqualified=profile.copy(p)
    p.eridan_signal_done,p.eridan_thermal_done=true,true
    assert(g.available(p,forest) and not g.available(p,catalog[1].planets[2]))
    local w=e.new(seed,forest,"pulse",false,false,false,true)
    local foe=w.guardian
    assert(foe and #w.resources==#old.resources+1 and not check.restore(check.capture(w,1),unqualified,catalog))
    assert(not check.restore(legacy,p,catalog).guardian)
    for _,other in ipairs(w.enemies) do other.hp=0 end
    for _,r in ipairs(w.resources) do if not r.story then r.x,r.y=30,30 end end
    w.player.x,w.player.y=foe.x,foe.y
    foe.age=g.warning-.005
    e.step(w,1/60)
    assert(w.player.shield==32 and g.cue(foe)=="pulse" and foe.hp==g.hp)
    e.step(w,1/60)
    assert(w.player.shield==32,"same pulse applied twice")
    -- First circle has an exterior safe lane; second pulse leaves its centre safe.
    w.player.x=foe.x-105
    for _=1,600 do
        e.step(w,1/60)
        if g.phase(foe)==2 then break end
    end
    assert(foe.hp==g.threshold and foe.age==0)
    local restored=assert(check.restore(check.capture(w,1),p,catalog))
    assert(restored.guardian.hp==g.threshold and restored.guardian.age==0)
    w.player.x,w.player.y=foe.x-1,foe.y
    foe.age=g.warning-.005
    e.step(w,1/60)
    assert(w.player.shield==32,"centre of second pulse must be safe")
    w.player.x=foe.x-(g.inner+g.outer)/2
    foe.age=g.warning-.005
    e.step(w,1/60)
    assert(w.player.shield==7,"annulus must hurt during second phase")
    w.player.x=foe.x-105
    for _=1,800 do
        e.step(w,1/60)
        if foe.hp==0 then break end
    end
    assert(foe.hp==0 and not foe.taken and w.value==0)
    w.player.x,w.player.y=foe.x,foe.y
    e.step(w,1/60)
    e.step(w,1/60)
    local data=assert(check.capture(w,1))
    local resume=assert(check.restore(data,p,catalog))
    assert(resume.cargo==1 and resume.value==32 and resume.guardian.taken and resume.guardian.hp==0)
    assert(e.inventory(resume)[1].kind==8)
    data.guardian[1]=1
    assert(not check.restore(data,p,catalog),"reward with living guardian accepted")
    w.player.x,w.player.y=w.ship.x,w.ship.y
    for _=1,100 do e.step(w,1/60) end
    assert(w.outcome=="extracted" and e.reward(w)==32)
    local journal=require "world.field_journal"
    assert(journal.stage(unqualified)==0)
    local sys_index,planet_index,contract=journal.route(unqualified,catalog)
    assert(sys_index==1 and planet_index==2 and contract=="eridan_signal")
    sys_index,planet_index,contract=journal.route({eridan_signal_done=true},catalog)
    assert(sys_index==1 and planet_index==2 and contract=="eridan_thermal")
    sys_index,planet_index,contract=journal.route(p,catalog)
    assert(sys_index==1 and planet_index==4 and not contract)
    assert(not journal.route({active="in progress"},catalog) and not journal.route(p,{}))
    local candidate=profile.copy(p)
    assert(journal.stage(candidate)==2 and journal.stage({eridan_signal_done=true})==1)
    assert(not journal.record_core(candidate,resume),"core logged before delivery")
    assert(not journal.record_core(candidate,{outcome="death",guardian=w.guardian}))
    assert(journal.record_core(candidate,w) and journal.stage(candidate)==3)
    assert(journal.stage(profile.copy(candidate))==3 and not journal.record_core(candidate,w))
    assert(journal.stage(p)==2,"banking must not mutate previous snapshot")
    sys_index,planet_index,contract=journal.route(candidate,catalog)
    assert(sys_index==1 and planet_index==2 and not contract)
    local signal={planet=catalog[1].planets[2],outcome="dead",echo={hp=0,taken=true}}
    assert(not journal.record_echo(candidate,signal) and journal.stage(candidate)==3)
    signal.outcome="extracted"
    signal.echo.hp=12
    assert(not journal.record_echo(candidate,signal))
    signal.echo.hp=0
    local archived=profile.copy(candidate)
    assert(journal.record_echo(archived,signal) and journal.stage(archived)==4)
    assert(journal.stage(profile.copy(archived))==4 and not journal.record_echo(archived,signal))
    assert(journal.stage(candidate)==3)
    sys_index,planet_index,contract=journal.route(archived,catalog)
    assert(sys_index==1 and planet_index==2 and not contract)
    local active=profile.copy(archived)
    active.active="in progress"
    assert(journal.stage(active)==4 and not journal.route(active,catalog))
    local chamber={planet=catalog[1].planets[2],outcome="lost",
        frozen_station={pressure={taken=true}}}
    assert(not profile.bank_membrane(archived,chamber) and journal.stage(archived)==4)
    chamber.outcome="extracted"
    assert(profile.bank_membrane(archived,chamber) and not profile.bank_membrane(archived,chamber))
    assert(journal.stage(profile.copy(archived))==5 and not journal.route(archived,catalog))
    assert(journal.stage(profile.copy({echo_logged=true,membrane_ready=true}))==0)
end
print("EXODUS: forest guardian phases, checkpoint and extraction OK")

do
    local echo=require "world.ice_echo"
    local g=require "world.genesis"
    local cp=require "world.checkpoint"
    local p=profile.new(62)
    p.expeditions=1
    local catalog=g.catalog(p.seed)
    local ice=catalog[1].planets[2]
    assert(not echo.available(p,ice))
    p.eridan_signal_done,p.eridan_thermal_done,p.guardian_core_logged=true,true,true
    assert(echo.available(p,ice) and not echo.available(p,catalog[1].planets[4]))
    local seed=g.expedition_seed(p.seed,ice,p.expeditions)
    local legacy=e.new(seed,ice)
    assert(not cp.restore(assert(cp.capture(legacy,1)),p,catalog).echo)
    local w=e.new(seed,ice,nil,false,false,false,false,false,false,false,true)
    local boss=assert(w.echo)
    local function hits(dy,hp)
        boss.age,boss.hp=echo.warning-.02,hp
        local _,hit=echo.update(boss,{x=boss.x-40,y=boss.y+dy},.03)
        local _,again=echo.update(boss,{x=boss.x-40,y=boss.y+dy},.03)
        assert(not again)
        return hit
    end
    assert(hits(0,84) and not hits(40,84))
    assert(hits(40,42) and hits(-40,42) and not hits(0,42))
    assert(not echo.damage(boss,84))
    boss.age=echo.recovery+.02; boss.hp=84
    assert(echo.damage(boss,84) and boss.hp==42 and boss.age==0)
    boss.age=echo.recovery+.02
    for _,enemy in ipairs(w.enemies) do enemy.hp=0 end
    w.player.x,w.player.y=boss.x-30,boss.y
    local saved=assert(cp.capture(w,1))
    w=assert(cp.restore(saved,p,catalog))
    assert(w.echo.hp==42 and w.echo.age==boss.age)
    saved.taken[#saved.taken]=true
    assert(not cp.restore(saved,p,catalog),"reward unavailable while Echo lives")
    for _=1,250 do e.step(w,1/30) end
    assert(w.echo.hp==0)
    w.player.x,w.player.y=w.echo.x,w.echo.y
    e.step(w,1/30)
    assert(w.echo.taken and w.cargo==1 and w.value==38)
    assert(e.inventory(w)[1].kind==9)
    w.player.x,w.player.y=e.ship_x,e.ship_y
    for _=1,100 do e.step(w,1/30) end
    assert(w.outcome=="extracted" and e.reward(w)==38)
end

do
    local fs=require"world.frozen_station"
    local g=require"world.genesis"
    local cp=require"world.checkpoint"
    local pilot=profile.new(62)
    local catalog=g.catalog(pilot.seed)
    local ice=catalog[1].planets[2]
    pilot.eridan_signal_done,pilot.eridan_thermal_done,pilot.guardian_core_logged,pilot.echo_logged=true,true,true,true
    pilot.expeditions=1
    local seed=g.expedition_seed(pilot.seed,ice,pilot.expeditions)
    local legacy=e.new(seed,ice)
    assert(not cp.restore(assert(cp.capture(legacy,1)),pilot,catalog).frozen_station.pressure)
    local w=e.new(seed,ice,nil,false,false,false,false,false,false,false,false,true)
    local s=w.frozen_station
    assert(fs.move(s,"junction") and not fs.move(s,"pressure"))
    assert(fs.move(s,"console"))
    s.left,s.right=fs.targets(s)
    assert(fs.energize(s) and fs.move(s,"junction") and fs.move(s,"pressure"))
    assert(not fs.take_pressure(s,w,8))
    assert(fs.vent(s,s.sign))
    assert(not fs.vent(s,s.sign) and s.pressure.step==0)
    for i=0,2 do assert(fs.vent(s,(s.sign-1+i*s.offset)%3+1)) end
    assert(not fs.take_pressure(s,w,0))
    assert(fs.take_pressure(s,w,8) and not fs.take_pressure(s,w,8))
    assert(e.inventory(w)[1].value==30 and e.inventory(w)[1].kind==10)
    local data=assert(cp.capture(w,1))
    local cold=assert(cp.restore(data,pilot,catalog))
    assert(cold.cargo==1 and cold.value==30 and cold.frozen_station.pressure.taken)
    pilot.echo_logged=false
    assert(not cp.restore(data,pilot,catalog))
    pilot.echo_logged=true
    data.frozen_station.pressure.step=2
    assert(not cp.restore(data,pilot,catalog))
end

do
    local fs=require"world.frozen_station"
    local g=require"world.genesis"
    local cp=require"world.checkpoint"
    local a=require"world.ice_anomaly"
    local pilot=profile.new(62)
    local catalog=g.catalog(pilot.seed)
    local ice,forest=catalog[1].planets[2],catalog[1].planets[4]
    pilot.eridan_signal_done,pilot.eridan_thermal_done,pilot.guardian_core_logged,pilot.echo_logged=true,true,true,true
    pilot.expeditions,pilot.credits,pilot.clamp_built,pilot.clamp_installed=2,120,true,true
    local seed=g.expedition_seed(pilot.seed,ice,pilot.expeditions)
    local flight=e.new(seed,ice,nil,false,true,false,false,false,false,false,false,true)
    local s=flight.frozen_station
    s.room,s.powered,s.pressure.step="pressure",true,3
    assert(fs.take_pressure(s,flight,8))
    assert(not profile.select_membrane(pilot,true))
    flight.outcome="abandoned"
    assert(not profile.bank_membrane(pilot,flight) and not profile.membrane_ready(pilot))
    flight.outcome="extracted"
    assert(profile.bank_membrane(pilot,flight) and not profile.bank_membrane(pilot,flight))
    local installed=assert(profile.select_membrane(pilot,true))
    assert(profile.membrane_installed(installed) and not profile.clamp_installed(installed) and installed.credits==120)
    assert(profile.clamp_installed(assert(profile.select_clamp(installed,true))))
    assert(not profile.membrane_installed(assert(profile.select_clamp(installed,true))))
    local protected=e.new(seed,ice,nil,false,true,false,false,false,false,false,false,true,true)
    local normal=e.new(seed,ice,nil,false,true,false,false,false,false,false,false,true)
    assert(protected.capacity==7 and normal.capacity==8 and protected.extract_time==normal.extract_time)
    assert(not e.new(seed,forest,nil,false,false,false,false,false,false,false,false,false,true).membrane)
    for _,w in ipairs({normal,protected}) do
        w.player.x,w.player.y,w.time=w.anomaly.x,w.anomaly.y,a.warning-.01
        e.step(w,.02)
        assert(w.anomaly_hit and not w.anomaly.taken)
    end
    assert(normal.player.shield==26 and protected.player.shield==38)
    local data=assert(cp.capture(protected,2))
    local restored=assert(cp.restore(data,installed,catalog))
    assert(restored.membrane and restored.anomaly_hit and restored.player.shield==38 and restored.capacity==7)
    assert(not cp.restore(data,pilot,catalog))
    data.membrane=nil
    assert(not cp.restore(data,installed,catalog))
end

-- A new eligible forest run can bank the chart once. Started old runs
-- restore without the new room; the station and older relay seeds stay put.
do
    local ruins=require "world.ruins"
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(4322)
    pilot.expeditions=1
    pilot.eridan_signal_done,pilot.eridan_thermal_done,pilot.guardian_core_logged=true,true,true
    pilot.echo_logged,pilot.membrane_ready=true,true
    local catalog=g.catalog(pilot.seed)
    local forest=catalog[1].planets[4]
    local seed=g.expedition_seed(pilot.seed,forest,1)
    local w=e.new(seed,forest)
    local legacy=assert(checkpoint.capture(w,1))
    assert(profile.observatory_available(pilot))
    assert(not assert(checkpoint.restore(legacy,pilot,catalog)).ruin.observatory)
    local r=w.ruin
    local west,east=r.west_key,r.east_key
    ruins.enable_observatory(r,seed)
    assert(r.west_key==west and r.east_key==east)
    assert(ruins.move(r,"hall"))
    assert(not ruins.move(r,"observatory") and not ruins.turn_ring(r,1))
    for _,side in ipairs({"west","east"}) do
        assert(ruins.move(r,side) and ruins.align(r,r[side.."_key"]) and ruins.move(r,"hall"))
    end
    assert(ruins.move(r,"observatory") and not ruins.chart_aligned(r.observatory))
    assert(ruins.turn_ring(r,1) and not ruins.chart_aligned(r.observatory))
    local partial=assert(checkpoint.capture(w,1))
    w=assert(checkpoint.restore(partial,pilot,catalog))
    r=w.ruin
    assert(r.observatory.rings[1]==2 and r.room=="entry")
    assert(ruins.move(r,"hall") and ruins.move(r,"observatory"))
    for i=1,3 do
        for _=1,2 do
            if r.observatory.rings[i]~=r.observatory.target[i] then assert(ruins.turn_ring(r,i)) end
        end
    end
    assert(ruins.chart_aligned(r.observatory))
    assert(not ruins.take_chart(r,w,0))
    assert(ruins.take_chart(r,w,w.capacity) and not ruins.take_chart(r,w,w.capacity))
    local captured=assert(checkpoint.capture(w,1))
    local reopened=assert(checkpoint.restore(captured,pilot,catalog))
    assert(reopened.cargo==1 and reopened.value==ruins.chart_value and e.inventory(reopened)[1].kind==11)
    assert(not profile.bank_chart(pilot,reopened))
    reopened.outcome="extracted"
    assert(profile.bank_chart(pilot,reopened) and not profile.bank_chart(pilot,reopened))
    assert(profile.copy(pilot).chart_logged and not checkpoint.restore(captured,pilot,catalog))
    local not_eligible=profile.new(4322); not_eligible.expeditions=1
    assert(not checkpoint.restore(captured,not_eligible,catalog))
end

-- The chart can disclose an optional station room only for new Eridan II
-- expeditions. Restoring a legacy checkpoint never adds it halfway through.
do
    local station=require "world.frozen_station"
    local g=require "world.genesis"
    local checkpoint=require "world.checkpoint"
    local pilot=profile.new(4322)
    pilot.expeditions=1
    pilot.eridan_signal_done,pilot.eridan_thermal_done,pilot.guardian_core_logged=true,true,true
    pilot.echo_logged,pilot.membrane_ready,pilot.chart_logged=true,true,true
    local catalog=g.catalog(pilot.seed)
    local ice,forest=catalog[1].planets[2],catalog[1].planets[4]
    local seed=g.expedition_seed(pilot.seed,ice,1)
    local w=e.new(seed,ice)
    local legacy=assert(checkpoint.capture(w,1))
    assert(profile.relay_available(pilot,ice) and not profile.relay_available(pilot,forest))
    assert(not assert(checkpoint.restore(legacy,pilot,catalog)).frozen_station.relay)
    local s=w.frozen_station
    local left,right=station.targets(s)
    station.enable_relay(s,seed)
    assert(station.targets(s)==left and s.left==1 and s.right==1)
    assert(station.move(s,"junction") and not station.move(s,"relay"))
    assert(station.move(s,"console"))
    while s.left~=left do assert(station.turn(s,"left")) end
    while s.right~=right do assert(station.turn(s,"right")) end
    assert(station.energize(s) and station.move(s,"junction") and station.move(s,"relay"))
    local wrong=s.relay.target%3+1
    assert(station.listen(s,wrong) and not station.take_relay(s,w,w.capacity))
    local partial=assert(checkpoint.capture(w,1))
    w=assert(checkpoint.restore(partial,pilot,catalog))
    s=w.frozen_station
    assert(s.room=="airlock" and s.relay.channel==wrong and s.powered)
    assert(station.move(s,"junction") and station.move(s,"relay"))
    assert(station.listen(s,s.relay.target) and not station.take_relay(s,w,0))
    assert(station.take_relay(s,w,w.capacity) and not station.take_relay(s,w,w.capacity))
    local captured=assert(checkpoint.capture(w,1))
    local reopened=assert(checkpoint.restore(captured,pilot,catalog))
    assert(reopened.cargo==1 and reopened.value==station.relay_value and e.inventory(reopened)[1].kind==12)
    assert(not profile.bank_relay(pilot,reopened))
    reopened.outcome="abandoned"
    assert(not profile.bank_relay(pilot,reopened))
    reopened.outcome="extracted"
    assert(profile.bank_relay(pilot,reopened) and not profile.bank_relay(pilot,reopened))
    assert(profile.copy(pilot).relay_logged and pilot.archives==1 and not checkpoint.restore(captured,pilot,catalog))
    local no_chart=profile.copy(pilot)
    no_chart.chart_logged,no_chart.relay_logged=nil,nil
    assert(not checkpoint.restore(captured,no_chart,catalog))
end

-- The hangar and field share one deterministic procedural lander.
do
    local lander=require "presentation.lander"
    local a=lander.rasterize(96)
    assert(#a==96*96*4 and a==lander.rasterize(96))
    local opaque,partial,clear=0,0,0
    local warm,cool=0,0
    for i=1,#a,4 do
        local r,g,b,alpha=a:byte(i,i+3)
        if alpha==0 then
            assert(r==0 and g==0 and b==0)
            clear=clear+1
        elseif alpha==255 then
            opaque=opaque+1
            if r>180 and r>g+20 and g>b+20 then warm=warm+1 end
            if b>r+40 and g>r+30 then cool=cool+1 end
        else partial=partial+1 end
    end
    assert(opaque>1500 and clear>1500 and partial>20)
    assert(warm>10 and cool>10)
end
