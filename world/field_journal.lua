local contracts=require "world.contracts"
local M={}
-- Read-only journal stages, derived from banked objectives. Never display a
-- recovered entry for cargo still on the surface or from a failed expedition.
function M.stage(profile)
    if profile.eridan_signal_done~=true then return 0 end
    if profile.eridan_thermal_done~=true then return 1 end
    return profile.guardian_core_logged==true and 3 or 2
end

-- Resolve against the live catalogue, so a ready route can never open a
-- non-landable body or bypass the contracts' eligibility check.
function M.route(profile,catalog)
    local stage=M.stage(profile)
    if stage>=3 or profile.active then return end
    for system_index,system in ipairs(catalog) do
        for planet_index,planet in ipairs(system.planets) do
            if planet.landable then
                if stage==2 and planet.starter then return system_index,planet_index end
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
return M
