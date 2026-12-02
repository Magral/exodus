-- Eridan IV's art layer. No simulation objects or RNG streams are modified.
local random = require "visual_core.random"
local noise = require "visual_core.noise"
local nature = require "visual_core.procedural_nature"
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
local function field(seed,w,h)
    local f={}
    for y=0,h do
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
local function stamp(p,sprite,sw,sh,cx,base,size,tint,mirror)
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
                    if a>0 then blend(p,y*M.width+x+1,r*tint,g*tint,b*tint,a/255) end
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
function M.rasterize(w)
    local rng=random.new(w.seed):fork("exodus.art.eridan.surface.v1")
    local seed=rng:integer(1,2147483646)
    local hills=field(seed,30,15)
    local canopy=field(rng:integer(1,2147483646),18,10)
    local pixels={}
    local trail_y={}
    for x=0,M.width-1 do trail_y[x]=trail(x,seed) end
    for y=0,M.height-1 do
        local fy=y*14/M.height
        for x=0,M.width-1 do
            local fx=x*29/M.width
            local relief=hills(fx,fy)
            local grade=hills(fx+.035,fy+.11)-hills(fx,fy)
            local leaf=canopy(x*17/M.width,y*9/M.height)
            local pebble=(rng:next_integer()-1)/2147483646
            local grain=(pebble-.5)*8 + sin(x*.41+y*.67+relief*16)*2
            local rut=abs(y-trail_y[x]+(relief-.5)*32)
            local path=unit((30-rut)*.057)
            local flood=unit((.38-relief)*9)*unit((rut-14)*.09)
            local shade=grade*220+grain+(relief-.5)*53+unit((leaf-.46)*2)*12
            local glint=pebble>.988 and 12 or 0
            local vignette=1-(((x-285)/385)^2+((y-124)/240)^2)*.37
            local r=lerp(lerp(33,76,path),25,flood)
            local g=lerp(lerp(49,67,path),44,flood)
            local b=lerp(lerp(39,51,path),46,flood)
            pixels[#pixels+1]=string.char(channel((r+shade+glint)*vignette),
                channel((g+shade+glint)*vignette),channel((b+shade+glint)*vignette),255)
        end
    end
    -- Scatter small stones into the same opaque ground.
    for i=1,680 do
        local x,y=rng:integer(2,M.width-2),rng:integer(2,M.height-2)
        local spread=rng:integer(1,4)
        local lit=rng:float(.18,.48)
        shade_ellipse(pixels,x+1,y+1,spread+1,2.1,14,20,19,lit)
        shade_ellipse(pixels,x,y,spread,1.3,103,109,91,lit)
    end
    local samples={}
    for i=1,3 do
        local n=rng:integer(1,2147483646)
        for _,kind in ipairs({"tree","fern","mushroom"}) do
            samples[kind..i]=nature.rasterize(kind,n,96,96,{palette="forest"})
        end
    end
    local props={}
    for i=1,205 do
        local x,y=rng:integer(5,M.width-5),rng:integer(2,M.height-2)
        local t=abs(y-trail_y[x])
        local selector=rng:float()
        local kind=selector<.16 and "tree" or selector<.91 and "fern" or "mushroom"
        local size=kind=="tree" and rng:integer(29,55) or rng:integer(12,27)
        if t>(kind=="tree" and 45 or 23) and clear_ground(w,x,y,size*.8) then
            props[#props+1]={x=x,y=y,kind=kind,size=size,sample=rng:integer(1,3),
                tint=rng:float(.33,.61),mirror=i%2==0}
        end
    end
    table.sort(props,function(a,b) return a.y<b.y or (a.y==b.y and a.x<b.x) end)
    for _,p in ipairs(props) do
        shade_ellipse(pixels,p.x+p.size*.16,p.y+2,p.size*.44,p.size*.13,7,15,12,.72)
    end
    for _,p in ipairs(props) do
        stamp(pixels,samples[p.kind..p.sample],96,96,p.x,p.y,p.size,p.tint,p.mirror)
    end
    return table.concat(pixels)
end
return M
