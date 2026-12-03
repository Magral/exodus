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
function M.basin(paint,ellipse,x,y,rng,checkpoint)
    checkpoint=checkpoint or function() end
    local salt=rng:integer(1,1999)
    local flow=x-29
    local bank=y-27
    ellipse(x-7,y+3,105,39,13,28,30,.89)
    -- Fractured, layered shale above the pool. Leave a gap for the falls.
    for i=0,10 do
        if i%3==0 then checkpoint() end
        local xx=x-99+i*18+rng:integer(-4,4)
        local yy=bank+rng:integer(-4,5)+floor(sin(i*.65)*4)
        local width,height=rng:integer(19,31),rng:integer(15,27)
        local notch=xx>flow-13 and xx<flow+15
        if not notch then
            local top={{xx-width,yy},{xx-width*.57,yy-height*.83},{xx+width*.29,yy-height},
                {xx+width*.69,yy-height*.47},{xx+width*.73,yy-5},{xx-width*.05,yy+1}}
            poly(paint,{{xx-width,yy},{xx-width*.03,yy-3},{xx+width*.73,yy-5},
                {xx+width*.52,yy+10},{xx-width*.28,yy+14}},35,45,47,1,salt+i*5)
            poly(paint,top,71+i%3*4,84+i%3*5,78+i%2*4,1,salt+i*7)
            poly(paint,{{xx-width,yy},{xx-width*.57,yy-height*.83},{xx+width*.29,yy-height},
                {xx+width*.22,yy-height+3},{xx-width*.51,yy-height*.73}},
                115,126,112,.79,salt+i)
            for k=1,2 do
                local tx=xx-width*.47+k*width*.28
                local ty=yy-height*.57+k*3
                poly(paint,{{tx,ty},{tx+width*.61,ty-4},{tx+width*.55,ty-2},
                    {tx+width*.07,ty+2}},30,40,44,.55)
            end
            ellipse(xx-width*.42,yy-height*.49,width*.46,8,59,86,52,.51)
        end
    end
    for yy=y-31,y+34 do
        if (yy-y+31)%9==0 then checkpoint() end
        for xx=x-103,x+83 do
            local u,v=(xx-x+5*sin((yy-y)*.12))/84,(yy-y)/24
            local q=u*u+v*v
            local rim=1+sin(xx*.11+v*5)*.11+sin(yy*.45+salt)*.13
            if q<rim then
                local d=1-q/rim
                local swirl=sin(xx*.13+yy*.31)*sin(yy*.18-xx*.061)
                local glint=math.max(0,sin(yy*.99+swirl*1.7+xx*.035)-.38)*1.5
                local shore=math.max(0,1-d*9)
                local foam=math.max(0,1-math.abs(d-.12)*35)*math.max(0,sin(xx*.2+yy*.18))
                paint(xx,yy,22+glint*12+shore*41+foam*55,53+d*43+glint*21+shore*22+foam*66,
                    65+d*55+glint*27+shore*4+foam*64,.84+shore*.13)
            end
        end
    end
    local upper=y-49
    local lip={{flow-14,upper},{flow-10,upper-4},{flow+9,upper-5},{flow+16,upper-1},
        {flow+7,upper+3},{flow-11,upper+4}}
    poly(paint,lip,65,112,112,.95,salt)
    ellipse(flow+2,y+2,37,13,123,179,174,.39)
    for i=0,50 do
        if i%12==0 then checkpoint() end
        local wide=8+i*.13
        local cx=flow+sin(i*.18)*1.3+i*.06
        for dx=-floor(wide),floor(wide) do
            local edge=1-math.abs(dx)/(wide+1)
            local streams=(sin(dx*.94+i*.11)+1)*.5
            local fine=(sin(dx*2.7-i*.43)+1)*.5
            paint(floor(cx+dx),upper+i,88+streams*81+fine*25,138+streams*57+fine*20,
                151+streams*48+fine*17,edge*(.23+streams*.51)*(1-i*.0068))
        end
    end
    for i=1,25 do
        local tx=flow+rng:integer(-27,29)
        local ty=y+rng:integer(-3,12)
        ellipse(tx,ty,rng:integer(1,6),rng:float(.6,2.1),165,209,196,rng:float(.14,.49))
    end
    return {flow=flow,lip=upper,pool=y}
end
return M
