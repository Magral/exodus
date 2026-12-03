-- Snow drifts are derived from simulation time, never from frame rate.
local random=require "visual_core.random"
local M={count=12}
local function unit(x) return math.max(0,math.min(1,x)) end
function M.new(seed,planet,width,height)
    local rng=random.new(seed):fork("exodus.art.spindrift.v1")
    local cold=unit((0-planet.temperature)/75)
    local air=unit(planet.pressure)
    local wind={width=width,height=height,direction=rng:integer(0,1)==0 and -1 or 1,
        phase=rng:float(0,6.283),air=air,cold=cold,bands={}}
    for i=1,M.count do
        -- Stratification keeps a visible gap between banks and the sky readable.
        wind.bands[i]={x=rng:float(-90,width+90),y=(i-.5)*height/M.count,
            drift=rng:float(-12,12),width=rng:float(62,182),height=rng:float(2,7),
            speed=rng:float(48,102),phase=rng:float(0,6.283)}
    end
    return wind
end
function M.gust(wind,time)
    return (.5+.5*math.sin(time*.49+wind.phase))*(.45+.55*wind.air)
end
function M.position(wind,band,time,gust)
    -- Bounded periodic displacement avoids reversing the wind during a change of strength.
    local shifted=band.speed*time+wind.air*16*math.sin(time*.49+wind.phase)
    local x=(band.x+110+wind.direction*shifted)%(wind.width+220)-110
    local y=band.y+band.drift*math.sin(time*.62+band.phase)
    local alpha=(.10+.16*gust)*(.48+.52*wind.cold)
    return x,y,band.width*(.75+gust*.45),band.height,alpha
end
return M
