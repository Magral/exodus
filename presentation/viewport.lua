-- An angled view follows the explorer without moving anything in the model.
local camera=require "presentation.camera"
local M={zoom=1.28}
local min,max,exp=math.min,math.max,math.exp
local function clamp(v,lo,hi) return max(lo,min(hi,v)) end

function M.target(x,y,w,h)
    local xview,yview=camera.project(x,y,w,h)
    local half_w,half_h=w/(2*M.zoom),h/(2*M.zoom)
    -- Favor nearby foreground: close rocks, roots and the explorer stay in frame.
    return clamp(xview,half_w,w-half_w),clamp(yview-53,half_h,h-half_h)
end

function M.follow(cx,cy,x,y,w,h,dt)
    local tx,ty=M.target(x,y,w,h)
    if not cx then return tx,ty end
    local k=1-exp(-8*max(0,min(dt or 0,.1)))
    return cx+(tx-cx)*k,cy+(ty-cy)*k
end
return M
