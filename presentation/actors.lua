-- Shared volume renderer; EXODUS owns the silhouettes and their material palettes.
local volume=require "visual_core.volume_sprite"
local M={size=96}
local function ell(x,y,rx,ry,angle)
    return {x=x,y=y,rx=rx,ry=ry,angle=angle}
end
local function arm(x1,y1,x2,y2,r)
    return {kind="capsule",x1=x1,y1=y1,x2=x2,y2=y2,radius=r}
end
local function material(lo,hi,rim,blend,seed)
    return {low_color=lo,high_color=hi,rim_color=rim,depth=20,bevel=12,blend=blend,
        seed=seed,ambient=.38,specular=.34,gloss=19,rim_strength=.30,roughness=.13,
        light_x=-.60,light_y=-.72,light_z=.79}
end
function M.rasterize(kind)
    local shape,o
    if kind=="ship" then
        local prow=ell(48,38,19,32)
        shape={prow,ell(24,56,10,26,-.21),ell(72,56,10,26,.21),arm(23,54,73,54,9),ell(48,59,19,24)}
        o=material({.12,.20,.23},{.52,.62,.65},{.39,.79,.78},3,118)
    elseif kind=="suit" then
        shape={ell(48,31,14,15),ell(48,54,17,22),arm(31,48,27,64,7),arm(65,49,69,61,7),
            arm(40,67,39,83,7),arm(55,67,56,81,7)}
        o=material({.30,.27,.20},{.91,.80,.59},{.86,.94,.96},3,73)
    else
        shape={ell(48,49,18,24),ell(49,33,13,12),ell(46,66,14,16)}
        for side=-1,1,2 do
            for i=0,2 do
                local y=34+i*14
                shape[#shape+1]=arm(48+side*12,y,48+side*(28+i%2*4),y-6,5)
                shape[#shape+1]=arm(48+side*(28+i%2*4),y-6,48+side*(38-i*2),y+9,3)
            end
        end
        o=material({.22,.11,.08},{.57,.29,.17},{.89,.43,.27},3,281)
    end
    local pixels=volume.generate(M.size,M.size,shape,o)
    local out={}
    for y=0,M.size-1 do
        for x=0,M.size-1 do
            local i=(y*M.size+x)*4+1
            local r,g,b,a=pixels:byte(i,i+3)
            if a>0 then
                if kind=="ship" then
                    if ((x-48)/9)^2+((y-28)/15)^2<1 then r,g,b=math.floor(r*.42),math.floor(g*.78),math.floor(b*.84) end
                    if y>62 and y<74 and (math.abs(x-24)<3 or math.abs(x-72)<3) then r,g,b=83,214,220 end
                    if y>=45 and y<48 and math.abs(x-48)<18 then r,g,b=109,127,124 end
                elseif kind=="suit" then
                    if ((x-48)/10)^2+((y-28)/7)^2<1 then r,g,b=54+x%4*3,128+math.floor(x/4),177 end
                    if math.abs(x-48)<3 and y>44 and y<57 then r,g,b=88,195,198 end
                elseif (x-42)^2+(y-28)^2<6 or (x-54)^2+(y-28)^2<6 then r,g,b=217,97,46 end
            end
            out[#out+1]=string.char(r,g,b,a)
        end
    end
    return table.concat(out)
end
return M
