-- Shared volume renderer; EXODUS owns the silhouettes and their material palettes.
local volume=require "visual_core.volume_sprite"
local shadow=require "visual_core.shadow"
local lander=require "presentation.lander"
local M={size=96}
local function byte(v) return math.floor(math.max(0,math.min(255,v))+.5) end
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
    if kind=="ship" then return lander.rasterize(M.size) end
    if kind=="ground_shadow" then
        return shadow.generate(M.size,M.size,{radius_x=.48,radius_y=.40,softness=.70,
            opacity=.82,color={r=1,g=1,b=1}})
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
    elseif kind=="ice_fauna" then
        shape={ell(47,54,24,16,-.18),ell(65,49,11,11,-.18),ell(25,60,8,9),
            arm(25,57,14,66,4),arm(31,63,29,76,4),arm(57,60,63,73,4),
            arm(63,55,78,62,3),arm(38,47,38,33,5),arm(48,48,53,28,5),arm(59,47,67,35,4)}
        o=material({.10,.19,.28},{.61,.78,.85},{.53,.91,.97},2,547)
    elseif kind=="forest_sentinel" then
        -- Low, broad territorial animal. The larger front appendages and
        -- shield-like thorax distinguish it from the long-legged stalker.
        shape={ell(48,51,25,24),ell(48,32,14,13),ell(48,68,17,13),
            ell(25,41,12,15,-.28),ell(71,41,12,15,.28),
            arm(25,40,13,28,8),arm(13,28,10,19,5),
            arm(71,40,83,28,8),arm(83,28,86,19,5),
            arm(29,60,14,69,6),arm(14,69,17,81,4),
            arm(67,60,82,69,6),arm(82,69,79,81,4),
            arm(38,70,30,83,5),arm(58,70,66,83,5)}
        o=material({.14,.15,.09},{.51,.61,.32},{.72,.77,.44},3,287)
        o.rim_strength=.36
    elseif kind=="suit" then
        -- Broad shell, separated knee pads and a readable backpack at phone scale.
        shape={arm(31,35,36,61,9),ell(37,47,14,24,.10),ell(55,27,13,15),ell(50,49,15,20,.17),
            ell(64,43,9,10,-.31),arm(39,44,32,55,7),arm(32,55,41,61,5),
            arm(64,43,65,56,7),arm(65,56,75,56,5),
            arm(45,63,38,77,7),arm(38,77,34,84,6),
            arm(54,63,61,75,7),arm(61,75,62,83,6),ell(38,86,9,5),ell(66,86,10,5)}
        o=material({.14,.18,.22},{.72,.75,.73},{.82,.91,.93},2,73)
        o.rim_strength=.46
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
                if kind=="suit" then
                    local backpack=x<42 and y>32 and y<61
                    local elbow=(x-65)^2+(y-55)^2<29 or (x-32)^2+(y-55)^2<20
                    local knee=(x-37)^2+(y-75)^2<29 or (x-61)^2+(y-74)^2<28
                    local armor=((x-53)/10)^2+((y-46+(x-52)*.13)/8.3)^2<1
                    local glass=((x-59)/9.3)^2+((y-26+(x-59)*.10)/6.7)^2<1
                    if backpack or elbow or knee or y>=80 then
                        r,g,b=math.floor(r*.49),math.floor(g*.62),math.floor(b*.68)
                    end
                    if armor then
                        local edge=math.max(0,1-math.abs(y-41+(x-52)*.13)*.75)
                        r,g,b=math.floor(r*.87+edge*29),math.floor(g*.94+edge*33),math.floor(b*.99+edge*37)
                    end
                    if glass then
                        r,g,b=23+math.floor((x-50)*2),44+math.floor((x-50)*3),63+math.floor((x-50)*3)
                        if y<24 then r,g,b=62,131,166 end
                        if x>=58 and y<=22 then r,g,b=130,190,205 end
                    end
                    if ((x-63)/4.2)^2+((y-41)/3.3)^2<1 then r,g,b=207,136,54 end
                    if x>=32 and x<36 and y>=39 and y<46 then r,g,b=104,205,192 end
                    if x>=29 and x<34 and y>=48 and y<52 then r,g,b=192,133,61 end
                    if x>45 and x<58 and y>=57 and y<=60 then r,g,b=168,126,69 end
                elseif kind=="ice_fauna" then
                    -- Overlapping ice-armour plates, a darker flexible underside
                    -- and recessed seams. All colour changes stay inside the
                    -- existing volume coverage; no extra texture or glow nodes.
                    local u=(x-47)/24
                    local v=(y-54+(x-47)*.18)/16
                    if u*u+v*v<1 then
                        local seam=math.abs((x+y*.22+1)%10-1)
                        if v>.35 then
                            r,g,b=r*.63,g*.71,b*.78
                        elseif seam<1 then
                            r,g,b=r*.54,g*.64,b*.72
                        elseif seam<2.1 then
                            r,g,b=r*.84+24,g*.91+22,b*.91+22
                        else
                            local facet=(x+y*.22)%10/10
                            r,g,b=r*(.86+.15*facet),g*(.90+.13*facet),b*(.94+.10*facet)
                        end
                    elseif y>63 then
                        r,g,b=r*.72,g*.79,b*.84
                    end
                    -- Eye is a tiny local accent rather than a full-body glow.
                    if (x-70)^2+(y-47)^2<7 then r,g,b=163,222,230 end
                    if (x-70)^2+(y-47)^2<2 then r,g,b=210,240,243 end
                elseif kind=="forest_sentinel" then
                    local u=(x-48)/25
                    local v=(y-51)/24
                    if u*u+v*v<1 then
                        local seam=math.abs((y+u*u*7)%11-1)
                        local ridge=math.max(0,1-math.abs(u)*4)
                        if seam<1.1 then r,g,b=r*.46,g*.52,b*.48
                        elseif seam<2.3 then r,g,b=r+27,g+31,b+16
                        else r,g,b=r*(.89+ridge*.16),g*(.90+ridge*.14),b*(.91+ridge*.10) end
                    elseif y>64 then r,g,b=r*.60,g*.65,b*.60 end
                    if (x-42)^2+(y-28)^2<6 or (x-54)^2+(y-28)^2<6 then r,g,b=211,166,69 end
                else
                    -- Forest chitin: a central dorsal ridge, curved transverse
                    -- plates and darker articulated limbs; the warm base is
                    -- preserved so the creature separates from green vegetation.
                    local u=(x-48)/18
                    local v=(y-49)/24
                    if u*u+v*v<1 then
                        local seam=math.abs((y+u*u*5)%9-1)
                        local ridge=math.max(0,1-math.abs(u)*3.2)
                        if seam<.9 then
                            r,g,b=r*.52,g*.52,b*.56
                        elseif seam<2 then
                            r,g,b=r*.90+27,g*.87+16,b*.85+9
                        else
                            r,g,b=r*(.90+ridge*.14),g*(.91+ridge*.12),b*(.92+ridge*.10)
                        end
                    elseif math.abs(x-48)>17 then
                        r,g,b=r*.65,g*.69,b*.70
                    end
                    if (x-42)^2+(y-28)^2<6 or (x-54)^2+(y-28)^2<6 then r,g,b=217,97,46 end
                end
            end
            out[#out+1]=string.char(byte(r),byte(g),byte(b),a)
        end
    end
    return table.concat(out)
end
return M
