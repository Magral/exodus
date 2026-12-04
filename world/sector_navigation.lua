-- Compact ice obstacles. The 130-unit central corridor is guaranteed by construction.
local random=require "visual_core.random"
local M={padding=7}
function M.ice(seed,width,height)
    local rng=random.new(seed):fork("exodus.navigation.ice.v1")
    local shelves={}
    for i=1,5 do
        for row=1,2 do
            local x=(i-.5)*width/5+rng:integer(-41,41)
            local y=(row==1 and 104 or height-104)+rng:integer(-16,16)
            shelves[#shelves+1]={x=x,y=y,r=rng:integer(26,41)}
        end
    end
    return shelves
end
function M.blocked(shelves,x,y,padding)
    for _,s in ipairs(shelves) do
        local dx,dy=x-s.x,y-s.y
        if dx*dx+dy*dy<(s.r+padding)^2 then return true end
    end
    return false
end
-- Check strike visibility against the same physical shelves, without sampling a line.
function M.clear_segment(shelves,ax,ay,bx,by)
    local dx,dy=bx-ax,by-ay
    local len=dx*dx+dy*dy
    for _,s in ipairs(shelves) do
        local t=len>0 and math.max(0,math.min(1,((s.x-ax)*dx+(s.y-ay)*dy)/len)) or 0
        local sx,sy=ax+t*dx-s.x,ay+t*dy-s.y
        if sx*sx+sy*sy<s.r*s.r then return false end
    end
    return true
end
function M.move(shelves,entity,x,y)
    -- Separate axes allow sliding rather than sticking at the face of an ice shelf.
    if not M.blocked(shelves,x,entity.y,M.padding) then entity.x=x end
    if not M.blocked(shelves,entity.x,y,M.padding) then entity.y=y end
end
function M.clear_spawn(shelves,entity,clear_y)
    if M.blocked(shelves,entity.x,entity.y,18) then
        local center=entity.y
        for _,dy in ipairs({-38,38,-76,76}) do
            local y=center+dy
            if y>=40 and y<=470 and not M.blocked(shelves,entity.x,y,18) then
                entity.y=y
                return
            end
        end
        -- Preserve the existing horizontal distribution, independently of other streams.
        entity.y=clear_y
    end
end
return M
