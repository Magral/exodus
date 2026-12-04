-- Shared volume renderer; EXODUS owns the silhouettes and their material palettes.
local volume=require "visual_core.volume_sprite"
local shadow=require "visual_core.shadow"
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
    if kind=="ground_shadow" then
        return shadow.generate(M.size,M.size,{radius_x=.48,radius_y=.40,softness=.70,
            opacity=.82,color={r=.004,g=.011,b=.012}})
    end
    local shape,o
    if kind=="cargo_mineral" or kind=="cargo_metal" or kind=="cargo_flora" then
        if kind=="cargo_mineral" then
            shape={arm(44,63,38,26,10),arm(49,62,54,30,9),arm(59,64,69,44,7),ell(48,64,29,9)}
            o=material({.06,.23,.26},{.42,.82,.83},{.56,.90,.93},2,477)
        elseif kind=="cargo_metal" then
            shape={arm(29,55,64,36,13),arm(38,63,66,54,12),ell(56,58,14,9,-.35)}
            o=material({.23,.15,.09},{.73,.54,.29},{.87,.70,.42},2,419)
        else
            shape={ell(44,53,13,23,-.52),ell(58,47,10,19,.58),ell(62,61,17,8,-.52),
                arm(35,71,59,46,5)}
            o=material({.12,.22,.11},{.52,.74,.28},{.69,.82,.39},2,413)
        end
        return volume.generate(M.size,M.size,shape,o)
    elseif kind=="ship" then
        shape={ell(54,48,30,17,-.16),ell(65,49,22,12,-.16),
            ell(25,36,13,9,-.35),ell(22,61,15,9,-.18),
            arm(24,47,52,55,10),arm(35,68,46,74,5),arm(65,60,74,67,4)}
        o=material({.13,.19,.23},{.53,.61,.66},{.39,.78,.76},3,118)
    elseif kind=="ice_fauna" then
        shape={ell(47,54,24,16,-.18),ell(65,49,11,11,-.18),ell(25,60,8,9),
            arm(25,57,14,66,4),arm(31,63,29,76,4),arm(57,60,63,73,4),
            arm(63,55,78,62,3),arm(38,47,38,33,5),arm(48,48,53,28,5),arm(59,47,67,35,4)}
        o=material({.10,.19,.28},{.61,.78,.85},{.53,.91,.97},2,547)
    elseif kind=="suit" then
        shape={ell(38,47,13,22,.20),ell(55,27,13,15),ell(50,49,15,20,.17),
            arm(38,43,32,55,7),arm(32,55,42,61,5),arm(61,42,65,56,7),
            arm(65,56,75,56,5),arm(45,63,38,77,7),arm(38,77,34,84,6),
            arm(54,63,61,75,7),arm(61,75,62,83,6),ell(38,86,9,5),ell(66,86,10,5)}
        o=material({.12,.16,.19},{.69,.75,.73},{.82,.91,.93},2,73)
        o.rim_strength=.45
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
                    if ((x-65)/15)^2+((y-43+(x-65)*.17)/5.5)^2<1 then
                        r,g,b=math.floor(r*.35),math.floor(g*.65),math.floor(b*.78)
                    end
                    if x>=12 and x<21 and (math.abs(y-36)<2 or math.abs(y-61)<2) then r,g,b=82,197,196 end
                    if x>29 and x<72 and math.abs(y-55+(x-48)*.17)<1.05 then
                        r,g,b=math.floor(r*.72),math.floor(g*.79),math.floor(b*.81)
                    end
                    if (x-78)^2+(y-51)^2<3.3 then r,g,b=199,207,167 end
                elseif kind=="suit" then
                    if x<43 and y>36 and y<62 then
                        r,g,b=math.floor(r*.50),math.floor(g*.64),math.floor(b*.69)
                    end
                    if ((x-59)/8.5)^2+((y-26+(x-59)*.10)/6.7)^2<1 then
                        r,g,b=27+math.floor((x-51)*2),53+math.floor((x-51)*3),72+math.floor((x-51)*4)
                        if y<24 then r,g,b=70,140,163 end
                    end
                    if (x-38)^2+(y-44)^2<8 or (x-65)^2+(y-43)^2<5 then r,g,b=103,208,210 end
                    if x>45 and x<58 and y>=57 and y<=60 then r,g,b=164,115,63 end
                    if y>=80 then r,g,b=math.floor(r*.66),math.floor(g*.64),math.floor(b*.61) end
                elseif kind=="ice_fauna" then
                    if (x-70)^2+(y-47)^2<7 then r,g,b=163,222,230 end
                elseif (x-42)^2+(y-28)^2<6 or (x-54)^2+(y-28)^2<6 then r,g,b=217,97,46 end
            end
            out[#out+1]=string.char(r,g,b,a)
        end
    end
    return table.concat(out)
end
return M
