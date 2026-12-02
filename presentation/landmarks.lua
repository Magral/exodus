-- Eridan IV set dressing. Coordinates are in the surface texture, top to bottom.
-- The ruin is built from cut stone blocks, not baked images or simulated obstacles.
local M={}
local floor,min,max,sin,cos=math.floor,math.min,math.max,math.sin,math.cos
local function poly(paint,points,r,g,b,opacity,salt)
    local x0,y0,x1,y1=points[1][1],points[1][2],points[1][1],points[1][2]
    for i=2,#points do
        local x,y=points[i][1],points[i][2]
        x0,y0,x1,y1=min(x0,x),min(y0,y),max(x1,x),max(y1,y)
    end
    for y=floor(y0),floor(y1) do
        for x=floor(x0),floor(x1) do
            local inside,j=false,#points
            for i=1,#points do
                local a,c=points[i],points[j]
                if (a[2]>y+.5)~=(c[2]>y+.5) and
                    x+.5<(c[1]-a[1])*(y+.5-a[2])/(c[2]-a[2])+a[1] then inside=not inside end
                j=i
            end
            if inside then
                local grain=salt and ((((x*89+y*131+salt)%127)^2)%97-48)*.29 or 0
                paint(x,y,r+grain,g+grain,b+grain,opacity)
            end
        end
    end
end
local function block(paint,x,y,w,h,seed)
    local dx,dy=7,-5
    poly(paint,{{x,y},{x+dx,y+dy},{x+w+dx,y+dy},{x+w,y}},126,126,104,1,seed)
    poly(paint,{{x+w,y},{x+w+dx,y+dy},{x+w+dx,y+h+dy},{x+w,y+h}},45,48,42,1,seed)
    poly(paint,{{x,y},{x+w,y},{x+w,y+h},{x,y+h}},83,83,70,1,seed)
    poly(paint,{{x,y},{x+w,y},{x+w-1,y+1},{x+1,y+2}},145,139,112,.77)
    poly(paint,{{x+1,y+h-2},{x+w,y+h-1},{x+w,y+h},{x,y+h}},25,31,28,.53)
end
function M.find_arch(clear,seed)
    local spots={{188,103},{220,98},{251,105},{153,92},{280,171},{316,184},{342,107},{117,178}}
    for i=1,#spots do
        local c=spots[(i+seed%#spots-1)%#spots+1]
        if clear(c[1],c[2]-15,55) then return c[1],c[2] end
    end
end
function M.arch(paint,ellipse,x,y,rng)
    ellipse(x+8,y+7,63,18,14,20,16,.91)
    ellipse(x-2,y-14,51,29,53,113,102,.45)
    local salt=rng:integer(1,11111)
    local spring=y-34
    -- Four shallow treads settle the arch into the trail rather than floating it.
    for i=1,4 do block(paint,x-38-i*2.7,y-14+i*4,74+i*5.4,4,salt+i) end
    for side=-1,1,2 do
        local xx=x+side*32-8
        block(paint,xx-3,y-18,23,9,salt+side)
        for k=0,3 do
            block(paint,xx+rng:integer(-1,1),spring+k*5,17,5,salt+k*17+side)
        end
        for k=1,12 do
            local a,b=xx+rng:integer(0,15),spring+rng:integer(0,17)
            ellipse(a,b,rng:integer(2,7),rng:integer(1,4),72,87,38,.51)
        end
    end
    -- Front and offset back of the voussoirs, with cold shade inside the opening.
    for back=1,0,-1 do
        for i=0,10 do
            local a=(i/11)*math.pi+.018
            local b=((i+1)/11)*math.pi-.018
            local inner,outer=23,41+rng:integer(-1,1)
            local xo,yo=x+back*7,spring-back*5
            local ps={{xo+cos(a)*inner,yo-sin(a)*inner*.72},{xo+cos(a)*outer,yo-sin(a)*outer*.72},
                {xo+cos(b)*outer,yo-sin(b)*outer*.72},{xo+cos(b)*inner,yo-sin(b)*inner*.72}}
            local v=back==1 and 54 or 82+i*3+rng:integer(-8,8)
            poly(paint,ps,v+5,v+6,v-7,1,salt+i)
            if back==0 then
                local edge={{ps[2][1],ps[2][2]},{ps[3][1],ps[3][2]},
                    {ps[3][1]+.5,ps[3][2]+1.8},{ps[2][1]-.5,ps[2][2]+1.8}}
                poly(paint,edge,158,153,119,.75)
                if i%2==0 then ellipse((ps[1][1]+ps[2][1])*.5,(ps[1][2]+ps[2][2])*.5,5,3,69,106,65,.58) end
            end
        end
    end
    -- Faint cyan traces cut into the floor of the empty doorway.
    ellipse(x,y-14,27,15,37,176,168,.64)
    for k=1,9 do
        local a=rng:integer(-14,14)
        local d=rng:integer(-5,5)
        for j=0,2 do paint(floor(x+a+j),floor(y-13+d),100,209,196,.76) end
    end
    for i=1,12 do
        local xx=x+rng:integer(-58,61)
        local yy=y+rng:integer(2,11)
        ellipse(xx,yy,rng:integer(2,7),rng:integer(1,3),109,109,91,.83)
    end
end
function M.basin(paint,ellipse,x,y,rng)
    local salt=rng:integer(1,1999)
    ellipse(x,y,93,33,20,35,35,.89)
    for yy=y-32,y+30 do
        for xx=x-98,x+93 do
            local u,v=(xx-x)/83,(yy-y)/22
            local q=u*u+v*v
            local shore=1+sin(xx*.11+v*5)*.11+sin(yy*.45+salt)*.13
            if q<shore then
                local reach=1-min(1,q)
                local glint=sin(yy*1.14+sin(xx*.105)*.8)*.5+.5
                local dry=q/shore>.88
                paint(xx,yy,dry and 77 or 25+glint*13,dry and 88 or 69+reach*25+glint*19,
                    dry and 76 or 78+reach*25+glint*20,dry and .74 or .81)
            end
        end
    end
    for i=1,15 do
        local xx,yy=x+rng:integer(-85,54),y-rng:integer(18,30)
        local w,h=rng:integer(8,19),rng:integer(7,18)
        poly(paint,{{xx-w,yy},{xx-w*.52,yy-h*.78},{xx+w*.52,yy-h},{xx+w,yy-h*.3},
            {xx+w*.64,yy+3},{xx-w*.33,yy+4}},62,74,70,1,salt+i)
        poly(paint,{{xx-w,yy},{xx-w*.52,yy-h*.78},{xx+w*.52,yy-h},{xx+w*.18,yy-h*.40}},
            109,118,107,.83,salt+i*3)
    end
    local flow=x-22
    ellipse(flow,y+3,33,13,113,172,174,.36)
    for i=0,29 do
        local dy=i-24
        local widen=8+i*.23
        for dx=-floor(widen),floor(widen) do
            local fringe=1-math.abs(dx)/(widen+1)
            local pattern=(sin(dx*.86+dy*.27)+1)*.5
            paint(flow+dx,y+dy,110+pattern*67,167+pattern*51,173+pattern*47,
                fringe*(.25+pattern*.28)*(1-i*.019))
        end
    end
end
return M
