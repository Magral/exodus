-- Wind-sculpted snowfields and exposed ice: one RGBA terrain, no extra textures.
local random=require "visual_core.random"
local camera=require "presentation.camera"
local M={}
local floor,abs,sin,cos,min,max=math.floor,math.abs,math.sin,math.cos,math.min,math.max
local function unit(x) return max(0,min(1,x)) end
local function mix(a,b,x) return a+(b-a)*x end
local function rgb(r,g,b) return string.char(floor(unit(r/255)*255+.5),floor(unit(g/255)*255+.5),floor(unit(b/255)*255+.5),255) end

function M.rasterize(world,width,height,checkpoint)
    local rng=random.new(world.seed):fork("exodus.art.glacier.v1")
    local shift=rng:float(0,6)
    local frost=unit((-world.planet.temperature-15)/59)
    local fractures={}
    -- Long glaciers split into shelves, kept away from the unobstructed landing corridor.
    for i=1,7 do
        fractures[i]={x=rng:integer(18,width-18),y=i%2==0 and rng:integer(35,81) or rng:integer(166,230),
            run=rng:integer(54,128), bend=rng:float(-.58,.58), width=rng:integer(3,8), phase=rng:float(0,6)}
    end
    local shelves={}
    local stratification=rng:fork("eridan.ice.shelf.material")
    for _,s in ipairs(world.ice_shelves or {}) do
        local r=s.r*width/1120
        local angle=stratification:float(-.63,.63)
        shelves[#shelves+1]={x=s.x*width/1120,y=height-s.y*height/510,r=r,rr=r*r,inv=1/r,
            ix=cos(angle),iy=sin(angle),band=stratification:float(0,6)}
    end
    local veins={}
    for _,resource in ipairs(world.resources or {}) do
        if resource.vein then
            veins[#veins+1]={x=resource.x*width/1120,y=height-resource.y*height/510,slope=resource.vein}
        end
    end
    local station=world.frozen_station and world.frozen_station.anchor
    local station_x,station_y
    if station then station_x,station_y=station.x*width/1120,height-station.y*height/510 end
    local pixels={}
    for y=0,height-1 do
        if y%5==0 then checkpoint() end
        local depth=y/height
        for x=0,width-1 do
            local wind_y=height*.5+sin(x*.012+shift)*min(15,max(0,x-125)*.17)
            local path=unit(1.35-abs(y-wind_y)/36)
            local broad=sin(x*.024+y*.053+shift)*.62+cos(x*.039-y*.035+shift)*.38
            local layers=sin(x*.034+y*.18+broad*1.6)
            local fine=((x*37+y*39+x*y*13)%31-15)*.39
            local shade=broad*21+layers*(2+5*abs(broad))+fine
            local margin=unit(abs(depth-.5)*1.8)
            local frost_lit=unit(.62+broad*.34-margin*.26)*frost
            local r=mix(126+frost_lit*42,79,path)+shade
            local g=mix(169+frost_lit*39,115,path)+shade
            local b=mix(187+frost_lit*44,137,path)+shade*.72
            local cut,edge=0,0
            for _,f in ipairs(fractures) do
                local t=(x-f.x)/f.run
                if abs(t)<1 then
                    local spine=f.y+(x-f.x)*f.bend+sin(t*9+f.phase)*9+cos(t*20+f.phase)*3
                    local d=y-spine
                    local radius=f.width* (1-abs(t))+.9
                    cut=max(cut,unit((radius-abs(d))*.85))
                    edge=max(edge,unit(1-abs(d-radius-1.6)/2.8)*(1-abs(t)))
                end
            end
            cut,edge=cut*(1-path),edge*(1-path)
            local vignette=1-margin*(.17+.05*abs(x/width-.5))
            r,g,b=mix(r,23,cut)+edge*41,mix(g,78,cut)+edge*38,mix(b,112,cut)+edge*35
            for _,s in ipairs(shelves) do
                local dx,dy=x-s.x,y-s.y
                local d=dx*dx+dy*dy
                if d<s.rr then
                    local u=(dx*s.ix-dy*s.iy)*s.inv
                    local v=(dx*s.iy+dy*s.ix)*s.inv
                    local radial=d/s.rr
                    -- The visible slab has a broken angular crown and a sheared face.
                    -- Frost still marks the full collision footprint; only its material changes.
                    local crown=max(-.68+u*.16, -.84-u*.39)
                    local toe=min(.72+u*.28,.98-u*.56)
                    local side=.84-abs(u+v*.17)
                    local slab=unit(min(side,v-crown,toe-v)*12)
                    local seam=v+u*.27
                    local ledge=-.16+u*.08+max(0,u+.19)*.17
                    local lip=unit(1-abs(seam-ledge)*17)*slab
                    local top=unit((ledge-seam)*15+.36)
                    local plane=u+v*.58>-.12 and .80 or 1.08
                    local grain=sin(seam*25+s.band)
                    local crack=unit(1-abs(u+.25+max(0,v+.23)*.46)*24)*slab
                    local snow=unit((crown+.20-v)*10)*slab
                    local face=plane*(20+grain*7)+shade*.22
                    local r_ice=mix(28+face,111+face,top)+snow*51+lip*20-crack*24
                    local g_ice=mix(68+face,156+face,top)+snow*36+lip*31-crack*33
                    local b_ice=mix(101+face,175+face,top)+snow*33+lip*36-crack*33
                    local ground=unit((1-radial)*9)
                    local packed=ground*(1-slab)
                    r=mix(mix(r,89+shade*.36,packed*.66),r_ice,slab)
                    g=mix(mix(g,135+shade*.36,packed*.66),g_ice,slab)
                    b=mix(mix(b,162+shade*.36,packed*.66),b_ice,slab)
                elseif d<(s.r+3)^2 then
                    -- A narrow decorative contact shadow is not a collider.
                    local border=(s.r+3)^2
                    local shadow=unit((border-d)/(border-s.rr))*.44*unit((dx+dy)*s.inv*.33+.45)
                    r,g,b=r*(1-shadow*.50),g*(1-shadow*.36),b*(1-shadow*.26)
                end
            end
            for _,vein in ipairs(veins) do
                local dx=x-vein.x
                if abs(dx)<22 then
                    -- Fractured mineral in the snow: dark channel, faceted chips
                    -- and an illuminated lip. No change to pickup coordinates.
                    local dy=y-vein.y-dx*vein.slope-sin(dx*.34)*1.8
                    local along=unit(1-abs(dx)/22)
                    local seam=along*unit(1-abs(dy)/4.8)
                    local cut=along*unit(1-abs(dy-1.6)/6.2)*.75
                    local lip=along*unit(1-abs(dy+3.1)/1.8)
                    local shard=(dx+dy*.71)%5.2
                    local facet=shard<1.6 and .98 or (shard<3.7 and .60 or .32)
                    local core=seam*unit(1-abs(dy+.45)/2.5)
                    r=mix(r,29,cut)+lip*20
                    g=mix(g,68,cut)+lip*27
                    b=mix(b,91,cut)+lip*29
                    r=mix(r,40+facet*94,seam)+core*12
                    g=mix(g,123+facet*105,seam)+core*12
                    b=mix(b,153+facet*90,seam)+core*9
                end
            end
            if station and abs(x-station_x)<34 and abs(y-station_y)<22 then
                local dx,dy=x-station_x,y-station_y
                local flank=abs(dx+dy*.40)
                local inward=dy>=-13 and dy<=7 and flank<22+dy*.25
                local sweep=abs(dx*.83+dy*.31)
                if inward then
                    local metal=98+unit((5-dy)/15)*41+shade*.31
                    r,g,b=metal*.58,metal*.85,metal*.98
                    local top=dy<-4
                    if top then
                        local groove=(dy+dx*.38)%4.8
                        if groove<.59 then r,g,b=r*.72,g*.78,b*.81 end
                        if flank<6 and dy<-7 then r,g,b=104,160,169 end
                        if dy<-10+sin(dx*.10)*1.7 then r,g,b=r+26,g+23,b+19 end
                    end
                    if dy>1 and sweep<8 then
                        r,g,b=23,53,64
                        if sweep>5.7 or dy<2.8 then r,g,b=70,156,170 end
                    end
                    if dy>=-3 and dy<=-1 and flank>11 and flank<16 then r,g,b=92,214,224 end
                    if dy>5 or flank>20+dy*.25 then r,g,b=r*.66,g*.75,b*.81 end
                elseif abs(dx+dy*.36)<27 and dy>2 and dy<17 then
                    local shadow=unit((17-dy)/11)*.38
                    r,g,b=r*(1-shadow),g*(1-shadow),b*(1-shadow*.81)
                end
            end
            pixels[#pixels+1]=rgb(r*vignette,g*vignette,b*vignette)
        end
    end
    return camera.warp(pixels,width,height,checkpoint)
end
return M
