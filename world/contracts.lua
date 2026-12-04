local M={id="eridan_signal", planet="1:2", bonus=12}

function M.available(p,planet)
    return planet and planet.id==M.planet and planet.landable and p.eridan_signal_done~=true
end
function M.progress(w)
    local station=w.frozen_station
    return station~=nil and station.retrieved==true, w.beacon~=nil and w.beacon.taken==true
end
-- Returns only the bonus. The caller banks it with ordinary cargo and the
-- completion flag in the same profile revision; this function never writes.
function M.payout(p,w)
    if w.contract~=M.id or w.outcome~="extracted" or not M.available(p,w.planet) then return 0 end
    local record,beacon=M.progress(w)
    return record and beacon and M.bonus or 0
end
return M
