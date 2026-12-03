-- Compact procedural scan; uses the catalog seed and never touches expedition RNG.
local random=require "visual_core.random"
local M={size=96}
local abs,floor,max,min,sqrt=math.abs,math.floor,math.max,math.min,math.sqrt
local function unit(x) return max(0,min(1,x)) end
local function mix(a,b,x) return a+(b-a)*x end
local function smooth(x) return x*x*(3-2*x) end
local function byte(x) return floor(unit(x)*255+.5) end
local styles={
    forest={sea={.05,.29,.45},low={.14,.43,.28},high={.54,.72,.54},level=.50},
    arid={sea={.37,.19,.15},low={.69,.32,.17},high={.96,.72,.39},level=.28},
    frozen={sea={.16,.35,.55},low={.52,.72,.84},high={.91,.96,.98},level=.42},
    marsh={sea={.09,.29,.30},low={.27,.46,.34},high={.60,.62,.37},level=.64}
}
local function field(seed,res)
    local side=res+1
    local samples={}
    local rng=random.new(seed)
    for i=1,side*side do samples[i]=rng:float() end
    return function(x,y)
        x,y=unit(x)*res,unit(y)*res
        local ix,iy=min(res-1,floor(x)),min(res-1,floor(y))
        local t=iy*side+ix+1
        local xs,ys=smooth(x-ix),smooth(y-iy)
        return mix(mix(samples[t],samples[t+1],xs),mix(samples[t+side],samples[t+side+1],xs),ys)
    end
end
function M.key(planet)
    return table.concat({planet.seed,planet.biome,planet.temperature,planet.pressure},":")
end
function M.rasterize(planet)
    local tone=styles[planet.biome] or styles.forest
    local seed=planet.seed
    local a,b,c=field(random.hash(seed,"orbit.land"),7),field(random.hash(seed,"orbit.detail"),19),
        field(random.hash(seed,"orbit.cloud"),16)
    local atmosphere=unit(planet.pressure/1.5)
    local cold=unit((24-planet.temperature)/90)
    local n=M.size
    local out={}
    for iy=0,n-1 do
        for ix=0,n-1 do
            local x,y=(ix+.5-n/2)/(n*.425),(n/2-iy-.5)/(n*.425)
            local rr=x*x+y*y
            local r,g,blue,alpha=0,0,0,0
            if rr<1 then
                local z=sqrt(1-rr)
                local u,v=.5+x*.34+z*.10,.5+y*.46
                local t=a(u,v)*.74+b(u,v)*.26
                local water=unit((tone.level-t)*8+.58)
                local ridge=unit((t-tone.level)*2.1+b(u*.82+.08,v)*.29)
                local cloud=unit((c(u*.91,v*.83+.05)-.58+(atmosphere-.5)*.11)*4.5)*atmosphere*.66
                local frost=unit((abs(y)+cold*.40-.75)*3.2)*unit(.22+cold)
                local light=.24+.76*max(0,-x*.54+y*.42+z*.73)
                local function component(i)
                    local v=mix(tone.low[i],tone.high[i],ridge)
                    v=mix(v,tone.sea[i],water)
                    v=mix(v,.94,max(cloud,frost))
                    return byte(v*light)
                end
                r,g,blue=component(1),component(2),component(3)
                local rim=(1-z)^3*atmosphere*(.45+.55*light)
                r,g,blue=min(255,r+floor(19*rim)),min(255,g+floor(51*rim)),min(255,blue+floor(72*rim))
                alpha=byte(unit((1-rr)*30))
            elseif rr<1.17 then
                r,g,blue,alpha=73,161,205,byte((1-(rr-1)/.17)*.44*atmosphere)
            end
            out[#out+1]=string.char(r,g,blue,alpha)
        end
    end
    return table.concat(out)
end
return M
