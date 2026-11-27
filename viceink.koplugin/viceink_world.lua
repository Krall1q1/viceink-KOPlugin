-- Vice Ink: Oceanic 3D - Expanded 1200m x 1200m Vice City Map + Spatial Chunk Culling

local Config = require("viceink_config")
local Models = require("viceink_models")

local math_floor = math.floor
local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_max = math.max
local math_min = math.min

local World = {}
World.__index = World

function World.new()
    local self = setmetatable({}, World)
    self.chunks = {}
    self.objects = {}
    self.colliders = {}
    self.total_objects = 0

    self.meshes = {
        palm_tall  = Models.buildPalmTree(12.0),
        palm_short = Models.buildPalmTree(9.2),
        hotel_a    = Models.buildArtDecoBuilding(24, 18, 26, 215),
        hotel_b    = Models.buildArtDecoBuilding(22, 24, 22, 190),
        tower_dt   = Models.buildArtDecoBuilding(28, 46, 28, 175),
        tower_hi   = Models.buildArtDecoBuilding(24, 62, 24, 200),
        mansion    = Models.buildArtDecoBuilding(36, 16, 28, 235),
        yacht      = Models.buildYacht(),
        lighthouse = Models.buildLighthouse(),
        fountain   = Models.buildFountain(),
        gas        = Models.buildGasStation(),
        lifeguard  = Models.buildLifeguardTower(),
    }

    self:populateWorld()
    return self
end

function World:chunkKey(cx, cz)
    return cx * 100 + cz
end

function World:addObject(mesh, x, y, z, yaw, radius, collide_hw, collide_hd, label)
    local obj = {
        mesh = mesh,
        x = x, y = y, z = z,
        yaw = yaw or 0,
        radius = radius or 10.0,
        label = label,
    }
    self.objects[#self.objects + 1] = obj
    self.total_objects = #self.objects

    local cx = math_floor(x / Config.CHUNK_SIZE)
    local cz = math_floor(z / Config.CHUNK_SIZE)
    local key = self:chunkKey(cx, cz)
    local bucket = self.chunks[key]
    if not bucket then
        bucket = { cx = cx, cz = cz, mid_x = (cx + 0.5) * Config.CHUNK_SIZE, mid_z = (cz + 0.5) * Config.CHUNK_SIZE, objs = {} }
        self.chunks[key] = bucket
    end
    bucket.objs[#bucket.objs + 1] = obj

    if collide_hw and collide_hd then
        self.colliders[#self.colliders + 1] = {
            x0 = x - collide_hw, x1 = x + collide_hw,
            z0 = z - collide_hd, z1 = z + collide_hd,
        }
    end
end

function World:populateWorld()
    local m = self.meshes

    -- 1. OCEAN DRIVE ART DECO HOTELS
    local hotel_z = {-370, -310, -250, -185, -125, -65, 65, 125, 185, 250, 310, 370}
    for i, hz in ipairs(hotel_z) do
        local hm = (i % 2 == 0) and m.hotel_b or m.hotel_a
        self:addObject(hm, -34, 0, hz, 0, 22, 12.5, 13.5, "HOTEL")
    end

    -- 2. PALM-LINED OCEAN DRIVE & BEACH PROMENADE
    for pz = -440, 440, 32 do
        if math_abs(pz) > 22 then
            self:addObject((pz % 64 == 0) and m.palm_tall or m.palm_short, 18, 0, pz, pz * 0.3, 10, 0.8, 0.8)
            self:addObject((pz % 64 == 0) and m.palm_short or m.palm_tall, -16, 0, pz + 12, pz * 0.5, 10, 0.8, 0.8)
        end
    end
    for pz = -360, 360, 56 do
        if math_abs(pz) > 36 then
            self:addObject(m.palm_tall, 58, 0, pz, pz * 0.7, 10, 0.8, 0.8)
        end
    end

    -- 3. LIFEGUARD TOWERS
    self:addObject(m.lifeguard, 84, 0, -140, 0, 7, 2.2, 2.2)
    self:addObject(m.lifeguard, 84, 0,  140, 0, 7, 2.2, 2.2)

    -- 4. CENTRAL FOUNTAIN PARK & VICE GAS STATION
    self:addObject(m.fountain, -102, 0, -56, 0, 12, 7.0, 7.0, "FOUNTAIN")
    self:addObject(m.palm_tall, -80, 0, -76, 0.4, 10, 0.8, 0.8)
    self:addObject(m.palm_tall, -124, 0, -76, 1.2, 10, 0.8, 0.8)
    self:addObject(m.palm_tall, -80, 0, -36, 2.1, 10, 0.8, 0.8)
    self:addObject(m.palm_tall, -124, 0, -36, 3.0, 10, 0.8, 0.8)
    self:addObject(m.gas, -98, 0, 68, 0, 14, 4.0, 2.5, "GAS")

    -- 5. DOWNTOWN SKYLINE
    local dt_z = {-330, -260, -180, -110, 110, 180, 260, 330}
    for i, dz in ipairs(dt_z) do
        local tm = (i % 2 == 0) and m.tower_hi or m.tower_dt
        self:addObject(tm, -148, 0, dz, 0, 34, 14.5, 14.5, "TOWER")
        self:addObject((i % 2 == 1) and m.tower_hi or m.tower_dt, -214, 0, dz + 20, 0, 34, 14.5, 14.5, "TOWER")
    end

    -- 6. STARFISH ISLAND
    self:addObject(m.mansion, -495, 0, -55, 0, 28, 18.5, 14.5, "MANSION")
    self:addObject(m.lighthouse, -535, 0, 95, 0, 22, 4.2, 4.2, "LIGHTHOUSE")
    for i = 0, 7 do
        local a = (i / 8) * 6.2831853
        local px = -490 + math_cos(a) * 64
        local pz = math_sin(a) * 64
        if math_abs(pz) > 18 then
            self:addObject(m.palm_tall, px, 0, pz, a, 10, 0.8, 0.8)
        end
    end

    -- 7. MARINA YACHTS
    self:addObject(m.yacht, -330, -0.2,  85,  0.4, 12, nil, nil, "YACHT")
    self:addObject(m.yacht, -345, -0.2, -95, -0.5, 12, nil, nil, "YACHT")
    self:addObject(m.yacht, -440, -0.2, 175,  1.2, 12, nil, nil, "YACHT")
    self:addObject(m.yacht,  185, -0.2, -135, 0.2, 12, nil, nil, "YACHT")
    self:addObject(m.yacht,  195, -0.2,  155,-0.3, 12, nil, nil, "YACHT")
end

function World:getGroundY(x, z)
    if x >= -400 and x <= -240 and math_abs(z) <= 13.5 then
        local t = (x - (-400)) / 160.0
        return math_sin(t * 3.14159265) * 9.5
    end
    if x >= 95 and x <= 245 and math_abs(z) <= 10.5 then
        return 1.2
    end
    return 0.0
end

function World:isWater(x, z)
    if x > 102 then
        if x <= 242 and math_abs(z) <= 9.5 then
            return false
        end
        return true
    end
    if x < -242 and x > -398 then
        if math_abs(z) <= 12.0 then
            return false
        end
        return true
    end
    if x < -570 or math_abs(z) > 510 then
        return true
    end
    if x <= -398 and math_abs(z) > 155 then
        return true
    end
    return false
end

function World:getDistrictName(x, z)
    if x > 102 then
        return "OCEAN PIER"
    elseif x > 32 then
        return "OCEAN BEACH"
    elseif x > -22 then
        return "OCEAN DRIVE"
    elseif x > -135 and math_abs(z) < 95 then
        return "FOUNTAIN PARK"
    elseif x > -242 then
        return "DOWNTOWN VICE"
    elseif x > -398 then
        return "CAUSEWAY BRIDGE"
    else
        return "STARFISH ISLAND"
    end
end

function World:resolveCollision(old_x, old_z, new_x, new_z, radius)
    local hit = false
    local rx, rz = new_x, new_z

    if self:isWater(rx, rz) then
        if not self:isWater(old_x, rz) then
            rx = old_x
        elseif not self:isWater(rx, old_z) then
            rz = old_z
        else
            rx, rz = old_x, old_z
        end
        hit = true
    end

    local cols = self.colliders
    for i = 1, #cols do
        local c = cols[i]
        if rx + radius > c.x0 and rx - radius < c.x1 and rz + radius > c.z0 and rz - radius < c.z1 then
            local pen_l = (rx + radius) - c.x0
            local pen_r = c.x1 - (rx - radius)
            local pen_b = (rz + radius) - c.z0
            local pen_t = c.z1 - (rz - radius)
            local m = math_min(pen_l, pen_r, pen_b, pen_t)
            if m == pen_l then
                rx = c.x0 - radius
            elseif m == pen_r then
                rx = c.x1 + radius
            elseif m == pen_b then
                rz = c.z0 - radius
            else
                rz = c.z1 + radius
            end
            hit = true
        end
    end

    return rx, rz, hit
end

function World:renderGround(renderer, time_sec)
    local cx, cz = renderer.cx, renderer.cz
    local draw_d = Config.DRAW_DIST

    local function drawRoadNS(rx, z_min, z_max, hw)
        if math_abs(cx - rx) > draw_d + hw then return end
        local zs = math_max(z_min, math_floor((cz - draw_d) / 28) * 28)
        local ze = math_min(z_max, cz + draw_d)
        for z = zs, ze, 28 do
            local z2 = math_min(z_max, z + 28)
            if renderer:isSphereVisible(rx, 0, (z + z2) * 0.5, 22, draw_d) then
                renderer:drawQuad3D(
                    rx - hw, 0.04, z,
                    rx + hw, 0.04, z,
                    rx + hw, 0.04, z2,
                    rx - hw, 0.04, z2,
                    72, true, nil
                )
                renderer:drawLine3D(rx, 0.09, z + 4, rx, 0.09, z + 18, 250)
                renderer:drawLine3D(rx - hw, 0.08, z, rx - hw, 0.08, z2, 200)
                renderer:drawLine3D(rx + hw, 0.08, z, rx + hw, 0.08, z2, 200)
            end
        end
    end

    local function drawRoadEW(rz, x_min, x_max, hw)
        if math_abs(cz - rz) > draw_d + hw then return end
        local xs = math_max(x_min, math_floor((cx - draw_d) / 28) * 28)
        local xe = math_min(x_max, cx + draw_d)
        for x = xs, xe, 28 do
            local x2 = math_min(x_max, x + 28)
            if renderer:isSphereVisible((x + x2) * 0.5, 0, rz, 22, draw_d) then
                renderer:drawQuad3D(
                    x,  0.05, rz - hw,
                    x2, 0.05, rz - hw,
                    x2, 0.05, rz + hw,
                    x,  0.05, rz + hw,
                    72, true, nil
                )
                renderer:drawLine3D(x + 4, 0.10, rz, x + 18, 0.10, rz, 250)
                renderer:drawLine3D(x, 0.09, rz - hw, x2, 0.09, rz - hw, 200)
                renderer:drawLine3D(x, 0.09, rz + hw, x2, 0.09, rz + hw, 200)
            end
        end
    end

    drawRoadNS(0, -480, 480, 10.0)
    drawRoadNS(-180, -440, 440, 9.0)
    drawRoadEW(0, -242, 48, 10.0)
    drawRoadEW(0, -540, -398, 9.5)
    drawRoadEW(-220, -200, 14, 8.5)
    drawRoadEW(220, -200, 14, 8.5)

    if cx > -140 then
        local zs = math_max(-480, math_floor((cz - draw_d) / 40) * 40)
        local ze = math_min(480, cz + draw_d)
        for z = zs, ze, 40 do
            if renderer:isSphereVisible(69, 0, z + 20, 42, draw_d) then
                renderer:drawQuad3D(36, 0.02, z, 102, 0.02, z, 102, 0.02, z + 40, 36, 0.02, z + 40, 232, true, nil)
            end
        end
    end

    if cx > -90 then
        local wave_shift = math_sin(time_sec * 1.8) * 3.0
        local zs = math_max(-480, math_floor((cz - draw_d) / 48) * 48)
        local ze = math_min(480, cz + draw_d)
        for z = zs, ze, 48 do
            if renderer:isSphereVisible(190, 0, z + 24, 95, draw_d + 40) then
                renderer:drawQuad3D(102, -0.05, z, 320, -0.05, z, 320, -0.05, z + 48, 102, -0.05, z + 48, 142, true, nil)
                renderer:drawLine3D(104 + wave_shift, 0.04, z, 104 + wave_shift, 0.04, z + 44, 255)
                renderer:drawLine3D(145 - wave_shift, 0.04, z + 8, 145 - wave_shift, 0.04, z + 36, 230)
            end
        end
    end

    if cx > -60 and math_abs(cz) < draw_d + 20 then
        for x = 95, 225, 25 do
            local x2 = math_min(245, x + 25)
            if renderer:isSphereVisible((x + x2) * 0.5, 1.2, 0, 20, draw_d) then
                renderer:drawQuad3D(x, 1.2, -10, x2, 1.2, -10, x2, 1.2, 10, x, 1.2, 10, 168, true, 30)
                renderer:drawLine3D(x, 2.1, -9.8, x2, 2.1, -9.8, 35)
                renderer:drawLine3D(x, 2.1,  9.8, x2, 2.1,  9.8, 35)
            end
        end
    end

    if cx < -60 then
        local zs = math_max(-360, math_floor((cz - draw_d) / 56) * 56)
        local ze = math_min(360, cz + draw_d)
        for z = zs, ze, 56 do
            if renderer:isSphereVisible(-320, 0, z + 28, 90, draw_d + 30) then
                renderer:drawQuad3D(-398, -0.05, z, -242, -0.05, z, -242, -0.05, z + 56, -398, -0.05, z + 56, 138, true, nil)
            end
        end

        if math_abs(cz) < draw_d + 30 then
            local segs = 8
            for i = 0, segs - 1 do
                local x1 = -400 + (i / segs) * 160
                local x2 = -400 + ((i + 1) / segs) * 160
                local y1 = math_sin((i / segs) * 3.14159265) * 9.5
                local y2 = math_sin(((i + 1) / segs) * 3.14159265) * 9.5
                if renderer:isSphereVisible((x1 + x2) * 0.5, (y1 + y2) * 0.5, 0, 22, draw_d) then
                    renderer:drawQuad3D(x1, y1, -12, x2, y2, -12, x2, y2, 12, x1, y1, 12, 84, true, 22)
                    renderer:drawLine3D(x1, y1 + 0.1, 0, x2, y2 + 0.1, 0, 250)
                    renderer:drawLine3D(x1, y1 + 1.1, -11.8, x2, y2 + 1.1, -11.8, 235)
                    renderer:drawLine3D(x1, y1 + 1.1,  11.8, x2, y2 + 1.1,  11.8, 235)
                end
            end
        end
    end
end

function World:renderObjects(renderer)
    local draw_d = Config.DRAW_DIST
    local chunk_r = Config.CHUNK_SIZE * 0.72
    local drawn = 0
    local total = self.total_objects

    local vis_list = {}
    local vis_n = 0

    for _, bucket in pairs(self.chunks) do
        if renderer:isSphereVisible(bucket.mid_x, 12, bucket.mid_z, chunk_r, draw_d) then
            local objs = bucket.objs
            for i = 1, #objs do
                local o = objs[i]
                local ok, depth = renderer:isSphereVisible(o.x, o.y + 5, o.z, o.radius, draw_d)
                if ok then
                    vis_n = vis_n + 1
                    vis_list[vis_n] = { obj = o, depth = depth }
                end
            end
        end
    end

    table.sort(vis_list, function(a, b) return a.depth > b.depth end)

    for i = 1, vis_n do
        local o = vis_list[i].obj
        renderer:drawMesh(o.mesh, o.x, o.y, o.z, o.yaw, 0, 0, 1.0, 1.0, nil)
        drawn = drawn + 1
    end

    return drawn, total, total - drawn
end

return World
