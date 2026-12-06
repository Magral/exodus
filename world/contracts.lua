local M={id="eridan_signal", planet="1:2", bonus=12, thermal="eridan_thermal", thermal_bonus=16}

function M.available(p,planet,id)
    if not planet or planet.id~=M.planet or not planet.landable then return false end
    id=id or M.id
    if id==M.id then return p.eridan_signal_done~=true end
    if id==M.thermal then return p.eridan_signal_done==true and p.eridan_thermal_done~=true end
    return false
end

function M.next(p,planet)
    if M.available(p,planet,M.id) then return M.id end
    if M.available(p,planet,M.thermal) then return M.thermal end
end

function M.sector_matches(w,id)
    if id==M.id then return w.frozen_station~=nil and w.beacon~=nil end
    if id==M.thermal then return w.anomaly~=nil end
    return false
end

function M.progress(w)
    if w.contract==M.thermal then
        return w.anomaly~=nil and w.anomaly.taken==true, w.anomaly_hit~=true
    end
    return w.frozen_station~=nil and w.frozen_station.retrieved==true, w.beacon~=nil and w.beacon.taken==true
end
-- Keep one slot per outstanding physical objective, not per bonus.
-- Derive this entirely from current cargo flags so old checkpoints still load.
function M.reserved_cargo(w)
    if w.contract==M.id then
        local record,beacon=M.progress(w)
        return (record and 0 or 1)+(beacon and 0 or 1)
    end
    if w.contract==M.thermal then return w.anomaly and w.anomaly.taken and 0 or 1 end
    return 0
end

function M.cargo_limit(w,tag)
    if (w.contract==M.id and (tag=="station_record" or tag=="beacon"))
        or (w.contract==M.thermal and tag=="ice_anomaly") then return w.capacity end
    return w.capacity-M.reserved_cargo(w)
end

-- Reward, completion and closing the checkpoint all use the same profile revision.
function M.payout(p,w)
    if not w.contract or w.outcome~="extracted" or not M.available(p,w.planet,w.contract)
        or not M.sector_matches(w,w.contract) then return 0 end
    local first,second=M.progress(w)
    return first and second and (w.contract==M.thermal and M.thermal_bonus or M.bonus) or 0
end
return M
