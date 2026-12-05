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
        -- Angular dorsal body between two independent nacelles. The ramp
        -- and two landing feet are legible at both hangar and ground scale.
        shape={arm(32,42,66,47,14),ell(59,42,24,16,-.20),ell(75,46,12,10,-.18),
            arm(23,36,46,33,8),arm(20,66,47,62,9),ell(17,38,10,7),ell(15,67,10,8),
            arm(37,48,29,60,9),arm(42,56,37,77,5),arm(66,55,70,69,5),
            arm(32,77,46,77,4),arm(66,69,76,68,4)}
        o=material({.10,.15,.23},{.58,.65,.71},{.46,.79,.92},2,118)
        o.rim_strength=.38
    elseif kind=="ice_fauna" then
        shape={ell(47,54,24,16,-.18),ell(65,49,11,11,-.18),ell(25,60,8,9),
            arm(25,57,14,66,4),arm(31,63,29,76,4),arm(57,60,63,73,4),
            arm(63,55,78,62,3),arm(38,47,38,33,5),arm(48,48,53,28,5),arm(59,47,67,35,4)}
        o=material({.10,.19,.28},{.61,.78,.85},{.53,.91,.97},2,547)
    elseif kind=="suit" then
        -- Broad shell, separated knee pads and a readable backpack at phone scale.
        shape={arm(31,35,36,61,9),ell(37,47,14,24,.10),ell(55,27,13,15),ell(50,49,15,20,.17),
            ell(64,43,9,10,-.31),arm(39,44,32,55,7),arm(32,55,41,61,5),
            arm(64,43,65,56,7),arm(65,56,75,56,5),
            arm(45,63,38,77,7),arm(38,77,34,84,6),
            arm(54,63,61,75,7),arm(61,75,62,83,6),ell(38,86,9,5),ell(66,86,10,5)}
        o=material({.14,.18,.22},{.72,.75,.73},{.82,.91,.93},2,73)
        o.rim_strength=.46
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
                    local canopy=((x-66)/13)^2+((y-39+(x-66)*.21)/5.5)^2
                    local lower=y>56 and x>29 and x<78
                    if lower then r,g,b=math.floor(r*.70),math.floor(g*.78),math.floor(b*.83) end
                    if canopy<1 then
                        local edge=math.max(0,1-math.abs(y-36+(x-66)*.21)*.58)
                        r,g,b=23+math.floor(edge*42),42+math.floor(edge*80),63+math.floor(edge*103)
                    end
                    if x>=12 and x<20 and (math.abs(y-36)<2 or math.abs(y-65)<2) then r,g,b=94,198,236 end
                    if x>29 and x<71 and math.abs(y-53+(x-48)*.14)<.85 then
                        r,g,b=math.floor(r*.57),math.floor(g*.68),math.floor(b*.79)
                    end
                    if x>=47 and x<59 and y>=57 and y<=61 then r,g,b=172,111,58 end
                    if x>=37 and x<=44 and y>=73 and y<=77 then
                        r,g,b=y%2==0 and 192 or 116,y%2==0 and 149 or 85,51
                    end
                    if (x-79)^2+(y-47)^2<4 then r,g,b=204,219,207 end
                elseif kind=="suit" then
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
                    if (x-70)^2+(y-47)^2<7 then r,g,b=163,222,230 end
                elseif (x-42)^2+(y-28)^2<6 or (x-54)^2+(y-28)^2<6 then r,g,b=217,97,46 end
            end
            out[#out+1]=string.char(r,g,b,a)
        end
    end
    return table.concat(out)
end
return M
