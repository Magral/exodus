local profile = require "persistence.profile"
-- Restore mutable state onto a fresh, deterministic sector. Never persist assets,
-- input gestures, or transient visual effects.
local expedition=require "world.expedition"
local chill_limit=require("world.loadout").get("chill").chill_seconds
local genesis=require "world.genesis"
local ruins=require "world.ruins"
local frozen_station=require "world.frozen_station"
local contracts=require "world.contracts"
local ice_anomaly=require "world.ice_anomaly"
local guardian=require "world.forest_guardian"
local ice_echo=require "world.ice_echo"
local M={ max_bytes=8192 }
local function in_range(x,a,b)
    return type(x)=="number" and x>=a and x<=b
end
function M.capture(w,ordinal)
    if w.outcome or not w.planet then return end
    local p=w.player
    local data={version=1,ordinal=ordinal,planet=w.planet.id,seed=w.seed,module=w.module,
        time=w.time,threat=w.threat,extraction=w.extraction,
        player={p.x,p.y,p.hp,p.shield,p.cooldown}, taken={}, enemies={}}
    for i,r in ipairs(w.resources) do data.taken[i]=r.taken==true end
    for i,e in ipairs(w.enemies) do
        data.enemies[i]={e.x,e.y,e.hp,e.cooldown,e.active==true,e.windup or 0,e.recovery or 0,e.exposed==true,e.chill}
    end
    data.scan=w.beacon and not w.beacon.taken and (w.beacon.scan or 0) or 0
    if w.ruin then data.ruin=ruins.capture(w.ruin) end
    if w.frozen_station then data.frozen_station=frozen_station.capture(w.frozen_station) end
    if w.survey then data.survey=true end
    if w.cargo_rig then data.cargo_rig=true end
    if w.scout_rig then data.scout_rig=true end
    if w.guard_rig then data.guard_rig=true end
    if w.field_clamp then data.field_clamp=true end
    if w.membrane then data.membrane=true end
    if w.anomaly then
        data.anomaly=true
        if w.anomaly_hit then data.anomaly_hit=true end
    end
    if w.guardian then data.guardian={w.guardian.hp,w.guardian.age} end
    if w.echo then data.echo={w.echo.hp,w.echo.age} end
    data.contract=w.contract
    return data
end
function M.restore(data,p,catalog)
    if type(data)~="table" or data.version~=1 or data.ordinal~=p.expeditions or p.expeditions==0
        or type(data.planet)~="string" or data.module~=(p.module or "pulse") then return end
    local planet
    for _,system in ipairs(catalog) do
        for _,entry in ipairs(system.planets) do
            if entry.id==data.planet and entry.landable then planet=entry; break end
        end
        if planet then break end
    end
    if not planet or data.seed~=genesis.expedition_seed(p.seed,planet,p.expeditions) then return end
    if data.module~=profile.equipped(p) then return end
    if data.survey ~= nil and data.survey ~= true then return end
    local survey=profile.survey_enabled(p)
    if (data.survey==true) ~= survey then return end
    if data.anomaly~=nil and (data.anomaly~=true or p.eridan_signal_done~=true or
        planet.id~=ice_anomaly.planet or planet.biome~="frozen") then return end
    if data.anomaly_hit~=nil and (data.anomaly_hit~=true or data.anomaly~=true) then return end
    if data.cargo_rig~=nil and data.cargo_rig~=true then return end
    local cargo_rig=profile.cargo_rig(p)
    if (data.cargo_rig==true) ~= cargo_rig then return end
    if data.scout_rig~=nil and data.scout_rig~=true then return end
    local scout_rig=profile.scout_rig(p)
    if (data.scout_rig==true) ~= scout_rig then return end
    if data.guard_rig~=nil and data.guard_rig~=true then return end
    local guard_rig=profile.guard_rig(p)
    if (data.guard_rig==true) ~= guard_rig then return end
    if data.field_clamp~=nil and data.field_clamp~=true then return end
    local field_clamp=profile.clamp_installed(p)
    if (data.field_clamp==true) ~= field_clamp then return end
    if data.membrane~=nil and data.membrane~=true then return end
    local membrane=profile.membrane_installed(p) and expedition.membrane_allowed(planet) or false
    if (data.membrane==true) ~= membrane then return end
    local g=data.guardian
    if g~=nil and (not guardian.available(p,planet) or type(g)~="table"
        or not in_range(g[1],0,guardian.hp) or g[1]%1~=0
        or not in_range(g[2],0,guardian.cycle) or g[2]==guardian.cycle) then return end
    local echo=data.echo
    if echo~=nil and (not ice_echo.available(p,planet) or type(echo)~="table"
        or not in_range(echo[1],0,ice_echo.hp) or echo[1]%1~=0
        or not in_range(echo[2],0,ice_echo.cycle) or echo[2]==ice_echo.cycle) then return end
    local station=data.frozen_station
    local pressure=type(station)=="table" and station.pressure~=nil
    if pressure and (p.echo_logged~=true or not ice_echo.available(p,planet)) then return end
    local w=expedition.new(data.seed,planet,data.module,survey,data.anomaly==true,cargo_rig,g~=nil,scout_rig,guard_rig,field_clamp,echo~=nil,pressure,membrane)
    if g then w.guardian.hp,w.guardian.age=g[1],g[2] end
    if echo then w.echo.hp,w.echo.age=echo[1],echo[2] end
    w.anomaly_hit=data.anomaly_hit
    local pl=data.player
    if type(pl)~="table" or not in_range(pl[1],20,expedition.width-20)
        or not in_range(pl[2],20,expedition.height-20)
        or not in_range(pl[3],0,expedition.max_hp) or pl[3]==0
        or not in_range(pl[4],0,w.shield_limit) or not in_range(pl[5],0,1)
        or not in_range(data.time,0,2147483646) or not in_range(data.threat,0,1)
        or not in_range(data.extraction,0,w.extract_time) or data.extraction==w.extract_time
        or not in_range(data.scan,0,w.scan_time)
        or type(data.taken)~="table" or #data.taken~=#w.resources
        or type(data.enemies)~="table" or #data.enemies~=#w.enemies then return end
    w.time,w.threat,w.extraction=data.time,data.threat,data.extraction
    w.player.x,w.player.y,w.player.hp,w.player.shield,w.player.cooldown=pl[1],pl[2],pl[3],pl[4],pl[5]
    for i,r in ipairs(w.resources) do
        if type(data.taken[i])~="boolean" then return end
        if data.taken[i] then
            if (r==w.guardian or r==w.echo) and r.hp>0 then return end
            r.taken=true
            w.cargo,w.value=w.cargo+1,w.value+r.value
        end
    end
    if data.ruin then
        if not w.ruin or type(data.ruin)~="table" then return end
        if data.ruin.observatory~=nil then
            if not profile.observatory_available(p) then return end
            ruins.enable_observatory(w.ruin,w.seed)
        end
        if not ruins.restore(w.ruin,data.ruin) then return end
        if w.ruin.retrieved then w.cargo,w.value=w.cargo+1,w.value+ruins.value end
        if w.ruin.observatory and w.ruin.observatory.taken then
            w.cargo,w.value=w.cargo+1,w.value+ruins.chart_value
        end
    end
    if data.frozen_station~=nil then
        if not w.frozen_station or type(station)~="table" then return end
        if station.relay~=nil then
            if not profile.relay_available(p,planet) then return end
            frozen_station.enable_relay(w.frozen_station,w.seed)
        end
        if not frozen_station.restore(w.frozen_station,station) then return end
        if w.frozen_station.relay and w.frozen_station.relay.taken then
            w.cargo,w.value=w.cargo+1,w.value+frozen_station.relay_value
        end
        if w.frozen_station.retrieved then w.cargo,w.value=w.cargo+1,w.value+frozen_station.value end
        if w.frozen_station.pressure and w.frozen_station.pressure.taken then
            w.cargo,w.value=w.cargo+1,w.value+frozen_station.pressure_value
        end
    else
        -- Old frozen expeditions resume in the original sector; the station
        -- appears on their next landing, not halfway through a saved run.
        w.frozen_station=nil
    end
    if data.contract~=nil then
        if not contracts.available(p,planet,data.contract) or not contracts.sector_matches(w,data.contract) then return end
        w.contract=data.contract
    end
    if w.cargo>w.capacity then return end
    if w.beacon and not w.beacon.taken then w.beacon.scan=data.scan end
    for i,e in ipairs(w.enemies) do
        local row=data.enemies[i]
        if type(row)~="table" or not in_range(row[1],20,expedition.width-20)
            or not in_range(row[2],20,expedition.height-20)
            or not in_range(row[3],0,e.hp) or not in_range(row[4],0,1)
            or type(row[5])~="boolean" or not in_range(row[6],0,e.windup_total or 0)
            or not in_range(row[7],0,expedition.counter_seconds) or type(row[8])~="boolean" then return end
        if row[9]~=nil and (w.module~="chill" or row[3]<=0 or e.family=="drifter"
            or not in_range(row[9],0,chill_limit) or row[9]==0) then return end
        e.chill=row[9]
        e.x,e.y,e.hp,e.cooldown,e.active=row[1],row[2],row[3],row[4],row[5]
        e.windup=row[6]>0 and row[6] or nil
        e.recovery=row[7]>0 and row[7] or nil
        e.exposed=row[8] and true or nil
    end
    return w
end
return M
