-- Eridan IV's art layer. No simulation objects or RNG streams are modified.
local random = require "visual_core.random"
local noise = require "visual_core.noise"
local nature = require "visual_core.procedural_nature"
local camera = require "presentation.camera"
local landmarks = require "presentation.landmarks"
local tall_tree = require "presentation.canopy"
local outcrops = require "presentation.outcrops"
local understory = require "presentation.understory"
local fungal_grove = require "presentation.fungal_grove"
local glacier = require "presentation.glacier"
local M = { width = 560, height = 255 }
local floor, min, max, abs, sin, sqrt = math.floor, math.min, math.max, math.abs, math.sin, math.sqrt
local function unit(x) return max(0, min(1, x)) end
local function lerp(a,b,t) return a+(b-a)*t end
local function channel(x) return floor(max(0,min(255,x))+.5) end
local function trail(x,seed)
    -- Clear route from the landing pad to the guaranteed pickup, then into the forest.
    local u=max(0,x-125)
    return 127 + sin(u*.017)*min(15,u*.10) + sin(u*.009+seed%11)*min(11,u*.08)
end
local function field(seed,w,h,checkpoint)
    local f={}
    for y=0,h do
        if y%5==0 then checkpoint() end
        for x=0,w do
            f[y*(w+1)+x+1]=noise.fbm(x*.46,y*.46,seed,{octaves=3,persistence=.62})
        end
    end
    return function(x,y)
        local ix,iy=floor(x),floor(y)
        local dx,dy=x-ix,y-iy
        local i=iy*(w+1)+ix+1
        return lerp(lerp(f[i],f[i+1],dx),lerp(f[i+w+1],f[i+w+2],dx),dy)
    end
end
local function blend(p,i,r,g,b,a)
    local R,G,B=p[i]:byte(1,3)
    p[i]=string.char(channel(lerp(R,r,a)),channel(lerp(G,g,a)),channel(lerp(B,b,a)),255)
end
local function shade_ellipse(p,cx,cy,rx,ry,r,g,b,alpha)
    for y=max(0,floor(cy-ry)),min(M.height-1,floor(cy+ry)) do
        for x=max(0,floor(cx-rx)),min(M.width-1,floor(cx+rx)) do
            local q=((x-cx)/rx)^2+((y-cy)/ry)^2
            if q<1 then blend(p,y*M.width+x+1,r,g,b,alpha*(1-q)^2) end
        end
    end
end
local function stamp(p,sprite,sw,sh,cx,base,size,tint,mirror,depth,light)
    local x0,y0=floor(cx-size*.5),floor(base-size*.81)
    for dy=0,size-1 do
        local y=y0+dy
        if y>=0 and y<M.height then
            local offset=floor(dy*sh/size)*sw
            for dx=0,size-1 do
                local x=x0+dx
                if x>=0 and x<M.width then
                    local sx=floor(dx*sw/size)
                    local i=(offset+(mirror and sw-1-sx or sx))*4+1
                    local r,g,b,a=sprite:byte(i,i+3)
                    if a>0 then
                        -- Cool distance haze and warmer lit crowns keep the trail readable.
                        local crown=unit((.76-dy/size)*1.6)*light
                        local haze=(1-depth)^2*.33
                        blend(p,y*M.width+x+1,lerp(r*tint+crown*25,48,haze),
                            lerp(g*tint+crown*20,68,haze),
                            lerp(b*tint+crown*9,67,haze),a/255)
                    end
                end
            end
        end
    end
end
local function clear_ground(w,x,y,radius)
    local function near(obj,r)
        return (obj.x-x*2)^2+(obj.y-(M.height-y)*2)^2<r*r
    end
    if near(w.ship,radius+65) then return false end
    for _,obj in ipairs(w.resources) do if near(obj,radius+24) then return false end end
    return true
end
function M.landmark_positions(w,seed)
    seed=seed or random.new(w.seed):fork("exodus.art.eridan.surface.v1"):integer(1,2147483646)
    return landmarks.compose(function(x,y,r)
        return clear_ground(w,x,y,r)
    end,seed)
end
function M.rasterize(w, checkpoint)
    checkpoint=checkpoint or function() end
    if w.planet and w.planet.biome=="frozen" then return glacier.rasterize(w,M.width,M.height,checkpoint) end
    local rng=random.new(w.seed):fork("exodus.art.eridan.surface.v1")
    local seed=rng:integer(1,2147483646)
    local hills=field(seed,30,15,checkpoint)
    local canopy=field(rng:integer(1,2147483646),18,10,checkpoint)
    local pixels={}
    local scene_rng=rng:fork("landmarks")
    local arch_x,arch_y,basin_x,basin_y,compact_arch=M.landmark_positions(w,seed)
    local function frames_landmark(x,y,size)
        -- Tall crowns cannot cover the visible portal or the lip of the falls.
        local top=y-size*.81
        return (arch_x and abs(x-arch_x)<45+size*.42 and y>arch_y-70 and top<arch_y+8)
            or (abs(x-(basin_x-29))<20+size*.42 and y>basin_y-54 and top<basin_y+6)
    end
    checkpoint()
    local trail_y={}
    for x=0,M.width-1 do trail_y[x]=trail(x,seed) end
    -- Broken canopy openings project oblique pools across the trail. Keep
    -- their centres in world/texture space, not relative to the camera.
    local sky=rng:fork("eridan.trail.sky.v1")
    local openings={}
    for i,base in ipairs({125,257,380,518}) do
        openings[i]={x=base+sky:integer(-19,19),width=sky:integer(26,42)}
    end
    for y=0,M.height-1 do
        if y%5==0 then checkpoint() end
        local fy=y*14/M.height
        local shadow_shift=(100-y)*.68
        for x=0,M.width-1 do
            local fx=x*29/M.width
            local relief=hills(fx,fy)
            local grade=hills(fx+.035,fy+.11)-relief
            local leaf=canopy(x*17/M.width,y*9/M.height)
            local pebble=(rng:next_integer()-1)/2147483646
            local grain=(pebble-.5)*8 + sin(x*.41+y*.67+relief*16)*2
            local rut=abs(y-trail_y[x]+(relief-.5)*32)
            local path=unit((30-rut)*.057)
            local flood=unit((.38-relief)*9)*unit((rut-14)*.09)
            local shaft=unit(1-abs(x*.64+y-232)/105)*unit((leaf-.31)*1.6)
            local edge=unit((abs(y-125)-40)/110)
            local distance=1-fy/14
            local haze=distance*distance*(1-path*.32)
            local clearing=unit(1-abs(x*.57+y-240)/92)*(.45+.55*path)
            local canopy_shade=unit((leaf-.52)*4)*unit((rut-15)/68)
            local stain=unit((.46-leaf)*2.8)*unit((rut-23)/36)
            local shade=grade*220+grain+(relief-.5)*53+stain*15-canopy_shade*19-edge*8
            local glint=pebble>.988 and 12 or 0
            local vignette=1-(((x-285)/385)^2+((y-124)/240)^2)*.37
            local r=lerp(lerp(33,76,path),25,flood)
            local g=lerp(lerp(49,67,path),44,flood)
            local b=lerp(lerp(39,51,path),46,flood)
            -- Damp, shaded ground and warm exposed shoulders use the same height field.
            local moss=unit((leaf+.31*relief-.56)*5)*unit((rut-15)/45)*(1-flood*.7)
            local stone_dust=unit((relief-.45)*4)*unit(1-abs(rut-22)/14)
            -- Moss encroaches unevenly from both shoulders. Exposed soil
            -- catches breaks in the canopy; the same light reveals the grain.
            local patch=unit((leaf+.8*relief-.79)*3.9)
            local tread=unit((33-rut)/26)
            local warm=tread*(.21+shaft*.79)*(.45+.55*patch)
            local damp=tread*unit((.48-relief)*6)*(.35+canopy_shade)
            local tuft=unit((leaf+.48*relief-.62)*9)*unit(1-abs(rut-27)/13)
            local grit=grain*(.62+warm*1.35)
            r,g,b=r+moss*11+stone_dust*19+warm*64-damp*33+grit,
                g+moss*18+stone_dust*12+warm*35-damp*14+tuft*17+grit,
                b-moss*4+stone_dust*5+warm*13+damp*3-tuft*6+grit
            if rut<47 then
                local across=x+shadow_shift
                local opening=0
                for _,gap in ipairs(openings) do
                    opening=max(opening,unit(1-abs(across-gap.x)/gap.width))
                end
                -- Project the canopy toward the trail rather than tinting a
                -- fixed stripe. Shoulder moss softens and breaks the edges.
                local projected=canopy((x*.92+18)*17/M.width,(y*.87+11)*9/M.height)
                local dapple=unit((projected-.36)*2.9)
                local spill=unit((47-rut)/28)*(1-flood*.6)
                local direct=opening*(.33+.67*dapple)*spill
                local diffuse=(1-opening)*spill*(.30+.70*(1-dapple))
                local micro=grade*160+grain*.60
                r=r+direct*(52+micro)-diffuse*12
                g=g+direct*(41+micro)-diffuse*9
                b=b+direct*(19+micro)+diffuse*2
            end
            pixels[#pixels+1]=string.char(channel((r+shade+glint+shaft*38+clearing*13+haze*7)*vignette),
                channel((g+shade+glint+shaft*25+clearing*9+haze*16)*vignette),
                channel((b+shade+glint+shaft*11+clearing*4+haze*22)*vignette),255)
        end
    end
    -- Scatter small stones into the same opaque ground.
    for i=1,680 do
        if i%170==1 then checkpoint() end
        local x,y=rng:integer(2,M.width-2),rng:integer(2,M.height-2)
        local spread=rng:integer(1,4)
        local lit=rng:float(.18,.48)
        shade_ellipse(pixels,x+1,y+1,spread+1,2.1,14,20,19,lit)
        shade_ellipse(pixels,x,y,spread,1.3,103,109,91,lit)
    end
    -- Flat gravel and broken slate catch grazing light on the shoulders.
    -- They have no collision and use a separate stream from flora and POIs.
    local gravel=rng:fork("eridan.trail.debris.v1")
    for clump=1,52 do
        if clump==27 then checkpoint() end
        local x=gravel:integer(13,M.width-13)
        local side=clump%2==0 and 1 or -1
        local y=floor(trail_y[x])+side*gravel:integer(15,35)
        if clear_ground(w,x,y,8) then
            local light=unit((y-77)/96)
            for i=1,gravel:integer(3,8) do
                local sx,sy=x+gravel:integer(-11,11),y+gravel:integer(-4,4)
                local rx=gravel:integer(1,5)*(.65+.35*light)
                local ry=rx*.43+.45
                local value=gravel:integer(5,28)+light*20
                shade_ellipse(pixels,sx+.8,sy+.6,rx+1.4,ry+1,19,25,20,.72)
                shade_ellipse(pixels,sx,sy,rx,ry,88+value,92+value,69+value,.72)
                shade_ellipse(pixels,sx-.6,sy-.5,max(1,rx*.74),max(1,ry*.68),150+value,147+value,116+value,.53)
            end
        end
    end
    local function paint(x,y,r,g,b,opacity)
        if x>=0 and x<M.width and y>=0 and y<M.height then blend(pixels,y*M.width+x+1,r,g,b,opacity) end
    end
    local function ellipse(x,y,rx,ry,r,g,b,alpha)
        shade_ellipse(pixels,x,y,rx,ry,r,g,b,alpha)
    end
    local samples={}
    for i=1,3 do
        local n=rng:integer(1,2147483646)
        for _,kind in ipairs({"tree","fern","mushroom"}) do
            checkpoint()
            if kind=="tree" then samples[kind..i]=tall_tree.rasterize(n,checkpoint)
            else samples[kind..i]=nature.rasterize(kind,n,96,96,{palette="forest"}) end
        end
        checkpoint()
        samples["rosette"..i]=understory.rasterize(n,i==3)
    end
    -- Two distant canopy layers extend behind the existing cliffs. The
    -- apparent tree line is irregular, with clear gaps at the route and POIs.
    -- Reuse the current tree samples and keep this stream separate from props.
    local distant=rng:fork("eridan.ravine.canopy.v1")
    for band=1,2 do
        checkpoint()
        for cell=0,30 do
            local x=cell*19+distant:integer(-9,9)
            local sway=sin(x*.024+seed%9)*9+sin(x*.055+.7)*4
            local y=floor((band==1 and 54 or 82)+sway+distant:integer(-9,9))
            local size=band==1 and distant:integer(25,42) or distant:integer(30,53)
            if x>=0 and x<M.width and trail_y[x]-y>24 and
                not frames_landmark(x,y,size) and clear_ground(w,x,y,size*.82) then
                local variant=distant:integer(1,3)
                local tint=(band==1 and .45 or .65)+distant:float(0,.15)
                local depth=band==1 and .08 or .29
                local light=unit(1-abs(x*.64+y-232)/85)*(band==1 and .22 or .48)
                ellipse(x,y,size*.43,size*.13,20,37,30,band==1 and .18 or .32)
                stamp(pixels,samples["tree"..variant],tall_tree.size,tall_tree.size,
                    x,y,size,tint,cell%2==0,depth,light)
            end
        end
    end
    checkpoint()
    landmarks.escarpment(paint,ellipse,basin_x,basin_y,scene_rng:fork("distant-escarpment.v1"),
        function(x,y,r) return clear_ground(w,x,y,r) end,checkpoint)
    checkpoint()
    local water=landmarks.basin(paint,ellipse,basin_x,basin_y,scene_rng,checkpoint)
    checkpoint()
    -- Give the ruin its own visual stream; changing masonry does not move water.
    if arch_x then landmarks.arch(paint,ellipse,arch_x,arch_y,scene_rng:fork("masonry"),compact_arch) end
    -- Scatter low silhouettes along both shoulders, keeping the trail centre,
    -- the portal, the falls and the guaranteed first pickup clear.
    local grass=rng:fork("eridan.trail.meadow.v1")
    for group=1,36 do
        local x=grass:integer(43,M.width-22)
        local side=group%2==0 and 1 or -1
        local y=floor(trail_y[x])+side*grass:integer(19,46)
        local size=grass:integer(9,21)
        local near_water=((x-basin_x)/116)^2+((y-basin_y+15)/62)^2<1
        if not near_water and not frames_landmark(x,y,size*1.45) and clear_ground(w,x,y,size*1.35) then
            local light=unit(1-abs(x*.64+y-232)/100)*.70+.14
            understory.trail_clump(paint,ellipse,x,y,size,light,grass:fork("clump."..group))
        end
    end
    local props={}
    for i=1,372 do
        local x,y=rng:integer(5,M.width-5),rng:integer(2,M.height-2)
        local t=abs(y-trail_y[x])
        local selector=rng:float()
        local kind=selector<.16 and "tree" or selector<.91 and "fern" or "mushroom"
        local size=kind=="tree" and rng:integer(24,62) or kind=="mushroom" and rng:integer(17,44) or rng:integer(10,31)
        local depth=unit((y-10)/(M.height-20))
        size=max(8,floor(size*(.62+depth*.69)+.5))
        local at_ruin=arch_x and abs(x-arch_x)<63 and y>arch_y-73 and y<arch_y+14
        local in_water=((x-basin_x)/101)^2+((y-basin_y+14)/47)^2<1
        if t>(kind=="tree" and 45 or 23) and not at_ruin and not in_water and not frames_landmark(x,y,size) and clear_ground(w,x,y,size*.8) then
            local sample=rng:integer(1,3)
            local tint=rng:float(kind=="tree" and .57 or .34,kind=="tree" and .90 or .72)
            -- Small growth collects under denser canopy, rather than dotting the whole ground.
            if kind~="fern" or canopy(x*17/M.width,y*9/M.height)>.49 then
                props[#props+1]={x=x,y=y,kind=kind,size=size,sample=sample,tint=tint,mirror=i%2==0,depth=depth,
                    light=unit(1-abs(x*.57+y-240)/108)}
            end
        end
    end
    -- Near clumps frame clearings. Size and density drop towards the distant edge.
    local grass_rng=rng:fork("eridan.understory")
    local function fringe(x,y,size)
        if x<4 or x>=M.width-4 or y<4 or y>=M.height-1 then return end
        local at_ruin=arch_x and abs(x-arch_x)<63 and y>arch_y-65 and y<arch_y+18
        local in_water=((x-basin_x)/100)^2+((y-basin_y+14)/52)^2<1
        if at_ruin or in_water or abs(y-trail_y[x])<29+size*.22 or not clear_ground(w,x,y,size*1.12) then return end
        local depth=unit((y-10)/(M.height-20))
        props[#props+1]={x=x,y=y,kind="rosette",size=size,sample=grass_rng:integer(1,3),
            tint=grass_rng:float(.75,1.01),mirror=grass_rng:integer(0,1)==1,depth=depth,
            light=unit(1-abs(x*.57+y-240)/114)}
    end
    for i=1,26 do
        if i%7==1 then checkpoint() end
        local x=grass_rng:integer(18,M.width-19)
        local y=grass_rng:integer(30,M.height-12)
        local size=floor(grass_rng:integer(27,63)*(.52+.60*y/M.height))
        fringe(x,y,size)
        fringe(x+grass_rng:integer(-21,21),y+grass_rng:integer(-8,10),floor(size*.70))
    end
    for _,a in ipairs({{65,202},{108,216},{151,242},{181,229},{246,217},{286,242},{320,235},{388,220},{473,198}}) do
        local x,y=a[1]+grass_rng:integer(-8,8),a[2]+grass_rng:integer(-6,6)
        fringe(x,y,grass_rng:integer(49,70))
        fringe(x+21,y+5,grass_rng:integer(28,45))
    end
    -- Two fixed bands frame the map; only place tall foreground silhouettes
    -- outside the evacuation corridor, points of interest and visible pickups.
    local frame_rng=rng:fork("foreground")
    for _,anchor in ipairs({{12,239},{40,252},{88,247},{417,251},{448,253}}) do
        local x=anchor[1]+frame_rng:integer(-3,3)
        local y=anchor[2]+frame_rng:integer(-4,2)
        local size=frame_rng:integer(75,106)
        if not frames_landmark(x,y,size) and clear_ground(w,x,y,size*1.10) and ((x-basin_x)/93)^2+((y-basin_y+7)/36)^2>=1 then
            props[#props+1]={x=x,y=y,kind="tree",size=size,sample=frame_rng:integer(1,3),
                tint=frame_rng:float(.49,.67),mirror=x%2==0,depth=1,light=.14}
        end
    end
    table.sort(props,function(a,b) return a.y<b.y or (a.y==b.y and a.x<b.x) end)
    for i,p in ipairs(props) do
        if i%55==1 then checkpoint() end
        shade_ellipse(pixels,p.x+p.size*.10,p.y+1,p.size*.25,p.size*.10,7,14,12,.81)
        if p.kind=="tree" then
            for j=1,3 do
                shade_ellipse(pixels,p.x+p.size*(.14+j*.13),p.y+p.size*(.03+j*.025),
                    p.size*(.28-j*.04),p.size*(.12-j*.014),8,16,21,.29-j*.04)
            end
        end
    end
    -- Slate outcrops sit along the trail's shoulders, never on a pickup or the landing pad.
    -- A separate stream keeps existing terrain, landmarks and vegetation unchanged.
    local rock_rng=rng:fork("eridan.slate")
    local stones={}
    for i=1,47 do
        local x=rock_rng:integer(13,M.width-14)
        local y=rock_rng:integer(22,M.height-5)
        local t=abs(y-trail_y[x])
        local depth=unit((y-10)/(M.height-20))
        local size=floor(rock_rng:integer(9,39)*(.50+depth*.79))
        local at_ruin=arch_x and abs(x-arch_x)<58 and y>arch_y-63 and y<arch_y+17
        local in_water=((x-basin_x)/113)^2+((y-basin_y+14)/53)^2<1
        if t>28+size*.22 and not at_ruin and not in_water and clear_ground(w,x,y,size*1.65) then
            local open=true
            for _,p in ipairs(props) do
                if p.kind=="tree" and abs(p.x-x)<p.size*.29+size*.35 and abs(p.y-y)<size*.42 then
                    open=false; break
                end
            end
            if open then
                stones[#stones+1]={x=x,y=y,size=size,depth=depth,seed=rock_rng:integer(1,143)}
                if size>=21 and clear_ground(w,x+size*.62,y+size*.12,size) then
                    stones[#stones+1]={x=x+size*.62,y=y+size*.12,size=size*.42,depth=depth,seed=rock_rng:integer(1,143)}
                end
            end
        end
    end
    table.sort(stones,function(a,b) return a.y<b.y or (a.y==b.y and a.x<b.x) end)
    local next_rock=1
    local function draw_stones(y)
        while stones[next_rock] and stones[next_rock].y<=y do
            local stone=stones[next_rock]
            outcrops.draw(paint,ellipse,stone.x,stone.y,stone.size,stone.depth,stone.seed)
            next_rock=next_rock+1
        end
    end
    for i,p in ipairs(props) do
        if i%18==1 then checkpoint() end
        draw_stones(p.y)
        stamp(pixels,samples[p.kind..p.sample],96,96,p.x,p.y,p.size,p.tint,p.mirror,p.depth,p.light)
    end
    draw_stones(M.height)
    -- Compose a low, broken bank in the near field. It is not a collider;
    -- leave the true walking line, entrance and banked resources uncovered.
    local bank_rng=rng:fork("eridan.forebank.v1")
    local banks=0
    for _,a in ipairs({{115,240},{158,233},{205,244},{256,232},{422,233},{472,234},{523,242}}) do
        local x,y=a[1]+bank_rng:integer(-6,6),a[2]+bank_rng:integer(-3,4)
        local size=bank_rng:integer(33,49)
        local pigment=bank_rng:integer(1,151)
        local facing=bank_rng:integer(0,1)*2-1
        local in_water=((x-basin_x)/122)^2+((y-basin_y+10)/63)^2<1
        if banks<3 and not in_water and not frames_landmark(x,y,size)
            and abs(y-trail_y[x])>59 and clear_ground(w,x,y-6,size*1.70) then
            outcrops.bank(paint,ellipse,x,y,size,pigment,facing)
            -- Warm fern silhouettes catch the same light as the neighbouring trail.
            stamp(pixels,samples["rosette"..(pigment%3+1)],96,96,x+facing*size*.48,
                y+size*.13,floor(size*.68),.85,facing<0,1,.43)
            banks=banks+1
            if banks==2 then checkpoint() end
        end
    end
    -- Large near-ground colonies frame the clearing on their own seed stream.
    local fungi=rng:fork("eridan.fungal-groves.v1")
    for _,a in ipairs({{120,218},{153,207},{188,243},{251,224},{308,245},{475,215},{517,208}}) do
        local x,y=a[1]+fungi:integer(-5,5),a[2]+fungi:integer(-4,4)
        local size= fungi:integer(33,49)
        local pigment=fungi:integer(1,151)
        local in_water=((x-basin_x)/118)^2+((y-basin_y+14)/56)^2<1
        if not in_water and not frames_landmark(x,y,size*.85)
            and abs(y-trail_y[x])>37 and clear_ground(w,x,y-size*.19,size*1.09) then
            fungal_grove.draw(paint,ellipse,x,y,size,pigment)
        end
        checkpoint()
    end
    local anchor=arch_x and {x=arch_x/M.width*1120, y=(M.height-arch_y)/M.height*510}
    return camera.warp(pixels,M.width,M.height,checkpoint),water,anchor
end
return M
