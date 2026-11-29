local warm = {grassland = true, deciduous_forest = true, grassytwo = true, prairie = true,
    plains = true, grove = true, mediterranean = true, savanna = true, mesa = true,
    mesa_redwood = true, desert = true, sandstone_desert = true}
local wet = {rainforest = true, rainforest_swamp = true, swamp = true, mangrove = true}
local cold = {frost = true, taiga = true, tundra = true, icesheet = true, snowy_grassland = true,
    cold_desert = true, mountain = true, coniferous_forest = true}
local violet = {mushroom = true, magical_forest = true, bamboo = true}

local function mix(color, horizon, weight)
    local result = "#"
    for offset = 2, 6, 2 do
        local first = tonumber(color:sub(offset, offset + 1), 16)
        local second = tonumber(horizon:sub(offset, offset + 1), 16)
        result = result .. ("%02x"):format(math.floor(first + (second - first) * weight + 0.5))
    end
    return result
end

local function atmosphere(base, sky, horizon, tint, strength)
    return lighthouse.merge(base, {
        lighting = {shadows = {intensity = strength}},
        sun = {visible = true},
        sky = {sky_color = {day_sky = sky, day_horizon = horizon, dawn_sky = sky, dawn_horizon = horizon},
            fog = {fog_color = horizon:sub(1, 7) .. "ff"}},
        clouds = {color = tint:sub(1, 7) .. "d8"},
    })
end

local function dawn_profile(id, day)
    local colors = day.sky.sky_color
    local sky = mix(colors.day_sky, violet[id] and "#b4a1cf" or "#b5b5cb", 0.35)
    local horizon = mix(colors.day_horizon, wet[id] and "#bbc9bf" or (cold[id] and "#d3cadf" or "#e2bdac"), 0.4)
    return atmosphere(day, sky, horizon, horizon, 0.3)
end

local function dusk_profile(id, day)
    local colors = day.sky.sky_color
    if violet[id] then
        return atmosphere(day, mix(colors.day_sky, "#876284", 0.5),
            mix(colors.day_horizon, "#bc8eaa", 0.5), "#b99ab9", 0.28)
    end
    local sky = mix(colors.day_sky, "#788da9", 0.55)
    local horizon = mix(colors.day_horizon, wet[id] and "#879c99" or (cold[id] and "#acb8ce" or "#c3a5b6"), 0.55)
    return atmosphere(day, sky, horizon, horizon, 0.28)
end

local function wet_profile(id, day)
    local template = lighthouse.get_preset(id == "rainforest" and "Heavy Rain" or "Foggy")
    return lighthouse.merge(template, {
        lighting = {static = day.lighting.static,
            bloom = {strength_factor = id == "rainforest" and 2.17558254883354 or 2.04800505090563}},
        sky = {fog = {fog_color = mix(day.sky.sky_color.day_horizon, "#94aaa6", 0.65) .. "ff",
            fog_distance = 150, fog_start = 0.4}},
        sun = {visible = true},
    })
end

local function late_profile(id, day)
    local sky, horizon = day.sky.sky_color.day_sky, day.sky.sky_color.day_horizon
    if warm[id] then
        local golden = lighthouse.get_scene_profile("Golden Hour").sky.sky_color
        local late_sky = mix(sky, golden.day_sky, 0.45)
        local late_horizon = mix(horizon, golden.day_horizon, 0.55)
        return atmosphere(day, late_sky, late_horizon, late_horizon, 0.42), "Golden Hour"
    elseif wet[id] then
        return wet_profile(id, day), id == "rainforest" and "Monsoon" or "Wet Mist"
    elseif cold[id] then
        return atmosphere(day, mix(sky, "#8cabc8", 0.4), mix(horizon, "#bdcbe0", 0.45), "#b5c4da", 0.3),
            id == "frost" and "Crystal Glow" or "Blue Haze"
    elseif violet[id] then
        return atmosphere(day, mix(sky, "#a18bc4", 0.4), mix(horizon, "#c7a8cd", 0.45), "#ceb8d7", 0.32), "Violet Haze"
    elseif id == "grayness" then
        return lighthouse.merge(lighthouse.get_preset("Overcast"), {
            lighting = {static = day.lighting.static},
            sky = {fog = {fog_color = "#aebbb7ff", fog_distance = 190, fog_start = 0.5}},
        }), "Silver Mist"
    elseif id == "fiery" then
        return atmosphere(day, "#a99a93", "#c3a78c", "#bba591", 0.4), "Dust Veil"
    end
    return atmosphere(day, mix(sky, "#a6c2d9", 0.2), horizon, horizon, 0.32), "Sea Haze"
end

local function register_phase(family, label, profile, description)
    return lighthouse.add_biome_profile(family.title .. " " .. label, profile, description)
end

local function register_family_variants(family)
    if family.id == "caves" then
        family.phases = {underground = family.day, deep = family.night}
        family.labels = {underground = "Underground", deep = "Deep Cave"}
        return
    end
    local id = family.id
    local day = lighthouse.get_scene_profile(family.day)
    if family.phase_glow_strength then
        day.lighting.bloom.strength_factor = family.phase_glow_strength
    end
    local late, late_label
    if family.late then
        late_label = family.late_label
    else
        late, late_label = late_profile(id, day)
    end
    local labels = {
        dawn = wet[id] and "Mist Dawn" or (violet[id] and "Lavender Dawn" or "Sunrise"),
        day = "Day", late = late_label, dusk = violet[id] and "Crimson Dusk" or "Dusk", night = "Night",
    }
    family.labels = labels
    family.phases = {
        day = family.day, night = family.night,
        dawn = register_phase(family, labels.dawn, dawn_profile(id, day), "Early light and mist."),
        dusk = register_phase(family, labels.dusk, dusk_profile(id, day), "Soft evening light."),
        late = family.late or register_phase(family, labels.late, late, wet[id] and "Dense mist." or "Late afternoon atmosphere."),
    }
end

function lighthouse.register_biome_variants()
    for _, family in pairs(lighthouse.biome_families) do
        register_family_variants(family)
    end
end