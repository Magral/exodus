local profile = require "persistence.profile"
local M = {}
local function path(slot)
    return sys.get_save_file("exodus", "profile_" .. slot)
end
local function read(slot)
    local ok, value = pcall(sys.load, path(slot))
    return ok and value or nil
end
function M.load()
    return profile.select(read("a"), read("b"))
end
local function write(slot,p)
    local ok, saved = pcall(sys.save, path(slot), p)
    if not ok or not saved then return false end
    local check = read(slot)
    return profile.valid(check) and check.revision==p.revision
        and check.seed==p.seed and check.credits==p.credits
        and check.expeditions==p.expeditions and check.module==p.module
        and check.active==p.active and check.archives==p.archives
        and check.membrane_ready==p.membrane_ready and check.membrane_installed==p.membrane_installed
        and check.chart_logged==p.chart_logged
        and check.relay_logged==p.relay_logged
        and check.parts==p.parts and check.clamp_built==p.clamp_built and check.clamp_installed==p.clamp_installed
        and check.resonator_owned==p.resonator_owned
        and check.eridan_signal_done==p.eridan_signal_done and check.eridan_thermal_done==p.eridan_thermal_done
        and check.survey_owned==p.survey_owned and check.survey_active==p.survey_active
        and check.cargo_rig==p.cargo_rig and check.scout_rig==p.scout_rig
        and check.guard_rig==p.guard_rig and check.guardian_core_logged==p.guardian_core_logged and check.echo_logged==p.echo_logged
end
function M.save(p, mirror)
    if not profile.valid(p) or p.revision >= 2147483646 then return false end
    local next_p = profile.copy(p)
    next_p.revision = p.revision + 1
    local slot = next_p.revision % 2 == 0 and "a" or "b"
    if not write(slot,next_p) then return false end
    p.revision = next_p.revision
    -- A terminal result closes the checkpoint and banks credits together.
    -- Replicate only once the primary readback is verified, so failure on the
    -- first write never overwrites the preceding good state.
    if mirror then return true,write(slot=="a" and "b" or "a",next_p) end
    return true
end
return M
