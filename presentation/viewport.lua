-- An angled view follows the explorer without moving anything in the model.
local camera=require "presentation.camera"
local M={zoom=1.28}
local min,max,exp=math.min,math.max,math.exp
local function clamp(v,lo,hi) return max(lo,min(hi,v)) end

-- The safe GUI uses centered 1280×720 FIT. Only the terrain gets a wider
-- aperture; the extra area must never reveal the edge of its texture.
function M.safe_width(screen_w,screen_h)
    if not screen_w or not screen_h or screen_w<=0 or screen_h<=0 then return 1280 end
    return max(1280,720*screen_w/screen_h)
end

function M.aperture(w,safe_width)
    return min(w*M.zoom,w+max(0,safe_width-1280))
end

function M.target(x,y,w,h,aperture)
    local xview,yview=camera.project(x,y,w,h)
    local half_w,half_h=(aperture or w)/(2*M.zoom),h/(2*M.zoom)
    -- Favor nearby foreground: close rocks, roots and the explorer stay in frame.
    return clamp(xview,half_w,w-half_w),clamp(yview-53,half_h,h-half_h)
end

function M.follow(cx,cy,x,y,w,h,dt,aperture)
    local tx,ty=M.target(x,y,w,h,aperture)
    if not cx then return tx,ty end
    local k=1-exp(-8*max(0,min(dt or 0,.1)))
    local half_w=(aperture or w)/(2*M.zoom)
    return clamp(cx+(tx-cx)*k,half_w,w-half_w),cy+(ty-cy)*k
end
return M
