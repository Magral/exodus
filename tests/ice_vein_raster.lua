-- Verify the ice renderer is deterministic and the vein changes only its visual vicinity.
local glacier=require "presentation.glacier"
local camera=require "presentation.camera"
local world={seed=1636322452,planet={temperature=-42},ice_shelves={},
    resources={{x=560,y=255,vein=.18}}}
local width,height=560,255
local noop=function() end
local a=glacier.rasterize(world,width,height,noop)
assert(#a==width*height*4)
assert(a==glacier.rasterize(world,width,height,noop))
world.resources={}
local b=glacier.rasterize(world,width,height,noop)
assert(a~=b)
local changed=0
for y=0,height-1 do
    for x=0,width-1 do
        local i=(y*width+x)*4+1
        if a:sub(i,i+3)~=b:sub(i,i+3) then
            local v=camera.source_row(height-y-.5,height)
            local sx=math.floor(camera.source_x(x+.5,width,v))
            local sy=math.min(height-1,math.floor(height*(1-v)))
            assert(math.abs(sx-280)<22 and math.abs(sy-height/2)<20,
                "vein modified distant terrain")
            changed=changed+1
        end
    end
end
assert(changed>40 and changed<1500)
print("EXODUS: ice vein raster OK")
