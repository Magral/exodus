local contracts=require "world.contracts"
local ice_echo=require "world.ice_echo"
local pilot=require "persistence.profile"
local M={}
-- Read-only journal stages, derived from banked objectives. Never display a
-- recovered entry for cargo still on the surface or from a failed expedition.
function M.stage(profile)
    if profile.eridan_signal_done~=true then return 0 end
    if profile.eridan_thermal_done~=true then return 1 end
    if profile.guardian_core_logged~=true then return 2 end
    if profile.echo_logged~=true then return 3 end
    return pilot.membrane_ready(profile) and 5 or 4
end

-- Resolve against the live catalogue, so a ready route can never open a
-- non-landable body or bypass the contracts' eligibility check.
function M.route(profile,catalog)
    local stage=M.stage(profile)
    if stage>=5 or profile.active then return end
    for system_index,system in ipairs(catalog) do
        for planet_index,planet in ipairs(system.planets) do
            if planet.landable then
                if stage==2 and planet.starter then return system_index,planet_index end
                if stage==3 and ice_echo.available(profile,planet) then return system_index,planet_index end
                if stage==4 and planet.id==contracts.planet then return system_index,planet_index end
                if stage<2 then
                    local contract=contracts.next(profile,planet)
                    if contract then return system_index,planet_index,contract end
                end
            end
        end
    end
end

-- Called once on the same candidate as the extraction payout and active-clear.
function M.record_core(candidate,expedition)
    local core=expedition.guardian
    if M.stage(candidate)~=2 or expedition.outcome~="extracted"
        or not core or core.taken~=true or core.hp~=0 then return false end
    candidate.guardian_core_logged=true
    return true
end
function M.record_echo(candidate,expedition)
    local echo=expedition.echo
    if M.stage(candidate)~=3 or expedition.outcome~="extracted"
        or not ice_echo.available(candidate,expedition.planet)
        or not echo or echo.taken~=true or echo.hp~=0 then return false end
    candidate.echo_logged=true
    return true
end
return M
