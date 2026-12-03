-- Eridan's bark and foliage silhouettes use the shared volume renderer.
local volume = require "visual_core.volume_sprite"
local random = require "visual_core.random"

local M = { size = 96 }
local function capsule(x1,y1,x2,y2,r)
    return { kind="capsule",x1=x1,y1=y1,x2=x2,y2=y2,radius=r }
end
local function ell(x,y,rx,ry,angle)
    return { x=x,y=y,rx=rx,ry=ry,angle=angle }
end
local function material(seed,low,high,rim,roughness)
    return {seed=seed,low_color=low,high_color=high,rim_color=rim,
        roughness=roughness,cells=13,blend=3,depth=16,bevel=13,
        ambient=.44,specular=.06,gloss=8,rim_strength=.16,
        light_x=-.60,light_y=-.72,light_z=.79}
end
function M.rasterize(seed, checkpoint)
    checkpoint=checkpoint or function() end
    local rng=random.new(seed):fork("exodus.eridan.canopy")
    local bend=rng:float(-8,8)
    local trunk={capsule(49,77,49+bend,32,5),capsule(48,71,41,79,3),
        capsule(49,70,59,80,3),capsule(47+bend,52,29+bend,34,3),
        capsule(51+bend,50,67+bend,31,3)}
    local bark=volume.generate(M.size,M.size,trunk,
        material(seed,{.095,.079,.062},{.42,.34,.25},{.53,.39,.27},.29))
    checkpoint()
    local leaves={}
    for i=1,5 do
        local y=15+i*8+rng:float(-4,4)
        local width=8+i*3+rng:float(-3,4)
        leaves[#leaves+1]=ell(49+bend+i*.4,y,width,rng:float(7,11),rng:float(-.37,.37))
        if i>=2 then
            local sign=i%2==0 and -1 or 1
            leaves[#leaves+1]=ell(49+bend+sign*width*.70,y+2,width*.52,6.6,sign*.40)
        end
    end
    local leaf=volume.generate(M.size,M.size,leaves,
        material(seed,{.07,.15,.13},{.39,.53,.34},{.52,.62,.40},.48))
    local rgba={}
    for i=1,#leaf,4 do
        local lr,lg,lb,la=leaf:byte(i,i+3)
        local br,bg,bb,ba=bark:byte(i,i+3)
        local k=la/255
        local under=ba/255*(1-k)
        local a=k+under
        if a>0 then
            rgba[#rgba+1]=string.char(math.floor((lr*k+br*under)/a+.5),
                math.floor((lg*k+bg*under)/a+.5),math.floor((lb*k+bb*under)/a+.5),math.floor(a*255+.5))
        else rgba[#rgba+1]="\0\0\0\0" end
    end
    return table.concat(rgba)
end
return M
