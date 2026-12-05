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

function M.draw(paint,ellipse,x,y,size,depth,seed,weathered)
    local jitter=(seed%11-5)*.045
    local h=size*(.46+jitter*.17)
    local w=size*.53
    local v={
        {x-w,y-h*.28}, {x-w*.69,y-h*.99}, {x+w*(.19+jitter),y-h*1.16},
        {x+w,y-h*.58}, {x+w*.74,y+h*.09}, {x-w*.29,y+h*.17}
    }
    ellipse(x+w*.16,y+1,w*1.32,h*.49,9,16,14,.91)
    local peak={x+w*jitter,y-h*.72}
    local faces=weathered and {86,134,115,67,48,70} or {78,103,87,57,51,65}
    for i=1,#v do
        triangle(paint,peak,v[i],v[i%#v+1],faces[i]*(.76+depth*.32),seed)
    end
end

-- Stepped slabs share the existing rock palette. Surface cracks flow along
-- faces, and lower debris stays at the base instead of floating above it.
function M.bank(paint,ellipse,x,y,size,seed,facing)
    ellipse(x+4,y+1,size*.80,size*.26,12,23,17,.92)
    ellipse(x+size*.25,y+3,size*.48,size*.18,82,82,41,.40)
    M.draw(paint,ellipse,x-facing*size*.30,y-size*.17,size*.92,1,seed,true)
    M.draw(paint,ellipse,x+facing*size*.27,y-size*.04,size*.80,1,seed+7,true)
    M.draw(paint,ellipse,x-facing*size*.48,y+size*.10,size*.38,1,seed+19)
    M.draw(paint,ellipse,x+facing*size*.59,y+size*.10,size*.35,1,seed+31)
    for i=1,16 do
        local f=(i*17+seed)%29/29
        local xx=x+(f-.5)*size*1.52
        local yy=y+size*(.09+(i*11+seed)%13*.012)
        local span=1+(i*3+seed)%4
        ellipse(xx,yy,span+1,1.9,15,23,16,.48)
        ellipse(xx,yy-1,span,1.1,98+i%5*6,97+i%3*8,63,.68)
    end
end

return M
