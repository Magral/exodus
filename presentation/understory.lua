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
-- Mid-height meadow groups break the edge of the trail into lit and shaded
-- silhouettes. Stems and seed heads remain surface pixels, not gameplay nodes.
function M.trail_clump(paint,ellipse,x,y,size,light,rng)
    ellipse(x+size*.22,y+1,size*.64,size*.20,11,25,17,.63)
    local warm=light>.56
    local rr,gg,bb=warm and 124 or 56,warm and 130 or 96,warm and 56 or 49
    for i=1,rng:integer(9,14) do
        local root=x+rng:integer(-floor(size*.47),floor(size*.47))
        local base=y+rng:integer(-2,3)
        local height=rng:float(.42,1.12)*size
        local lean=rng:float(-.64,.74)*height
        local head=rng:integer(1,4)==1
        local tint=rng:float(.65,1.14)+light*.22
        local previous=floor(root)
        for t=0,floor(height) do
            local progress=t/height
            local xx=floor(root+lean*progress*progress)
            local yy=base-t
            local glow=tint*(.58+.47*progress)
            paint(xx,yy,rr*glow,gg*glow,bb*glow,.90)
            if xx~=previous then paint(previous,yy,rr*glow,gg*glow,bb*glow,.42) end
            if t%4==1 and progress>.22 and progress<.75 then
                local spread=(i%2==0 and 1 or -1)*(1+size*.12)
                for k=1,floor(math.abs(spread)) do
                    local direction=spread>0 and 1 or -1
                    paint(xx+k*direction,yy-floor(k*.65),rr*glow*1.10,gg*glow*1.13,bb*glow,.78)
                end
            end
            previous=xx
        end
        if head then
            ellipse(previous,base-floor(height),1.25,2.1,rr+36,gg+23,bb+7,.83)
        end
    end
end
return M
