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
                local grain=(flecks-9)*.95
                local curve=unit(.53+.43*(-v)+.15*(-u)+ribs)
                local under=sin((u/(.20+abs(v)))*22+seed)*9
                local rr,gg,bb
                if top then
                    rr=92+curve*100+warm*11+rim*15+grain
                    gg=42+curve*49+warm*16+rim*10+grain*.66
                    bb=36+curve*36+warm*5+grain*.51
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
    -- Low contact shadows below the log and its three separate crowns.
    ellipse(x+4,y+1,size*.64,size*.17,8,15,12,.87)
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
    for i,layout in ipairs({{-.26,.18,.24},{.27,.23,.26},{.02,.37,.36}}) do
        local drift=((seed%9)-4)*.009*i
        local stem=x+size*(layout[1]+drift)
        local height=size*layout[2]
        local top=y-height
        local lean=size*(i-2)*.07
        for yy=floor(top),floor(y-1) do
            local t=unit((y-yy)/height)
            local ax=stem+lean*t*t
            local width=size*(.035-.016*t)
            for xx=floor(ax-width-1),floor(ax+width+1) do
                local v=(xx-ax)/max(.5,width)
                local l=unit(.81-v*.30+sin(yy*1.83+seed)*.10)
                paint(xx,yy,63+54*l,49+40*l,33+26*l,unit((1.27-abs(v))*2))
            end
        end
        cap(paint,stem+lean,top,size*layout[3],size*layout[3]*.37,seed+i*7,(seed%13)/13)
    end
end

return M
