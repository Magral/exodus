-- Real Visual-Core volume raster: deterministic, opaque centre and clear margins.
local actors=require "presentation.actors"
local size=actors.size
local function sample(p,x,y)
    return p:byte((y*size+x)*4+1,(y*size+x)*4+4)
end
local forest=actors.rasterize("fauna")
local ice=actors.rasterize("ice_fauna")
for _,entry in ipairs({{"fauna",forest},{"ice_fauna",ice}}) do
    local kind,pixels=entry[1],entry[2]
    assert(#pixels==size*size*4 and pixels==actors.rasterize(kind))
    local _,_,_,edge=sample(pixels,0,0)
    local _,_,_,centre=sample(pixels,48,54)
    assert(edge==0 and centre>200)
    local opaque,clear=0,0
    for i=4,#pixels,4 do
        local a=pixels:byte(i)
        if a==255 then opaque=opaque+1 elseif a==0 then clear=clear+1 end
    end
    assert(opaque>500 and clear>1000)
end
local fr,fg,fb=sample(forest,48,54)
local ir,ig,ib=sample(ice,48,54)
assert(fr>fb and ib>ir)
assert(forest~=ice)
print("EXODUS: fauna raster OK")
