-- Pure model. Renderers read snapshots; no GUI or system APIs.
local random = require "visual_core.random"
local navigation = require "world.sector_navigation"
local loadout = require "world.loadout"
local contracts = require "world.contracts"
local ruins = require "world.ruins"
local frozen_station = require "world.frozen_station"
local ice_anomaly = require "world.ice_anomaly"
local guardian = require "world.forest_guardian"
local ice_echo = require "world.ice_echo"
local M = { width = 1120, height = 510, capacity = 8, ship_x = 110, ship_y = 255, max_hp = 100, max_shield = 50, extract_seconds = 1.5, extract_radius = 44 }
local FOREST_FAUNA = {
    stalker = { hp=36, speed=1.08, reach=30, charge=.43, aggro=185, leash=285, damage=8 },
    sentinel = { hp=48, speed=.76, reach=38, charge=.63, aggro=122, leash=180, damage=12 }
}
local ICE_WARDEN={hp=36,speed=.98,reach=40,charge=.67,aggro=164,leash=246,damage=10}
local function clamp(v, a, b) return math.max(a, math.min(v, b)) end
local function dist2(a, b)
    local x, y = a.x - b.x, a.y - b.y
    return x*x + y*y
end
local CHILL=loadout.get("chill")
local function move(a, x, y, speed, dt, shelves)
    if a.chill then speed=speed*CHILL.chill_speed end
    local dx, dy = x-a.x, y-a.y
    local d = math.sqrt(dx*dx+dy*dy)
    if d > 0 then
        local k = math.min(1, speed*dt/d)
        local nx,ny=a.x+dx*k,a.y+dy*k
        if shelves then navigation.move(shelves,a,nx,ny) else a.x,a.y=nx,ny end
    end
end
M.cargo_rig_speed=.88
M.cargo_rig_slots=2
M.scout_rig_speed=1.15
M.scout_rig_slots=-2
M.guard_rig_shield=75
M.guard_rig_slots=-3
M.clamp_extract_factor=.72
M.anomaly_damage=24
M.membrane_anomaly_damage=12
function M.membrane_allowed(planet)
    return planet and planet.id==ice_anomaly.planet and planet.biome=="frozen"
end
function M.cargo_capacity(cargo_rig,scout_rig,guard_rig,field_clamp)
    return M.capacity+(cargo_rig and M.cargo_rig_slots or scout_rig and M.scout_rig_slots or guard_rig and M.guard_rig_slots or 0)-(field_clamp and 1 or 0)
end
function M.flight_conditions(planet,cargo_rig,scout_rig)
    local speed=148*(cargo_rig and M.cargo_rig_speed or scout_rig and M.scout_rig_speed or 1)
    if not planet or planet.starter then return speed,M.extract_seconds end
    -- The suit compensates for most gravity and pressure differences.
    return speed*clamp(math.sqrt(1/planet.gravity),.90,1.14),
        M.extract_seconds+clamp((1-planet.pressure)*.65,0,.50)
end
M.beacon_scan_seconds=1.15
M.survey_scan_seconds=.75
M.survey_extract_factor=1.25
-- Use the same equipment and planet rules on the map and in the expedition.
function M.flight_loadout(planet,survey,cargo_rig,scout_rig,guard_rig,field_clamp,membrane)
    cargo_rig=cargo_rig==true
    scout_rig=not cargo_rig and scout_rig==true
    guard_rig=not cargo_rig and not scout_rig and guard_rig==true
    local speed,extract_time=M.flight_conditions(planet,cargo_rig,scout_rig)
    survey=survey==true
    if survey then extract_time=extract_time*M.survey_extract_factor end
    field_clamp=field_clamp==true
    membrane=not field_clamp and membrane==true and M.membrane_allowed(planet) or false
    if field_clamp then extract_time=extract_time*M.clamp_extract_factor end
    return {speed=speed,extract_time=extract_time,
        shield_limit=guard_rig and M.guard_rig_shield or M.max_shield,
        capacity=M.cargo_capacity(cargo_rig,scout_rig,guard_rig,field_clamp or membrane),
        cargo_rig=cargo_rig,scout_rig=scout_rig,guard_rig=guard_rig,
        field_clamp=field_clamp,membrane=membrane,survey=survey}
end
function M.new(seed,planet,module,survey,anomaly_enabled,cargo_rig,guardian_enabled,scout_rig,guard_rig,field_clamp,echo_enabled,pressure_enabled,membrane)
    local rng=random.new(seed)
    local load=M.flight_loadout(planet,survey,cargo_rig,scout_rig,guard_rig,field_clamp,membrane)
    local shield_limit=load.shield_limit
    local w = { seed = seed, planet = planet, module=loadout.id(module), speed = load.speed, extract_time = load.extract_time, time = 0, cargo = 0, value = 0, threat = 0,
        cargo_rig=load.cargo_rig, scout_rig=load.scout_rig, guard_rig=load.guard_rig, shield_limit=shield_limit, capacity=load.capacity,
        field_clamp=load.field_clamp, membrane=load.membrane,
        survey=load.survey, scan_time=load.survey and M.survey_scan_seconds or M.beacon_scan_seconds,
        ship = { x=M.ship_x, y=M.ship_y },
        player = { x=M.ship_x, y=M.ship_y, hp=M.max_hp, shield=shield_limit, cooldown=0 },
        resources = {}, enemies = {}, tiles = {}, extraction = 0, shot = nil }
    if planet and planet.biome=="forest" then w.ruin=ruins.new(seed) end
    local land, loot, foes = rng:fork("land"), rng:fork("loot"), rng:fork("fauna")
    for y=1,7 do
        for x=1,14 do
            w.tiles[#w.tiles+1] = { x=(x-.5)*80, y=(y-.5)*M.height/7, shade=land:float(.0,1.0) }
        end
    end
    -- Guaranteed accessible first resource, independent of seed.
    w.resources[1] = {x=245, y=255, value=6, kind=1}
    for i=2,12 do
        w.resources[i] = {x=loot:integer(300,1060), y=loot:integer(40,470),
            value=loot:integer(4,12), kind=loot:integer(1,3)}
    end
    for i=1,7 do
        w.enemies[i] = {x=foes:integer(480,1060), y=foes:integer(40,470),
            hp=36, speed=foes:integer(36,58), cooldown=0, active=false}
        if not planet or planet.biome=="forest" then
            local enemy=w.enemies[i]
            enemy.family=i%3==2 and "sentinel" or "stalker"
            local kind=FOREST_FAUNA[enemy.family]
            enemy.home={x=enemy.x,y=enemy.y}
            enemy.hp,enemy.reach,enemy.windup_total=kind.hp,kind.reach,kind.charge
        end
    end
    if planet and planet.biome=="frozen" and not planet.starter then
        w.ice_shelves=navigation.ice(seed,M.width,M.height)
        w.frozen_station=frozen_station.new(seed,M.ship_y,pressure_enabled==true)
        for i=2,#w.resources do navigation.clear_spawn(w.ice_shelves,w.resources[i],M.ship_y) end
        for i,enemy in ipairs(w.enemies) do
            navigation.clear_spawn(w.ice_shelves,enemy,M.ship_y)
            enemy.home={x=enemy.x,y=enemy.y}
            enemy.family=i%3==2 and "drifter" or "warden"
            if enemy.family=="warden" then
                enemy.hp,enemy.reach,enemy.windup_total=ICE_WARDEN.hp,ICE_WARDEN.reach,ICE_WARDEN.charge
            end
        end
        -- Exposed mineral veins are recognisable from the terrain, not random forest cargo.
        -- The guaranteed shallow vein remains on the route; richer veins reuse seeded locations.
        local veins=rng:fork("exodus.ice.veins.v1")
        for i=1,3 do
            local r=w.resources[i]
            r.kind,r.vein=1,veins:float(-.60,.60)
            r.value=i==1 and 8 or veins:integer(10,14)
        end
        -- A side objective: the two lanes between shelf columns stay open.
        local beacon=rng:fork("exodus.ice.beacon.v1")
        w.beacon={x=beacon:integer(0,1)==0 and 448 or 672,
            y=M.ship_y+(beacon:integer(0,1)==0 and -122 or 122),
            value=14,kind=2,story="beacon"}
        w.resources[#w.resources+1]=w.beacon
        if anomaly_enabled==true and planet.id==ice_anomaly.planet then
            w.anomaly=ice_anomaly.new(seed,M.ship_y)
            w.resources[#w.resources+1]=w.anomaly
        end
    end
    if echo_enabled and planet and planet.id=="1:2" and planet.biome=="frozen" then
        w.echo=ice_echo.new(seed,M.ship_y)
        w.resources[#w.resources+1]=w.echo
    end
    if guardian_enabled==true and planet and planet.starter==true then
        w.guardian=guardian.new(seed,M.ship_y)
        w.resources[#w.resources+1]=w.guardian
    end
    return w
end
function M.target(w, x, y)
    if w.outcome then return end
    w.axis_x, w.axis_y = nil, nil
    w.target_x, w.target_y = clamp(x, 20, M.width-20), clamp(y, 20, M.height-20)
end
function M.drive(w, x, y)
    if w.outcome then return end
    local length = math.max(1, math.sqrt(x*x+y*y))
    w.target_x, w.target_y = nil, nil
    w.axis_x, w.axis_y = x/length, y/length
end
function M.stop(w)
    w.target_x, w.target_y, w.axis_x, w.axis_y = nil, nil, nil, nil
end
local function collect(w,r)
    r.taken=true
    w.cargo=w.cargo+1
    w.value=w.value+r.value
end
M.counter_seconds=.60
M.impact_seconds=.13
local function hurt(player,damage)
    local absorb=math.min(player.shield,damage)
    player.shield=player.shield-absorb
    player.hp=math.max(0,player.hp-(damage-absorb))
end
-- Presentation probes this only during a visible wind-up; the same reach
-- and line-of-sight conditions decide whether the strike can actually land.
local function clear_attack(e,p,d,shelves,kind)
    return not shelves or (d<=kind.leash^2 and navigation.clear_segment(shelves,e.x,e.y,p.x,p.y))
end
function M.threatens_player(w,e)
    if not e.windup or e.hp<=0 then return false end
    local kind=FOREST_FAUNA[e.family] or ICE_WARDEN
    local d=dist2(w.player,e)
    return d<=kind.reach^2 and clear_attack(e,w.player,d,w.ice_shelves,kind)
end
local function territorial_enemy(e,p,threat,dt,d,shelves)
    local kind=FOREST_FAUNA[e.family] or ICE_WARDEN
    local clear=clear_attack(e,p,d,shelves,kind)
    if e.windup then
        e.windup=e.windup-dt
        if e.windup<=0 then
            e.windup=nil
            e.cooldown=.85
            if clear and d<=kind.reach^2 then
                hurt(p,kind.damage+6*threat)
            else
                e.recovery=M.counter_seconds
                e.exposed=true
            end
        end
        return d
    end
    e.cooldown=math.max(0,e.cooldown-dt)
    local player_home=dist2(p,e.home)
    if e.active and player_home>kind.leash^2 then e.active=false end
    if e.recovery then
        e.recovery=e.recovery-dt
        if e.recovery>0 then return d end
        e.recovery,e.exposed=nil,nil
    end
    if not e.active and clear and d<=kind.aggro^2 and player_home<=kind.leash^2 then e.active=true end
    if not e.active then
        move(e,e.home.x,e.home.y,e.speed*.72,dt,shelves)
    elseif clear and d<=kind.reach^2 then
        if e.cooldown<=0 then e.windup=kind.charge end
    else
        move(e,p.x,p.y,e.speed*kind.speed*(1+threat*.55),dt,shelves)
    end
    return dist2(p,e)
end

local function move_drifter(w,e,dt)
    local shelves=w.ice_shelves
    -- Use a wider exit band after a startle; otherwise returning home
    -- can cross the start threshold again on the very next tick.
    local threat,danger=nil,(e.fleeing_warden and 108 or 92)^2
    -- A nearby wind-up is a transient disturbance, not a predator attack.
    -- Shelves screen the disturbance; outside it the same animal goes home.
    if shelves then
        for _,other in ipairs(w.enemies) do
            if other.family=="warden" and other.hp>0 and other.windup then
                local d=dist2(e,other)
                if d<danger and navigation.clear_segment(shelves,e.x,e.y,other.x,other.y) then
                    threat,danger=other,d
                end
            end
        end
    end
    e.fleeing_warden=threat~=nil or nil
    local p=w.player
    if not threat and dist2(p,e)<=115^2
        and (not shelves or navigation.clear_segment(shelves,e.x,e.y,p.x,p.y)) then threat=p end
    if threat then
        local dx,dy=e.x-threat.x,e.y-threat.y
        if dx==0 and dy==0 then dx=1 end
        move(e,clamp(e.x+dx*3,20,M.width-20),clamp(e.y+dy*3,20,M.height-20),e.speed*1.35,dt,shelves)
    else
        move(e,e.home.x,e.home.y,e.speed*.40,dt,shelves)
    end
end

function M.step(w, dt)
    if w.outcome then return end
    local p = w.player
    local previous_x,previous_y,previous_time=p.x,p.y,w.time
    w.time = w.time+dt
    w.threat = clamp(w.time/150 + w.cargo*.045,0,1)
    if w.shot and w.time>=w.shot.until_time then w.shot=nil end
    if w.axis_x then
        local x=clamp(p.x + w.axis_x*w.speed*dt,20,M.width-20)
        local y=clamp(p.y + w.axis_y*w.speed*dt,20,M.height-20)
        if w.ice_shelves then navigation.move(w.ice_shelves,p,x,y) else p.x,p.y=x,y end
    elseif w.target_x then
        move(p,w.target_x,w.target_y,w.speed,dt,w.ice_shelves)
    end
    for _,r in ipairs(w.resources) do
        if not r.story and not r.taken and dist2(p,r)<=23^2 and w.cargo<contracts.cargo_limit(w) then
            collect(w,r)
        end
    end
    local anomaly=w.anomaly
    if anomaly and not anomaly.taken then
        local d=dist2(p,anomaly)
        if d<=ice_anomaly.radius^2 and ice_anomaly.crossed_pulse(previous_time,w.time) then
            w.anomaly_hit=true
            hurt(p,w.membrane and M.membrane_anomaly_damage or M.anomaly_damage)
        elseif d<=ice_anomaly.pickup^2 and w.cargo<contracts.cargo_limit(w,"ice_anomaly") and ice_anomaly.phase(w.time)=="recover" then
            collect(w,anomaly)
        end
    end
    local beacon=w.beacon
    if beacon and not beacon.taken then
        local dx,dy=p.x-previous_x,p.y-previous_y
        beacon.near=dist2(p,beacon)<=34^2
        if beacon.near and w.cargo<contracts.cargo_limit(w,"beacon") and dx*dx+dy*dy<=(w.speed*dt*.22)^2 then
            beacon.scan=math.min(w.scan_time,(beacon.scan or 0)+dt)
            if beacon.scan>=w.scan_time then collect(w,beacon) end
        else
            beacon.scan=0
        end
    end
    p.cooldown = math.max(0,p.cooldown-dt)
    local kit=loadout.get(w.module)
    local nearest, best = nil, kit.range^2
    local warden=w.guardian
    if warden then
        local d,struck=guardian.update(warden,p,dt)
        if struck then hurt(p,guardian.phase(warden)==1 and 18 or 25) end
        if d<best and guardian.cue(warden)=="open" then nearest,best=warden,d end
        if warden.hp==0 and not warden.taken and w.cargo<contracts.cargo_limit(w) and d<=guardian.pickup^2 then
            collect(w,warden)
        end
    end
    local echo=w.echo
    if echo then
        local d,struck=ice_echo.update(echo,p,dt)
        if struck then hurt(p,ice_echo.phase(echo)==1 and 18 or 23) end
        if d<best and ice_echo.cue(echo)=="open"
            and navigation.clear_segment(w.ice_shelves,p.x,p.y,echo.x,echo.y) then nearest,best=echo,d end
        if echo.hp==0 and not echo.taken and w.cargo<contracts.cargo_limit(w) and d<=ice_echo.pickup^2 then
            collect(w,echo)
        end
    end
    local have_drifters
    for _,e in ipairs(w.enemies) do
        if e.hp > 0 then
            if e.chill then
                local left=e.chill-dt
                e.chill=left>0 and left or nil
            end
            local d=dist2(p,e)
            if e.family=="drifter" then
                have_drifters=true
            elseif e.family then
                d=territorial_enemy(e,p,w.threat,dt,d,w.ice_shelves)
            else
                if d <= 210^2 then e.active=true end
                if e.active then
                    if d > 23^2 then move(e,p.x,p.y,e.speed*(1+w.threat*.55),dt,w.ice_shelves) end
                    e.cooldown=math.max(0,e.cooldown-dt)
                    d=dist2(p,e)
                    if d <= 26^2 and e.cooldown <= 0 then
                        hurt(p,8+6*w.threat)
                        e.cooldown=.85
                    end
                end
            end
            if e.family~="drifter" and d < best
                and (not w.ice_shelves or navigation.clear_segment(w.ice_shelves,e.x,e.y,p.x,p.y)) then
                nearest,best=e,d
            end
        end
    end
    -- Read hostile wind-ups after all wardens advance for this tick, so
    -- a drifter's response does not depend on its index relative to a warden.
    if have_drifters then
        for _,e in ipairs(w.enemies) do
            if e.family=="drifter" and e.hp>0 then move_drifter(w,e,dt) end
        end
    end
    if nearest and p.cooldown <= 0 and p.hp>0 then
        local counter=nearest.exposed==true
        -- Holding into a barrier is not aiming; release the stick and stop.
        local focused=kit.steady_bonus and not w.axis_x and p.x==previous_x and p.y==previous_y
        local damage=kit.damage+(focused and kit.steady_bonus or 0)+(counter and (kit.counter_bonus or 6) or 0)
        if nearest==warden then guardian.damage(warden,damage)
        elseif nearest==echo then ice_echo.damage(echo,damage)
        else
            nearest.hp=math.max(0,nearest.hp-damage)
            if nearest.hp==0 then nearest.chill=nil
            elseif kit.chill_seconds then nearest.chill=kit.chill_seconds end
        end
        nearest.exposed=nil
        w.shot={x=nearest.x,y=nearest.y,counter=counter,focused=focused,chilled=kit.chill_seconds~=nil and nearest.chill~=nil,until_time=w.time+M.impact_seconds}
        if kit.jump_range then
            local second, distance=nil,kit.jump_range^2
            for _,e in ipairs(w.enemies) do
                if e~=nearest and e.hp>0 and e.family~="drifter" then
                    local d=dist2(nearest,e)
                    if d<distance and (not w.ice_shelves or navigation.clear_segment(w.ice_shelves,nearest.x,nearest.y,e.x,e.y)) then
                        second,distance=e,d
                    end
                end
            end
            if second then
                second.hp=math.max(0,second.hp-kit.jump_damage)
                w.shot.jump={x=second.x,y=second.y}
            end
        end
        if kit.ring_damage then
            local first,second,da,db
            for _,e in ipairs(w.enemies) do
                local d=dist2(p,e)
                if e~=nearest and e.hp>0 and e.family~="drifter" and d<kit.range^2
                    and (not w.ice_shelves or navigation.clear_segment(w.ice_shelves,p.x,p.y,e.x,e.y)) then
                    if not first or d<da then
                        second,db,first,da=first,da,e,d
                    elseif not second or d<db then
                        second,db=e,d
                    end
                end
            end
            w.shot.ring={}
            local function hit(e)
                if not e then return end
                e.hp=math.max(0,e.hp-kit.ring_damage)
                w.shot.ring[#w.shot.ring+1]={x=e.x,y=e.y}
            end
            hit(first); hit(second)
        end
        p.cooldown=kit.cooldown
    end
    if p.hp <= 0 then w.outcome="dead"; w.extraction=0; return end
    if w.cargo > 0 and dist2(p,w.ship)<=M.extract_radius^2 then
        w.extraction=w.extraction+dt
        if w.extraction>=w.extract_time then w.outcome="extracted" end
    else w.extraction=0 end
end
function M.inventory(w)
    local rows, by_kind = {}, {}
    for _,r in ipairs(w.resources) do
        if r.taken then
            local kind=r.story=="ice_echo" and 9 or r.story=="guardian_core" and 8 or r.story=="ice_anomaly" and 7 or (r.story and 4 or r.kind)
            local row=by_kind[kind]
            if not row then row={kind=kind,count=0,value=0}; by_kind[kind]=row; rows[#rows+1]=row end
            row.count,row.value=row.count+1,row.value+r.value
        end
    end
    if w.ruin and w.ruin.retrieved then rows[#rows+1]={kind=5,count=1,value=ruins.value} end
    if w.frozen_station and w.frozen_station.retrieved then
        rows[#rows+1]={kind=6,count=1,value=frozen_station.value}
    end
    if w.frozen_station and w.frozen_station.pressure and w.frozen_station.pressure.taken then
        rows[#rows+1]={kind=10,count=1,value=frozen_station.pressure_value}
    end
    if w.ruin and w.ruin.observatory and w.ruin.observatory.taken then
        rows[#rows+1]={kind=11,count=1,value=ruins.chart_value}
    end
    if w.frozen_station and w.frozen_station.relay and w.frozen_station.relay.taken then
        rows[#rows+1]={kind=12,count=1,value=frozen_station.relay_value}
    end
    table.sort(rows,function(a,b) return a.kind<b.kind end)
    return rows
end
function M.reward(w)
    return w.outcome=="extracted" and w.value or 0
end
return M
