local M={}
local function path() return sys.get_save_file("exodus","audio_settings") end
function M.load()
    local ok,value=pcall(function() return sys.load(path()) end)
    return not (ok and type(value)=="table" and value.enabled==false)
end
function M.save(enabled)
    local ok,value=pcall(function() return sys.save(path(),{enabled=enabled==true}) end)
    return ok and value==true
end
return M
