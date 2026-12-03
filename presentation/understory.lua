-- Eridan broad-leaf rosettes for the near ground. Bake, don't spawn scene entities.
local random=require "visual_core.random"
local M={size=96}
local min,max,sqrt,cos,sin,floor=math.min,math.max,math.sqrt,math.cos,math.sin,math.floor
local function byte(v) return max(0,min(255,floor(v+.5))) end

function M.rasterize(seed,warm)
    local rng=random.new(seed):fork("exodus.eridan.understory")
    local cells={}
    local count=rng:integer(6,9)
    for i=1,count do
        local angle=-1.37+2.74*(i-1)/(count-1)+rng:float(-.15,.15)
        local length=rng:float(30,58)*(1-.16*math.abs(angle))
        local thickness=rng:float(5.5,10.5)
        local dx,dy=sin(angle),-cos(angle)
        local base_light=rng:float(.70,1.08)
        for t=2,length do
            local bend=(t/length)^2*8
            local cx,cy=48+dx*t+dx*bend,78+dy*t+bend
            local taper=thickness*sin(t/length*math.pi)^.82
            for yy=floor(cy-taper-1),floor(cy+taper+1) do
                for xx=floor(cx-taper-1),floor(cx+taper+1) do
                    local x,y=xx-cx,yy-cy
                    local q=sqrt(x*x+y*y)/(taper+.8)
                    if xx>=0 and xx<M.size and yy>=0 and yy<M.size and q<1 then
                        local side=(x*-dy+y*dx)/(taper+.8)
                        local arc=.87+.26*side-.42*q+.12*sin(t*1.1+side)
                        local shine=(1-q)^2*.48
                        local l=(arc+shine)*base_light
                        local rr,gg,bb=warm and 168 or 119,warm and 106 or 151,warm and 53 or 69
                        local index=yy*M.size+xx+1
                        local alpha=byte(min(1,(1-q)*4)*255)
                        if not cells[index] or alpha>=cells[index]:byte(4) then
                            cells[index]=string.char(byte(rr*l),byte(gg*l),byte(bb*l),alpha)
                        end
                    end
                end
            end
        end
    end
    local pixels={}
    for i=1,M.size*M.size do pixels[i]=cells[i] or "\0\0\0\0" end
    return table.concat(pixels)
end
return M
