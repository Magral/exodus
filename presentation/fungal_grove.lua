-- Compact Eridan foreground colonies. The same painter and ground projection
-- as the forest are used; silhouettes never become obstacles or pick-ups.
local M={}
local min,max,floor,sqrt,sin,abs=math.min,math.max,math.floor,math.sqrt,math.sin,math.abs
local function unit(x) return min(1,max(0,x)) end

local function cap(paint,cx,cy,rx,ry,seed,warm)
    for y=floor(cy-ry-2),floor(cy+ry+2) do
        for x=floor(cx-rx-2),floor(cx+rx+2) do
            local u,v=(x-cx)/rx,(y-cy)/ry
            local ribs=sin(u*14+seed*.81)*.05
            local edge=u*u+v*v+sin(u*10+seed*.23)*.08
            if edge<1.04 then
                local root=sqrt(max(0,1-u*u))
                local top=v < .14+u*.16
                local rim=unit(1-abs(v-(.14+u*.16)) * 14)
                local flecks=(x*31+y*11+seed*17)%19
                local grain=(flecks-9)*1.25
                local curve=unit(.53+.43*(-v)+.15*(-u)+ribs)
                local under=sin((u/(.20+abs(v)))*30+seed)*13
                local spot=(x*31+y*11+seed)%29<3 and unit((-v+.6)*.8)*26 or 0
                local sheen=unit(1-abs(v+.44+u*.36)*5)*unit(1-u*u)
                local rr,gg,bb
                if top then
                    rr=92+curve*104+warm*11+rim*21+grain+spot+23*sheen
                    gg=42+curve*49+warm*16+rim*15+grain*.66+spot*.7+19*sheen
                    bb=36+curve*36+warm*5+grain*.51+spot*.43+11*sheen
                else
                    local lip=unit(1-(root-v)*5)
                    rr,gg,bb=68+36*lip+under+rim*18,49+24*lip+under*.55+rim*16,32+under*.34+rim*10
                end
                paint(x,y,rr,gg,bb,unit((1.04-edge)*9))
            end
        end
    end
end

function M.draw(paint,ellipse,x,y,size,seed)
    -- Contact shadows and exposed roots connect the taller crowns to the bank.
    ellipse(x+4,y+1,size*.64,size*.17,8,15,12,.87)
    for i=1,5 do
        local sign=i%2==0 and 1 or -1
        local length=size*(.17+.028*i)
        local ox=x+sign*size*(.17+.033*i)
        local oy=y+i*.58-2
        for t=0,floor(length) do
            local q=t/length
            local rx=floor(ox+sign*t)
            local ry=floor(oy+size*(.09+.02*i)*q*q+sin(q*3+i)*1.2)
            local bark=sin(rx*1.12+ry*.69+seed)*8
            paint(rx,ry+1,19,23,17,.75*(1-q*.59))
            paint(rx,ry,71+bark,54+bark,36+bark*.6,.91*(1-q*.55))
            if q<.63 then paint(rx,ry-1,104+bark,82+bark,53+bark*.7,.68*(1-q)) end
        end
    end
    for xx=floor(x-size*.54),floor(x+size*.54) do
        local u=(xx-x)/(size*.54)
        local width=max(.1,1-u*u)
        for yy=floor(y-size*.15*width),floor(y+size*.06*width) do
            local f=(yy-y)/(size*.20)
            local stain=sin(xx*.95+yy*.3+seed)*9+(xx*13+yy*31+seed)%7
            local moss=unit(sin(xx*.37+seed*.14)-.48)*.8
            local rr,gg,bb=51-16*f+stain,37-13*f+stain,26-9*f+stain*.55
            paint(xx,yy,rr-moss*13,gg+moss*44,bb+moss*4,.94)
        end
    end
    for i,layout in ipairs({{-.19,.52,.36},{.27,.34,.29},{-.34,.22,.21},{.15,.17,.22}}) do
        local drift=((seed%9)-4)*.009*i
        local stem=x+size*(layout[1]+drift)
        local height=size*layout[2]
        local top=y-height
        local lean=size*(i-2)*.065
        for yy=floor(top),floor(y-1) do
            local t=unit((y-yy)/height)
            local ax=stem+lean*t*t
            local width=size*(.045-.025*t)
            for xx=floor(ax-width-1),floor(ax+width+1) do
                local v=(xx-ax)/max(.5,width)
                local l=unit(.78-v*.38+sin(yy*1.83+seed)*.12)
                paint(xx,yy,63+54*l,49+40*l,33+26*l,unit((1.27-abs(v))*2))
            end
        end
        cap(paint,stem+lean,top,size*layout[3],size*layout[3]*.37,seed+i*7,(seed%13)/13)
    end
end

return M
