-- Eridan slate: draw chipped facets and moss into the sector's existing terrain.
local M={}
local floor,min,max,sin,abs=math.floor,math.min,math.max,math.sin,math.abs

local function triangle(paint,a,b,c,light,salt)
    local ax,ay,bx,by,cx,cy=a[1],a[2],b[1],b[2],c[1],c[2]
    local div=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
    if abs(div)<.01 then return end
    for y=floor(min(ay,by,cy)),floor(max(ay,by,cy)) do
        for x=floor(min(ax,bx,cx)),floor(max(ax,bx,cx)) do
            local u=((by-cy)*(x-cx)+(cx-bx)*(y-cy))/div
            local v=((cy-ay)*(x-cx)+(ax-cx)*(y-cy))/div
            if u>=0 and v>=0 and u+v<=1 then
                local stratum=sin(x*.27+y*1.04+salt*.61)
                local fleck=(x*37+y*17+salt*13)%19-9
                local ridge=min(u,v,1-u-v)<.085 and light>80 and 6 or 0
                local grain=4.5*stratum+fleck*.55+ridge
                local moss=max(0,sin(x*.21-y*.39+salt*.83)+.39*stratum-.57)
                paint(x,y,light+grain-moss*29,light+grain+2+moss*4,
                    light+grain*.8+1-moss*27,.98)
            end
        end
    end
end

function M.draw(paint,ellipse,x,y,size,depth,seed)
    local jitter=(seed%11-5)*.045
    local h=size*(.46+jitter*.17)
    local w=size*.53
    local v={
        {x-w,y-h*.28}, {x-w*.69,y-h*.99}, {x+w*(.19+jitter),y-h*1.16},
        {x+w,y-h*.58}, {x+w*.74,y+h*.09}, {x-w*.29,y+h*.17}
    }
    ellipse(x+w*.16,y+1,w*1.32,h*.49,9,16,14,.91)
    local peak={x+w*jitter,y-h*.72}
    local faces={78,103,87,57,51,65}
    for i=1,#v do
        triangle(paint,peak,v[i],v[i%#v+1],faces[i]*(.76+depth*.32),seed)
    end
end

return M
