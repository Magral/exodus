local loadout = require "world.loadout"
local M = { schema = 2, survey_price = 12, clamp_price = 18, clamp_material = 1, parts_cap = 99 }
local LIMIT = 2147483646
local function uint(v)
    return type(v) == "number" and v >= 0 and v <= LIMIT and v % 1 == 0
end
function M.new(seed)
    assert(uint(seed))
    return { schema = M.schema, seed = seed, credits = 0, revision = 0, expeditions = 0 }
end
function M.valid(p)
    return type(p) == "table" and p.schema == M.schema
        and uint(p.seed) and uint(p.credits) and uint(p.revision) and uint(p.expeditions)
end
local function core_access(p)
    return p.eridan_signal_done == true and p.eridan_thermal_done == true and p.guardian_core_logged == true
end
function M.equipped(p)
    local id = loadout.id(p.module)
    if id == "resonator" and p.resonator_owned ~= true then return "pulse" end
    if id == "focus" and p.eridan_signal_done ~= true then return "pulse" end
    if id == "ring" and not (p.eridan_signal_done == true and p.eridan_thermal_done == true) then return "pulse" end
    if id == "chill" and not core_access(p) then return "pulse" end
    return id
end
function M.survey_enabled(p)
    return p.survey_owned == true and p.survey_active == true
end
function M.cargo_rig(p)
    return p.eridan_signal_done == true and p.eridan_thermal_done == true and p.cargo_rig == true
end
function M.scout_rig(p)
    return not M.cargo_rig(p) and p.eridan_signal_done == true and p.scout_rig == true
end
function M.guard_rig(p)
    return not M.cargo_rig(p) and not M.scout_rig(p) and core_access(p) and p.guard_rig == true
end
function M.parts(p)
    return uint(p.parts) and math.min(p.parts,M.parts_cap) or 0
end
function M.clamp_installed(p)
    return p.clamp_built==true and p.clamp_installed==true
end
function M.membrane_ready(p)
    return core_access(p) and p.echo_logged==true and p.membrane_ready==true
end
function M.membrane_installed(p)
    return M.membrane_ready(p) and not M.clamp_installed(p) and p.membrane_installed==true
end
function M.bank_membrane(p,w)
    local chamber=w.frozen_station and w.frozen_station.pressure
    if w.outcome~="extracted" or not chamber or not chamber.taken
        or p.echo_logged~=true or not core_access(p) or M.membrane_ready(p) then return false end
    p.membrane_ready=true
    return true
end
function M.observatory_available(p)
    return M.membrane_ready(p) and p.chart_logged~=true
end
function M.bank_chart(p,w)
    if w.outcome~="extracted" or not M.observatory_available(p)
        or not w.ruin or not w.ruin.observatory or not w.ruin.observatory.taken then return false end
    p.chart_logged=true
    return true
end
function M.relay_available(p,planet)
    return planet~=nil and planet.id=="1:2" and planet.biome=="frozen" and M.membrane_ready(p)
        and p.chart_logged==true and p.relay_logged~=true
end
function M.bank_relay(p,w)
    local r=w.frozen_station and w.frozen_station.relay
    if w.outcome~="extracted" or not M.relay_available(p,w.planet) or not r or not r.taken then return false end
    p.relay_logged=true
    p.archives=math.min(LIMIT,(uint(p.archives) and p.archives or 0)+1)
    return true
end
function M.bank_parts(p,w)
    if w.outcome~="extracted" then return 0 end
    local before=M.parts(p)
    local after=before
    for _,r in ipairs(w.resources) do
        if r.kind==2 and r.taken and not r.story then after=math.min(M.parts_cap,after+1) end
    end
    p.parts=after
    return after-before
end
function M.copy(p)
    return { schema = p.schema, seed = p.seed, credits = p.credits, archives = uint(p.archives) and p.archives or 0,
        parts = M.parts(p), clamp_built = p.clamp_built == true, clamp_installed = M.clamp_installed(p),
        membrane_ready = M.membrane_ready(p), membrane_installed = M.membrane_installed(p),
        chart_logged = M.membrane_ready(p) and p.chart_logged==true or nil,
        relay_logged = M.membrane_ready(p) and p.chart_logged==true and p.relay_logged==true or nil,
        revision = p.revision, expeditions = p.expeditions, module = M.equipped(p),
        resonator_owned = p.resonator_owned == true,
        eridan_signal_done = p.eridan_signal_done == true,
        eridan_thermal_done = p.eridan_signal_done == true and p.eridan_thermal_done == true,
        cargo_rig = M.cargo_rig(p), scout_rig = M.scout_rig(p), guard_rig = M.guard_rig(p),
        guardian_core_logged = p.eridan_thermal_done == true and p.eridan_signal_done == true
            and p.guardian_core_logged == true,
        echo_logged = core_access(p) and p.echo_logged == true,
        survey_owned = p.survey_owned == true, survey_active = M.survey_enabled(p),
        active = type(p.active)=="string" and #p.active<=8192 and p.active or nil }
end
-- A purchase returns a single candidate snapshot. The caller adopts it
-- only after storage verifies both the credits and the owned module.
function M.equip(p, id)
    local price = loadout.price(id)
    if not price then return nil, "unknown" end
    if id == "focus" and p.eridan_signal_done ~= true then return nil, "contract" end
    if id == "ring" and not (p.eridan_signal_done == true and p.eridan_thermal_done == true) then return nil, "thermal" end
    if id == "chill" and not core_access(p) then return nil, "core" end
    local candidate = M.copy(p)
    local bought = price > 0 and not candidate.resonator_owned
    if bought then
        if candidate.credits < price then return nil, "credits" end
        candidate.credits = candidate.credits - price
        candidate.resonator_owned = true
    end
    candidate.module = id
    return candidate, bought
end
function M.select_survey(p, active)
    if type(active) ~= "boolean" or p.active then return nil, "active" end
    local candidate = M.copy(p)
    local bought = active and not candidate.survey_owned
    if bought then
        if candidate.archives < 1 then return nil, "archive" end
        if candidate.credits < M.survey_price then return nil, "credits" end
        candidate.credits = candidate.credits - M.survey_price
        candidate.survey_owned = true
    end
    candidate.survey_active = active
    return candidate, bought
end
-- Building consumes the component and credits in the same profile revision.
function M.select_clamp(p,install)
    if type(install)~="boolean" or p.active then return nil,"active" end
    local candidate=M.copy(p)
    local built=install and not candidate.clamp_built
    if built then
        if candidate.archives<1 then return nil,"blueprint" end
        if candidate.parts<M.clamp_material then return nil,"parts" end
        if candidate.credits<M.clamp_price then return nil,"credits" end
        candidate.parts=candidate.parts-M.clamp_material
        candidate.credits=candidate.credits-M.clamp_price
        candidate.clamp_built=true
    end
    candidate.clamp_installed=install
    if install then candidate.membrane_installed=false end
    return candidate,built
end
function M.select_membrane(p,install)
    if type(install)~="boolean" or p.active then return nil,"active" end
    if not M.membrane_ready(p) then return nil,"membrane" end
    local candidate=M.copy(p)
    candidate.membrane_installed=install
    if install then candidate.clamp_installed=false end
    return candidate
end
function M.select_specialization(p, id)
    if p.active then return nil, "active" end
    if id ~= "standard" and id ~= "cargo" and id ~= "scout" and id ~= "guard" then return nil, "unknown" end
    if id ~= "standard" and not (p.eridan_signal_done == true
        and (id == "scout" or p.eridan_thermal_done == true)
        and (id ~= "guard" or p.guardian_core_logged == true)) then return nil, "contract" end
    local candidate = M.copy(p)
    candidate.cargo_rig, candidate.scout_rig, candidate.guard_rig = id == "cargo", id == "scout", id == "guard"
    return candidate
end
function M.migrate(p)
    if M.valid(p) then return p end
    if type(p) == "table" and p.schema == 1 and uint(p.seed)
        and uint(p.credits) and uint(p.revision) then
        return { schema = 2, seed = p.seed, credits = p.credits,
            parts = M.parts(p), clamp_built = p.clamp_built == true, clamp_installed = M.clamp_installed(p),
        revision = p.revision, expeditions = 0 }
    end
end
function M.select(a, b)
    a, b = M.migrate(a), M.migrate(b)
    if a and b then return a.revision >= b.revision and a or b end
    return a or b
end
return M
