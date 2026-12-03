-- Deterministic preview catalog. Construction never mutates the pilot profile.
local random = require "visual_core.random"
local M = {}
local biomes = {
    forest = { label = "Влажный лес", gravity = {.72,1.20}, temp = {6,29}, pressure = {.75,1.35} },
    arid = { label = "Сухое плато", gravity = {.53,1.30}, temp = {16,52}, pressure = {.24,.79} },
    frozen = { label = "Ледяное нагорье", gravity = {.48,1.18}, temp = {-74,-15}, pressure = {.18,.84} },
    marsh = { label = "Туманное болото", gravity = {.67,1.28}, temp = {4,25}, pressure = {.88,1.59} },
}
local choices = {"arid","frozen","marsh","forest"}
local systems = {"Эридан","Вега","Лебедь"}
local roman = {"I","II","III","IV","V"}

local function generate_planet(seed, system, orbit, starter)
    local id = system .. ":" .. orbit
    local world_seed = random.hash(seed, "exodus.genesis.1:"..id)
    local rng = random.new(world_seed)
    local ice_route = system==1 and orbit==2
    local kind = starter and "forest" or (ice_route and "frozen" or rng:pick(choices))
    local biome = biomes[kind]
    local fields = rng:fork("physical")
    return {
        id=id, seed=world_seed, name=systems[system].." "..roman[orbit],
        biome=kind, biome_label=biome.label, starter=starter, landable=starter or ice_route,
        gravity=fields:float(biome.gravity[1],biome.gravity[2]),
        temperature=fields:integer(biome.temp[1],biome.temp[2]),
        pressure=fields:float(biome.pressure[1],biome.pressure[2]),
    }
end

function M.catalog(seed)
    local result = {}
    for system=1,#systems do
        local list = {}
        local count = system==1 and 4 or random.new(seed):fork("exodus.genesis.orbits."..system):integer(2,5)
        for orbit=1,count do list[orbit]=generate_planet(seed,system,orbit,system==1 and orbit==4) end
        result[system]={id=system,name=systems[system],planets=list}
    end
    return result
end

function M.expedition_seed(profile_seed, planet, ordinal)
    -- Preserve the existing Eridan sector sequence, including profiles already in use.
    if planet.starter then return random.hash(profile_seed,"expedition:"..ordinal) end
    return random.hash(planet.seed,"expedition:"..ordinal)
end

return M
