-- Projection is presentation-only. Physical coordinates, radar and saves do not change.
-- The edges stay on screen; the inner field tapers toward the horizon.
local M = {}
local abs, sqrt, min, max = math.abs, math.sqrt, math.min, math.max
local function unit(t) return max(0,min(1,t)) end
local function depth(y,h) return unit(y/h) end

function M.project(x,y,w,h)
    local v=depth(y,h)
    local mid=w*.5
    local u=(x-mid)/mid
    return mid+(x-mid)*(1-.22*v*(1-abs(u))), h*(v+.18*v*(1-v))
end

function M.source_row(y,h)
    -- Stable quadratic inverse of v+.18*v*(1-v).
    local p=depth(y,h)
    return 2*p/(1.18+sqrt(1.18^2-.72*p))
end

function M.source_x(x,w,v)
    local mid=w*.5
    local p=(x-mid)/mid
    local d=.22*v
    return mid+2*(x-mid)/(1-d+sqrt((1-d)^2+4*d*abs(p)))
end

function M.sprite_scale(y,h) return 1.12-.29*depth(y,h) end

-- Invert the local projection gradient for stick directions; keep input strength.
function M.ground_vector(x,y,dx,dy,w,h)
    if dx==0 and dy==0 then return 0,0 end
    local v=depth(y,h)
    local offset=x-w*.5
    local side=abs(offset)/(w*.5)
    local wy=dy/(1.18-.36*v)
    local wx=(dx+.22*offset*(1-side)*wy/h)/(1-.22*v*(1-2*side))
    local ratio=sqrt((dx*dx+dy*dy)/(wx*wx+wy*wy))
    return wx*ratio,wy*ratio
end

function M.warp(pixels,w,h,checkpoint)
    local floor=math.floor
    local rows,row={},{}
    for y=0,h-1 do
        if y%16==0 then checkpoint() end
        local v=M.source_row(h-y-.5,h)
        local offset=min(h-1,floor(h*(1-v)))*w
        for x=0,w-1 do
            local sx=min(w-1,max(0,floor(M.source_x(x+.5,w,v))))
            row[x+1]=pixels[offset+sx+1]
        end
        rows[y+1]=table.concat(row)
    end
    return table.concat(rows)
end
return M
