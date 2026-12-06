-- Shared hangar/field art. Painter order: feet and ramp, hull, nacelles,
-- windows and lights. Coordinates are in the existing 96 px actor slot.
local M={}
local faces={
    {0x161b22,7, 25,50, 34,50, 30,72, 18,74, 15,70, 24,65},
    {0x59606a,9, 18,70, 29,68, 34,71, 29,75, 16,76, 14,73},
    {0x1e252b,5, 65,57, 74,55, 80,72, 87,75, 89,79, 74,80, 68,72},
    {0x5d6162,7, 75,74, 85,74, 91,78, 86,81, 74,81, 71,78},
    {0x24292d,8, 41,55, 61,56, 70,78, 56,87, 42,83, 39,79},
    {0x726856,12, 46,58, 60,60, 67,77, 55,84, 42,81},
    {0xb2a58b,5, 46,64, 62,64, 63,66, 45,67},
    {0xb2a58b,5, 44,70, 64,69, 65,71, 44,73},
    {0xbab39a,4, 43,77, 66,75, 67,77, 43,80},
    {0x24292c,6, 14,40, 30,25, 57,20, 77,32, 82,51, 74,65, 36,68, 19,60},
    {0x46525c,13, 14,40, 25,34, 36,52, 33,65, 18,59, 12,49},
    {0x4a5154,12, 32,51, 66,47, 81,49, 74,65, 63,69, 39,67, 33,63},
    {0x8e9694,20, 14,40, 30,25, 57,20, 77,32, 79,45, 59,53, 34,52},
    {0x6a777e,14, 28,27, 38,17, 58,17, 78,30, 82,37, 64,38, 48,31},
    {0xb4bbb1,13, 39,17, 56,16, 65,20, 55,23, 35,23},
    {0x373f43,9, 37,24, 56,24, 69,31, 67,35, 54,34, 36,29},
    {0x245067,10, 39,25, 54,25, 58,28, 54,31, 38,28},
    {0x294a5d,9, 59,28, 67,32, 66,34, 57,32},
    {0x81afbb,6, 40,25, 53,25, 56,27, 40,26},
    {0x5a6569,12, 31,34, 42,32, 56,37, 52,46, 34,47, 24,43},
    {0x929e9d,9, 28,36, 34,34, 45,36, 37,39, 26,40},
    {0xad7639,11, 64,42, 77,37, 78,42, 62,50, 56,51, 57,47},
    {0x1b201f,7, 43,51, 62,49, 68,61, 63,68, 42,65, 39,60},
    {0xe4aa67,13, 44,52, 61,50, 65,55, 62,56, 59,53, 46,55, 43,62, 41,60},
    {0xe68c41,9, 47,57, 57,55, 60,61, 57,64, 45,63},
    {0xffcf82,6, 47,60, 55,58, 56,60, 46,62},
    -- Engine pods have flat top decks and darker, recessed fore faces.
    {0x26313a,8, 7,39, 17,30, 28,30, 35,42, 32,54, 18,62, 7,56, 4,48},
    {0x7d8b8d,16, 7,39, 17,30, 28,30, 32,40, 24,45, 12,47, 4,45},
    {0x505c64,12, 13,48, 25,46, 32,41, 32,52, 19,59, 12,56},
    {0xad783b,9, 8,39, 19,34, 22,35, 12,41, 7,42},
    {0x243b4b,5, 6,47, 11,48, 13,54, 8,54, 5,52},
    {0x7ed5ee,5, 7,48, 10,49, 11,52, 8,52},
    {0x2d353d,9, 72,40, 83,32, 91,36, 93,53, 88,65, 77,68, 68,58},
    {0x818b8c,17, 72,40, 83,32, 91,36, 91,43, 82,51, 70,53},
    {0x4c5a62,12, 76,54, 83,52, 92,44, 92,54, 87,64, 78,67},
    {0xaf7840,10, 77,42, 84,36, 89,38, 88,40, 83,39, 78,45},
    {0x213341,6, 71,55, 77,55, 80,61, 76,64, 72,61},
    {0x7cd4ee,6, 73,56, 76,56, 78,60, 76,62, 74,60},
    -- Recessed service panels follow the hull planes, not the screen axes.
    {0x3e494d,9, 17,43, 25,40, 30,46, 22,49},
    {0x84918f,9, 18,43, 25,41, 28,45, 22,47},
    {0x37434a,6, 19,56, 27,58, 29,61, 21,59},
    {0x3c4749,7, 37,47, 49,44, 54,46, 42,49},
    {0x91968a,7, 38,47, 48,45, 51,46, 42,48},
    {0x39464d,7, 65,55, 74,52, 73,56, 66,59},
    {0xa8aca1,6, 66,55, 72,53, 72,54, 66,57},
    -- The cockpit frame, canopy reflections and separate instrument ports.
    {0xced4c6,5, 38,23, 55,23, 55,24, 38,24},
    {0x19333e,4, 55,25, 57,26, 55,31, 53,31},
    {0xb4dae2,5, 42,26, 49,26, 51,27, 44,27},
    {0x22343c,6, 8,43, 13,41, 21,38, 21,40, 12,44},
    {0x94a2a3,5, 8,42, 13,40, 21,37, 21,38, 12,43},
    {0x283941,7, 82,45, 88,42, 88,44, 82,47, 77,50, 77,48},
    {0xa0aaa6,5, 82,44, 88,41, 88,42, 82,46, 77,49, 77,48},
    -- Warm guidance lamps remain local to the boarding ramp.
    {0xc98d49,6, 43,57, 45,56, 45,59, 43,60},
    {0xffd49a,4, 43,57, 44,57, 44,58, 43,59},
    {0xeeb266,5, 62,55, 64,55, 65,58, 64,59},
    {0x313533,6, 34,41, 47,39, 48,41, 35,43},
    {0xb0a68d,5, 34,43, 48,41, 48,42, 35,44},
    {0x9f4d36,5, 86,52, 90,50, 90,52, 86,55}
}
local function inside(f,x,y)
    local hit=false
    local j=#f-1
    for i=3,#f-1,2 do
        local yi,yj=f[i+1],f[j+1]
        if (yi>y)~=(yj>y) and x<(f[j]-f[i])*(y-yi)/(yj-yi)+f[i] then hit=not hit end
        j=i
    end
    return hit
end
local offsets={.25,.75}
local function channel(v) return math.max(0,math.min(255,v)) end
function M.rasterize(size)
    assert(size==96)
    local samples={}
    for _,f in ipairs(faces) do
        local minx,miny,maxx,maxy=size,size,0,0
        for i=3,#f-1,2 do
            local x,y=f[i],f[i+1]
            minx,miny,maxx,maxy=math.min(minx,x),math.min(miny,y),math.max(maxx,x),math.max(maxy,y)
        end
        local base=f[1]
        local r,g,b=math.floor(base/65536),math.floor(base/256)%256,base%256
        for y=miny,maxy-1 do
            for x=minx,maxx-1 do
                -- Deterministic low-contrast surface wear at two spatial scales.
                -- Applied only to existing painted surfaces, with restrained contrast.
                local grain=(x*17+y*23+x*y)%7-3
                local mottled=(math.floor(x/3)*31+math.floor(y/3)*17+math.floor(x/3)*math.floor(y/3)*7)%5-2
                local weather=f[2]>=9 and mottled or 0
                local light=math.floor(f[2]*(.75-(y-miny)/math.max(1,maxy-miny)))+grain+weather
                local value=channel(r+light)*65536+channel(g+light)*256+channel(b+light)
                for iy,dy in ipairs(offsets) do
                    for ix,dx in ipairs(offsets) do
                        if inside(f,x+dx,y+dy) then samples[(y*size+x)*4+(iy-1)*2+ix]=value end
                    end
                end
            end
        end
    end
    local pixels={}
    for p=0,size*size-1 do
        local r,g,b,n=0,0,0,0
        for i=1,4 do
            local c=samples[p*4+i]
            if c then r,g,b,n=r+math.floor(c/65536),g+math.floor(c/256)%256,b+c%256,n+1 end
        end
        pixels[p+1]=n==0 and "\0\0\0\0" or string.char(math.floor(r/n),math.floor(g/n),math.floor(b/n),math.floor(255*n/4))
    end
    return table.concat(pixels)
end
return M
