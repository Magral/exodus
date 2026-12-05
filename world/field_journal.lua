local M={}
-- Read-only journal stages, derived from banked objectives. Never display a
-- recovered entry for cargo still on the surface or from a failed expedition.
function M.stage(profile)
    if profile.eridan_signal_done~=true then return 0 end
    if profile.eridan_thermal_done~=true then return 1 end
    return profile.guardian_core_logged==true and 3 or 2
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
