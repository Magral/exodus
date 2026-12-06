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
-- Stage both silhouettes inside the first camera view, with open ground for pickups.
-- A crowded seed can move the pool to another bank or keep the distant fallback.
local basins={{365,145},{348,105},{365,188},{388,158},{338,160},{388,112},{299,127},{307,113},{383,177},{312,208}}
local arches={{195,132},{215,145},{182,152},{225,167},{159,153},{264,148},{196,193}}
function M.compose(clear,seed)
    local function arch(bx,by)
        for i=1,#arches do
            local c=arches[(i+seed%#arches-1)%#arches+1]
            local x,y=c[1],c[2]
            local separate=x+98<bx or y+14<by-58 or y-72>by+36
            if separate and clear(x,y-25,59) and clear(x,y,48) then return x,y end
        end
    end
    for i=1,#basins do
        local c=basins[(i+seed%#basins-1)%#basins+1]
        local x,y=c[1],c[2]
        if clear(x-29,y-40,29) and clear(x-72,y-24,33) and
            clear(x-51,y,27) and clear(x,y,36) and clear(x+47,y,31) then
            local ax,ay=arch(x,y)
            if ax then return ax,ay,x,y end
        end
    end
    local x,y=arch(519,235)
    if not x then
        -- Tight ground may only allow a smaller clearing on the outer trail.
        for _,c in ipairs({{280,171},{316,184},{188,103},{251,105},{342,107},{117,178}}) do
            if clear(c[1],c[2]-15,55) then x,y=c[1],c[2]; break end
        end
    end
    if not x then
        -- The authored composition can be saturated by seed-dependent cargo.
        -- Search a wider set of visual sites before considering a compact one.
        -- Keep the fallback pool and never move the pickup or landing point.
        local count=12*5
        for offset=0,count-1 do
            local i=(offset+seed)%count
            local cx,cy=137+(i%12)*23,78+floor(i/12)*23
            if clear(cx,cy-24,53) and clear(cx,cy,45) then
                x,y=cx,cy
                break
            end
        end
        if not x then
            -- A compact guaranteed entrance remains as a last resort.
            -- More than 13 mutually separated points ensure that distinct
            -- pickups cannot cover all sites at once. All are away from ship.
            for row=0,2 do
                for column=0,5 do
                    local cx,cy=164+column*63,78+row*32
                    if clear(cx,cy,5) then return cx,cy,519,235,true end
                end
            end
        end
    end
    return x,y,519,235
end
function M.arch(paint,ellipse,x,y,rng,compact)
    if compact then
        local paint_at,ellipse_at=paint,ellipse
        paint=function(px,py,r,g,b,a)
            paint_at(floor(x+(px-x)*.58+.5),floor(y+(py-y)*.58+.5),r,g,b,a)
        end
        ellipse=function(px,py,rx,ry,r,g,b,a)
            ellipse_at(x+(px-x)*.58,y+(py-y)*.58,rx*.58,ry*.58,r,g,b,a)
        end
    end
    ellipse(x+8,y+7,63,18,14,20,16,.91)
    ellipse(x-7,y+6,53,22,126,104,61,.38)
    ellipse(x-2,y-14,51,29,53,113,102,.40)
    local salt=rng:integer(1,11111)
    local spring=y-34
    -- A recessed inner vault and brighter stone cut make the threshold
    -- visible against the forest; the entrance/target still uses the anchor.
    local function vault(px,py)
        local nx=(px-x-3)/22
        local ny=(spring-py)/18
        return math.abs(nx)<1 and py<y-12 and
            (ny<=0 or nx*nx+ny*ny<1)
    end
    for py=spring-18,y-13 do
        for px=x-19,x+25 do
            if vault(px,py) then
                local depth=math.max(0,math.min(1,(y-12-py)/39))
                local grain=((px*19+py*53+salt)%17-8)*.72
                local cool=math.max(0,1-math.abs(px-x-3)/19)*.55
                paint(px,py,19-depth*6+grain,29-depth*8+grain+cool*17,
                    30-depth*6+grain+cool*23,.78)
            end
        end
    end
    for tread=1,5 do
        local yy=y-15-tread*2.7
        local step_width=20-tread*1.6
        poly(paint,{{x+3-step_width,yy},{x+3+step_width,yy},{x+2+step_width,yy+2},
            {x+4-step_width,yy+2}},54+tread*2,74+tread*2,69+tread*2,.72,salt+tread*23)
        poly(paint,{{x+4-step_width,yy+2},{x+2+step_width,yy+2},{x+1+step_width,yy+3},
            {x+5-step_width,yy+3}},16,31,34,.54)
    end
    -- Broken buttresses behind the main arch. Build the sunlit edges and
    -- recessed joints separately so the stone reads as depth rather than noise.
    for side=-1,1,2 do
        local xx=x+side*45-(side<0 and 8 or 0)
        local foot=y-5+(side<0 and 2 or 0)
        local height=(side<0 and 42 or 33)+(salt+side)%5
        local top=foot-height
        ellipse(xx+8,foot+3,17,7,24,29,25,.75)
        poly(paint,{{xx,top+2},{xx+6,top},{xx+14,top+4},{xx+11,foot},
            {xx-1,foot},{xx-3,foot-13}},82,84,71,1,salt+side)
        poly(paint,{{xx+6,top},{xx+14,top+4},{xx+21,top-1},{xx+12,top-5}},
            133,137,112,1,salt+15+side)
        poly(paint,{{xx+14,top+4},{xx+21,top-1},{xx+18,foot-6},{xx+11,foot}},
            48,58,50,1,salt+19+side)
        poly(paint,{{xx,top+4},{xx+3,top+3},{xx+1,foot-7},{xx-1,foot-9}},
            133,128,100,.71,salt+27+side)
        for k=1,4 do
            local yy=top+k*height/5+(salt+k+side)%3-1
            poly(paint,{{xx+1,yy},{xx+13,yy+1},{xx+18,yy-3},{xx+18,yy-1},
                {xx+12,yy+3},{xx+1,yy+2}},27,41,37,.79)
        end
        local chip=top+height*.56
        poly(paint,{{xx+6,chip},{xx+12,chip-4},{xx+10,chip+3},{xx+5,chip+8}},
            45,59,46,.76,salt+33+side)
        for i=0,3 do
            local yy=top+4+i*8
            ellipse(xx-1+i%2*4,yy,2.4+i%2,3.8,84,103,54,.58)
        end
    end
    -- Staggered broken walls behind the portal, lit from above and left.
    for side=-1,1,2 do
        for j=0,2 do
            local base=x+side*(45+5*j)-(side==-1 and 8 or 0)
            local stone_y=y-15-j*2
            local courses=j==0 and 4 or 2
            for k=1,courses do
                local width=11-j+rng:integer(-1,2)
                block(paint,base+rng:integer(-1,1),stone_y-k*5,width,5,salt+j*37+k*13)
            end
        end
    end
    -- Shallow, chipped stair treads stay off the marked pickup corridor.
    for i=1,4 do
        local left=x-36-i*2.7
        local yy=y-14+i*4
        local width=71+i*5.4
        block(paint,left,yy,width,4,salt+i)
        local k=left+width*(.32+i*.075)
        poly(paint,{{k,yy-3},{k+1,yy-3},{k+4,yy-1},{k+1,yy+1},{k-1,yy+1}},
            39,44,37,.79)
    end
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
    local depth=.82
    local function point(a,r,dx,dy)
        return {x+dx+cos(a)*r,spring+dy-sin(a)*r*depth}
    end
    -- Draw the offset masonry shell first, then the radial front stones.
    for i=0,10 do
        local a=(i/11)*math.pi+.018
        local b=((i+1)/11)*math.pi-.018
        local inner=22+rng:integer(0,1)
        local outer=39+rng:integer(-1,2)+(i==5 and 3 or 0)
        local ia,ib,oa,ob=point(a,inner,0,0),point(b,inner,0,0),point(a,outer,0,0),point(b,outer,0,0)
        local da,db=point(a,outer,8,-6),point(b,outer,8,-6)
        local far_a,far_b=point(a,inner,8,-6),point(b,inner,8,-6)
        local sun=(i/10)*23+rng:integer(-5,5)
        poly(paint,{far_a,da,db,far_b},53,60,55,1,salt+i*3)
        poly(paint,{oa,da,db,ob},91+sun,99+sun,76+sun*.9,1,salt+i*7)
        poly(paint,{ia,far_a,far_b,ib},40,52,54,1,salt+i*11)
        poly(paint,{ia,oa,ob,ib},74+sun,78+sun,68+sun*.8,1,salt+i*19)
        local rim_a,rim_b=point(a,outer-2,0,0),point(b,outer-2,0,0)
        poly(paint,{oa,ob,rim_b,rim_a},141+sun,141+sun,106+sun, .73)
        local u,v=point(a,inner+2,0,0),point(b,inner+2,0,0)
        poly(paint,{ia,ib,v,u},32,42,44,.61)
        if i%2==0 then ellipse((oa[1]+ob[1])*.5,(oa[2]+ob[2])*.5,5,3,69,106,65,.58) end
    end
    -- Weathering follows masonry joints. The approach remains clear and the
    -- cold inlays reflect off the inner jambs, not the surrounding clearing.
    for i=0,10 do
        local a=(i+.5)*math.pi/11
        local p=point(a,31,0,0)
        local wear=(salt+i*17)%11
        if wear<8 then
            local q=point(a+.06,35,0,0)
            local u=point(a-.047,29,0,0)
            poly(paint,{p,q,{q[1]-1,q[2]+3},u},44,57,38,.68,salt+i)
            ellipse(p[1]-1,p[2]+1,3+wear*.32,1.8,94,105,57,.48)
        end
    end
    for side=-1,1,2 do
        local xx=x+side*22
        local spill=side==1 and .66 or .82
        ellipse(xx,y-25,7,15,51,127,116,.36)
        poly(paint,{{xx-1,y-36},{xx+1,y-35},{xx+1,y-17},{xx-1,y-17}},
            43,58,50,.87,salt+side)
        for k=0,2 do
            local cy=y-31+k*5
            -- Broken, angular carvings: recessed strokes, not pickup icons.
            local shape={{xx,cy-2},{xx+side*2,cy},{xx,cy+2},{xx-side,cy}}
            ellipse(xx,cy,4,3,69,150,129,.32)
            poly(paint,shape,89,181+k*8,155+k*7,spill)
            if (salt+k+side)%3==0 then paint(xx,cy,153,219,182,.76) end
        end
    end
    for i=0,12 do
        local a=.31+i*2.52/12
        if (salt+i)%5~=0 then
            local p=point(a,24.5,0,0)
            local q=point(a+.037,25.5,0,0)
            local u=point(a-.037,25.5,0,0)
            ellipse(p[1],p[2],4,2.4,50,151,131,.40)
            poly(paint,{p,q,u},108,206,176,.68)
        end
    end
    -- Islands of patina and one broken luminous groove on the inner bevel.
    -- Hue and debris are local to the art and consume no placement draws.
    for i=0,28 do
        local a=.36+i*2.36/28
        local p=point(a,24.3,0,0)
        local q=point(a+.063,24.3,0,0)
        local r=point(a+.067,25.9,0,0)
        local j=point(a-.006,25.9,0,0)
        if (salt+i*11)%17>4 then
            ellipse(p[1],p[2],4.7,3.8,43,159,144,.29)
            poly(paint,{p,q,r,j},111,205,188,.84)
        end
    end
    -- Creepers hang from two damaged courses. Seed offsets preserve variation
    -- without consuming another draw from the existing stones/rubble stream.
    for i=0,6 do
        local a=i<3 and (2.43+i*.11) or (.38+(i-3)*.10)
        local p=point(a,36+(salt+i)%3,0,0)
        local length=6+(salt+i*19)%12
        for t=0,length do
            local xx=p[1]+sin(t*.30+i)*2.1
            local yy=p[2]+t
            paint(floor(xx),floor(yy),51,66,34,.76-t/64)
            if t%4==0 then
                local turn=t%8==0 and 1 or -1
                ellipse(xx+turn*1.6,yy,2.4,1.3,96,112,54,.56-t/85)
            end
        end
    end
    for i=1,14 do
        local xx=x+rng:integer(-55,58)
        local yy=y+rng:integer(2,12)
        ellipse(xx+1,yy+1,rng:integer(3,8),rng:integer(2,4),34,43,33,.8)
        ellipse(xx,yy,rng:integer(2,6),rng:integer(1,2),121,116,88,.80)
    end
end

-- Large back-wall forms, drawn behind the pool, trail and foreground flora.
-- Each face shares one fracture layout and one direction of light.
function M.escarpment(paint,ellipse,x,y,rng,clear,checkpoint)
    local bank=min(y-39,91)
    local ridge=x+rng:integer(-16,17)
    local clusters=rng:integer(7,9)
    -- Behind the separated faces, one continuous receding mass makes their
    -- feet read as part of the same ravine rather than standing monoliths.
    local sky,foot={},{}
    local span=clusters*15
    for i=0,10 do
        local sx=ridge-span+i*span*.20
        sky[#sky+1]={sx,bank-45-sin(i*1.73)*8-sin(i*.54+x*.06)*13}
        foot[#foot+1]={sx,bank-12+sin(i*1.27)*5}
    end
    local silhouette={}
    for i=1,#sky do silhouette[#silhouette+1]=sky[i] end
    for i=#foot,1,-1 do silhouette[#silhouette+1]=foot[i] end
    poly(paint,silhouette,57,79,80,.79,bank+x)
    for i=1,#sky-1 do
        local a,b=sky[i],sky[i+1]
        local ca,cb=foot[i],foot[i+1]
        poly(paint,{{a[1],a[2]},{b[1],b[2]},{cb[1]-7,cb[2]},{ca[1]+4,ca[2]}},
            52+i%3*12,74+i%3*9,77+i%3*7,.46,bank+x+i*3)
    end
    checkpoint()
    for i=1,clusters do
        if i%2==1 then checkpoint() end
        local xx=ridge+(i-(clusters+1)*.5)*29+rng:integer(-5,5)
        local yy=bank+rng:integer(-12,10)
        local width,height=rng:integer(28,49),rng:integer(34,59)
        local salt=rng:integer(1,11111)
        -- The opening is slightly offset: the lower waterfall stays readable.
        if math.abs(xx-(x-29))>26 and clear(xx,yy-5,width*.58) then
            local lx,rx=xx-width*.58,xx+width*.53
            local shoulder=xx+rng:integer(-10,6)
            local top=yy-height
            local notch=top+rng:integer(4,11)
            local foot=yy+rng:integer(4,9)
            local left={{lx-6,yy-2},{lx-3,top+14},{shoulder-5,top},{shoulder,notch},
                {shoulder+3,yy-8},{shoulder-8,foot},{lx,foot-2}}
            local right={{shoulder,notch},{shoulder+11,top+4},{rx-4,top+20},{rx,yy-15},
                {rx+3,yy-3},{shoulder+16,foot+1},{shoulder-8,foot},{shoulder+3,yy-8}}
            poly(paint,left,73,86,87,1,salt)
            poly(paint,right,39,55,61,1,salt+5)
            poly(paint,{{lx-3,top+14},{shoulder-5,top},{shoulder,notch},
                {shoulder-8,top+7},{lx+1,top+17}},116,126,118,.77,salt+11)
            poly(paint,{{shoulder+11,top+4},{rx-4,top+20},{rx-3,top+25},
                {shoulder+10,top+9},{shoulder,notch}},81,97,96,.86,salt+13)
            for k=1,3 do
                local cy=top+height*(.35+k*.15)
                local a=lx+4+(salt+k*7)%7
                local bx=shoulder-6+k*2
                poly(paint,{{a,cy},{bx,cy-5},{shoulder+1,cy-4},{bx-2,cy-1},{a+3,cy+3}},
                    35,48,53,.58,salt+k*17)
                poly(paint,{{shoulder+4,cy-3},{rx-5,cy+2},{rx-6,cy+4},{shoulder+6,cy-.5}},
                    23,36,43,.48)
            end
            -- Veins and mineral streaks run down the fracture, not across the path.
            for k=1,5 do
                local fx=lx+(shoulder-lx)*(.24+k*.10)
                local cy=top+13+(salt+k*13)%14
                poly(paint,{{fx,cy},{fx+1,cy-2},{fx+3,cy+16},{fx+1,cy+27}},
                    137,142,125,.34,salt+k*9)
            end
            ellipse(lx+8,foot-5,width*.32,7,56,81,56,.56)
            ellipse(shoulder+11,foot+1,width*.62,8,21,34,32,.67)
            ellipse(xx-7,foot+2,width*.76,11,101,132,137,.32)
        end
    end
    for i=1,4 do
        local xx=ridge-96+(i-1)*63
        ellipse(xx,bank-5+(i%2)*7,48,16,104,138,143,.17)
    end
end

function M.basin(paint,ellipse,x,y,rng,checkpoint)
    checkpoint=checkpoint or function() end
    local salt=rng:integer(1,1999)
    local flow=x-29
    local bank=y-27
    ellipse(x-7,y+3,105,39,13,28,30,.89)
    -- A continuous broken shelf joins the foreground faces. Keep the
    -- silhouette inside the old bank so it does not invent a blocked route.
    for side=-1,1,2 do
        local edge=side<0 and x-118 or x+92
        local near=flow+side*12
        local mid=(edge+near)*.5
        poly(paint,{{edge,bank-5},{mid,bank-10},{near,bank-7},
            {near+side*2,bank+12},{mid,bank+17},{edge,bank+10}},
            37,47,45,.85,salt+side)
    end
    for i=0,10 do
        if i%3==0 then checkpoint() end
        local xx=x-99+i*18+rng:integer(-4,4)
        local yy=bank+rng:integer(-4,5)+floor(sin(i*.65)*4)
        local width,height=rng:integer(19,31),rng:integer(15,27)
        local notch=xx>flow-13 and xx<flow+15
        if not notch then
            local wet=max(0,1-math.abs(xx-flow)/58)
            local stone=((salt+i*7)%11-5)*1.6
            local skew=((salt+i*11)%7-3)*.65
            local lx,cx,rx=xx-width,xx-width*.05,xx+width*.73
            local ridge=xx+width*.24
            local front={{lx,yy},{cx,yy+1},{rx,yy-5},{rx-width*.17,yy+10},
                {cx-width*.24,yy+14},{lx+width*.18,yy+11}}
            local top={{lx,yy},{xx-width*.57,yy-height*.83},{ridge,yy-height},
                {xx+width*.69,yy-height*.47},{rx,yy-5},{cx,yy+1}}
            poly(paint,front,52+stone-wet*12,60+stone-wet*5,54+stone+wet*8,1,salt+i*5)
            poly(paint,{{lx,yy},{cx,yy+1},{cx-width*.24,yy+14},{lx+width*.18,yy+11}},
                71+stone-wet*19,77+stone-wet*11,66+stone+wet*4,.88,salt+i*9)
            poly(paint,top,91+stone-wet*15,103+stone-wet*6,89+stone+wet*5,1,salt+i*7)
            poly(paint,{{ridge,yy-height},{xx+width*.69,yy-height*.47},{rx,yy-5},
                {cx,yy+1},{cx+width*.20,yy-height*.46}},
                63+stone-wet*12,79+stone-wet*5,76+stone+wet*5,.76,salt+i*12)
            poly(paint,{{lx,yy},{xx-width*.57,yy-height*.83},{ridge,yy-height},
                {ridge-width*.06,yy-height+3},{xx-width*.51,yy-height*.73}},
                146+stone-wet*20,146+stone-wet*12,118+stone-wet*3,.74,salt+i)
            -- Offset opposing mineral layers at the fracture; don't continue
            -- the seam through the void between blocks.
            for k=1,3 do
                local cy=yy+1+k*2
                local ax=lx+4+k
                local bx=cx-3+skew
                local ex=rx-5-k
                poly(paint,{{ax,cy},{bx,cy+2},{ex,cy-4},{ex-2,cy-2},
                    {bx,cy+3},{ax+2,cy+1}},25,35,38,.50+wet*.19)
                if k<3 then
                    poly(paint,{{ax+2,cy+1},{bx,cy+3},{ex-2,cy-2},
                        {ex-3,cy-1},{bx,cy+4}},131-wet*19,137-wet*9,108+wet*4,.49)
                end
            end
            for k=1,2 do
                local tx=xx-width*.59+k*width*.24
                local ty=yy-height*.64+k*3+skew
                poly(paint,{{tx,ty},{tx+width*.56,ty-4},{tx+width*.52,ty-2},
                    {tx+width*.07,ty+2}},37,51,48,.56)
            end
            -- Moss occupies the shallower, drier shoulder instead of
            -- crossing the water gap as a flat green overlay.
            for k=1,3 do
                local mx=xx-width*(.55-k*.13)+((salt+i*k)%5-2)
                local my=yy-height*(.39+k*.07)+skew
                local size=width*(.16+(salt+k*i)%7*.014)
                ellipse(mx,my,size,2.4+k*.45,43,59,38,.62-wet*.27)
                ellipse(mx-.7,my-.7,size*.78,1.3+k*.25,102,115,63,.51-wet*.25)
            end
        end
    end
    for yy=y-31,y+34 do
        if (yy-y+31)%9==0 then checkpoint() end
        for xx=x-103,x+83 do
            local u,v=(xx-x+5*sin((yy-y)*.12))/84,(yy-y)/24
            local q=u*u+v*v
            local rim=1+sin(xx*.11+v*5)*.11+sin(yy*.45+salt)*.13
            if q<rim then
                local depth=1-q/rim
                local swell=sin(xx*.12+yy*.31)*sin(yy*.18-xx*.061)
                local shallow=math.max(0,1.05-depth*2.35)
                local lit=math.max(0,.70-u*.34-v*.15)
                local ray=math.max(0,sin(yy*.97+swell*2.1+xx*.035)-.38)*1.5
                local gravel=((xx*29+yy*61+salt)%23)/23
                local bank=math.max(0,1-depth*11)
                local wet=bank*(.46+.28*gravel)
                local rill=shallow*lit*(.35+.65*gravel)
                local fall=math.max(0,1-((xx-flow)/42)^2-((yy-y)/19)^2)
                local foam=math.max(0,1-math.abs(depth-.13)*33)
                    *math.max(0,sin(xx*.23+yy*.18+salt*.09))
                local r=15+shallow*21+ray*(7+lit*9)+wet*41+foam*55+fall*11
                local g=47+shallow*44+ray*(13+lit*18)+rill*24+foam*67+fall*35
                local b=64+shallow*42+ray*(14+lit*20)+rill*18+foam*64+fall*39
                paint(xx,yy,r,g,b,.86+bank*.11)
            end
        end
    end
    local upper=y-49
    local lip={{flow-14,upper},{flow-10,upper-4},{flow+9,upper-5},{flow+16,upper-1},
        {flow+7,upper+3},{flow-11,upper+4}}
    poly(paint,lip,65,112,112,.95,salt)
    -- Broad reflected spill, then tight whitewater below the drop.
    ellipse(flow+2,y+2,47,14,92,181,173,.34)
    ellipse(flow+2,y+1,19,7,164,218,208,.19)
    for i=0,50 do
        if i%12==0 then checkpoint() end
        local lower=i/50
        local wide=10+lower*6
        local cx=flow+sin(i*.18)*1.3+i*.06
        -- One sheet leaves the lip; a darker fold separates the two thicker
        -- ribbons as they fall. Backlight fades into impact spray at the pool.
        local fold=-1.7+sin(i*.125)*1.25
        for dx=-floor(wide),floor(wide) do
            local edge=1-math.abs(dx)/(wide+1)
            local ribbon=max(0,1-math.abs(dx-fold+4.4)/6.7,
                1-math.abs(dx-fold-5.3)/5.5)
            local seam=max(0,1-math.abs(dx-fold)*.74)*max(0,1-math.abs(lower-.52)*2)
            local filament=(sin(dx*1.41+i*.09)+sin(dx*3.1-i*.22)+2)*.25
            local core=max(0,ribbon*.82+filament*.32-seam*.49)
            local spray=max(0,(lower-.68)/.32)
            local tone=core*103+spray*22
            paint(floor(cx+dx),upper+i,102+tone,155+tone*.68,163+tone*.57,
                edge^0.73*(.31+core*.52)*(1-spray*.13))
        end
    end
    -- Irregular expanding broken crests, centered where the main sheet
    -- strikes. Reuse the basin raster and avoid touching the shoreline.
    for i=1,3 do
        for step=1,28 do
            local a=(step/29)*math.pi
            local pulse=.5+.5*sin(step*1.53+salt*.17+i)
            if pulse>.37 then
                local ex=flow+3+cos(a)*(8+i*7)+sin(step*2.23+i)*1.4
                local ey=y-1+sin(a)*(2+i*2.7)+i*1.1
                ellipse(ex,ey,1.3+i*.52,.66+i*.10,229,242,223,
                    (.20+.29*pulse)*(1-i*.15))
            end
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
