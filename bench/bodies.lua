-- The same work in Lua, as a game in it is written: a table a body with a name
-- for each number, and a table a row of the map. The checksum is the same.
local many = 4000
local rounds = 250
local tiles_wide = 64
local floor = math.floor

local function spawned(seed)
    return {
        x = seed % 1024,
        y = seed * 7 % 1024,
        z = seed % 64,
        dx = seed % 33 - 16,
        dy = seed % 29 - 14,
        dz = seed % 8,
        health = 2 + seed % 8,
        rest = 0,
    }
end

local function stepped(world, tiles)
    for at = 1, #world do
        local one = world[at]
        local dz = one.dz - 0.5
        local x = one.x + one.dx * 0.0625
        local y = one.y + one.dy * 0.0625
        local z = one.z + dz * 0.0625
        if x < 0 or x >= 1024 then
            x = x - one.dx * 0.0625
            one.dx = -one.dx
        end
        if y < 0 or y >= 1024 then
            y = y - one.dy * 0.0625
            one.dy = -one.dy
        end
        if z < 0 then
            z = 0
            dz = -dz
            one.health = one.health - 1
        end
        one.x = x
        one.y = y
        one.z = z
        one.dz = dz
        local tile = tiles[floor(y * 0.0625) + 1][floor(x * 0.0625) + 1]
        if one.rest > 0 then
            one.rest = one.rest - 1
        elseif tile == 1 then
            one.health = one.health - 3
            one.rest = 16
        elseif tile == 2 then
            one.health = one.health + 2
            one.rest = 8
        end
    end
end

-- The last body takes the place of a dead one, so what is left stays in a run.
local function buried(world)
    local at = 1
    while at <= #world do
        if world[at].health <= 0 then
            world[at] = world[#world]
            world[#world] = nil
        else
            at = at + 1
        end
    end
end

local tiles = {}
for y = 0, tiles_wide - 1 do
    local row = {}
    for x = 0, tiles_wide - 1 do
        row[x + 1] = (x * 5 + y * 3) % 7
    end
    tiles[y + 1] = row
end

local world = {}
local made = 0
for _ = 1, rounds do
    while #world < many do
        world[#world + 1] = spawned(made * 37 % 65536)
        made = made + 1
    end
    stepped(world, tiles)
    buried(world)
end

local places = 0
local healths = 0
for at = 1, #world do
    local one = world[at]
    places = places + one.x + one.y + one.z
    healths = healths + one.health
end
print(string.format("bodies %d %d %d %.0f", made, #world, healths,
                    places * 512))
