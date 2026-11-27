-- Vice Ink: Oceanic 3D - Procedural 3D Models
-- 1957 GTA Vice City Oceanic (with 4 rotating/steering 3D whitewall wheels),
-- articulated On-Foot character, palm trees, Art Deco hotels, yachts, lighthouse.

local math_sin = math.sin
local math_cos = math.cos

local Models = {}

local function addBox(mesh, x0, y0, z0, x1, y1, z1, shade_top, shade_side, shade_fb, outline)
    local v = mesh.verts
    local f = mesh.faces
    local b = #v
    v[b+1] = {x0, y0, z0}
    v[b+2] = {x1, y0, z0}
    v[b+3] = {x1, y1, z0}
    v[b+4] = {x0, y1, z0}
    v[b+5] = {x0, y0, z1}
    v[b+6] = {x1, y0, z1}
    v[b+7] = {x1, y1, z1}
    v[b+8] = {x0, y1, z1}

    local st = shade_top or 200
    local ss = shade_side or 150
    local sf = shade_fb or ss
    f[#f+1] = {b+4, b+3, b+7, st, false, outline, b+8} -- Top (+Y)
    f[#f+1] = {b+1, b+4, b+8, ss, false, outline, b+5} -- Left (-X)
    f[#f+1] = {b+2, b+6, b+7, ss, false, outline, b+3} -- Right (+X)
    f[#f+1] = {b+5, b+8, b+7, sf, false, outline, b+6} -- Front (+Z)
    f[#f+1] = {b+1, b+2, b+3, sf, false, outline, b+4} -- Back (-Z)
end

function Models.buildWheelMesh(radius, width)
    local mesh = { verts = {}, faces = {} }
    local v, f = mesh.verts, mesh.faces
    local segs = 8
    local hw = width * 0.5
    local rw = radius * 0.68

    for i = 0, segs - 1 do
        local a = (i / segs) * 6.2831853
        local cy, cz = math_cos(a) * radius, math_sin(a) * radius
        v[#v+1] = {-hw, cy, cz}
        v[#v+1] = { hw, cy, cz}
    end
    local c_left = #v + 1;  v[c_left]  = {-hw - 0.02, 0, 0}
    local c_right = #v + 1; v[c_right] = { hw + 0.02, 0, 0}

    local ww_start = #v
    for i = 0, segs - 1 do
        local a = (i / segs) * 6.2831853
        local cy, cz = math_cos(a) * rw, math_sin(a) * rw
        v[#v+1] = {-hw - 0.01, cy, cz}
        v[#v+1] = { hw + 0.01, cy, cz}
    end

    for i = 0, segs - 1 do
        local j = (i + 1) % segs
        local l0, r0 = i * 2 + 1, i * 2 + 2
        local l1, r1 = j * 2 + 1, j * 2 + 2
        local wl0, wr0 = ww_start + i * 2 + 1, ww_start + i * 2 + 2
        local wl1, wr1 = ww_start + j * 2 + 1, ww_start + j * 2 + 2

        local tread_col = (i % 2 == 0) and 22 or 45
        f[#f+1] = {l0, r0, r1, tread_col, true, nil, l1}

        local ww_col = (i % 2 == 0) and 245 or 185
        f[#f+1] = {c_left, wl0, wl1, ww_col, true, nil}
        f[#f+1] = {c_right, wr1, wr0, ww_col, true, nil}
    end

    return mesh
end

function Models.buildOceanicBody()
    local mesh = { verts = {}, faces = {} }
    local v, f = mesh.verts, mesh.faces

    -- 1. Lower Main Body (two-tone charcoal/slate)
    addBox(mesh, -1.00, 0.34, -2.50,  1.00, 0.92,  2.48,  92,  66,  72, 18)

    -- 2. Pearl-White Classic 1957 Side Spear Trim
    addBox(mesh, -1.03, 0.62, -2.35, -1.00, 0.80,  2.25, 242, 244, 235, 25)
    addBox(mesh,  1.00, 0.62, -2.35,  1.03, 0.80,  2.25, 242, 244, 235, 25)

    -- 3. Sculpted Hood + Pearl-White Hood Crest
    addBox(mesh, -0.94, 0.92,  0.62,  0.94, 1.06,  2.42, 108,  78,  84, 22)
    addBox(mesh, -0.32, 1.05,  0.75,  0.32, 1.09,  2.35, 245, 230, 230, nil)

    -- 4. Rear Deck / Trunk
    addBox(mesh, -0.94, 0.92, -2.42,  0.94, 1.04, -0.92, 105,  76,  82, 22)

    -- 5. Iconic 1957 Canted Rear Tailfins
    local b = #v
    v[b+1] = {-0.98, 0.96, -0.80}
    v[b+2] = {-0.84, 0.96, -0.80}
    v[b+3] = {-1.04, 1.38, -2.58}
    v[b+4] = {-0.88, 1.38, -2.58}
    v[b+5] = {-0.98, 0.88, -2.52}
    v[b+6] = {-0.84, 0.88, -2.52}
    f[#f+1] = {b+1, b+3, b+5, 235, true, 18}
    f[#f+1] = {b+2, b+6, b+4, 115, true, 18}
    f[#f+1] = {b+1, b+2, b+4, 248, true, 18, b+3}
    f[#f+1] = {b+3, b+4, b+6,  80, true, 18, b+5}

    b = #v
    v[b+1] = { 0.84, 0.96, -0.80}
    v[b+2] = { 0.98, 0.96, -0.80}
    v[b+3] = { 0.88, 1.38, -2.58}
    v[b+4] = { 1.04, 1.38, -2.58}
    v[b+5] = { 0.84, 0.88, -2.52}
    v[b+6] = { 0.98, 0.88, -2.52}
    f[#f+1] = {b+2, b+6, b+4, 235, true, 18}
    f[#f+1] = {b+1, b+3, b+5, 115, true, 18}
    f[#f+1] = {b+1, b+2, b+4, 248, true, 18, b+3}
    f[#f+1] = {b+3, b+4, b+6,  80, true, 18, b+5}

    -- 6. Tinted Greenhouse + Iconic Pearl-White Roof Cap
    addBox(mesh, -0.82, 1.04, -0.96,  0.82, 1.46,  0.66,  55,  42,  36, 12)
    addBox(mesh, -0.86, 1.46, -1.04,  0.86, 1.56,  0.60, 252, 238, 240, 20)

    -- 7. Front & Rear Chrome Bumpers + Front Chrome Grille
    addBox(mesh, -1.05, 0.30,  2.46,  1.05, 0.54,  2.64, 230, 210, 225, 18)
    addBox(mesh, -1.05, 0.30, -2.64,  1.05, 0.54, -2.46, 230, 210, 225, 18)
    addBox(mesh, -0.68, 0.56,  2.47,  0.68, 0.82,  2.54, 190, 175, 195, 18)

    -- 8. Quad Round Headlights
    addBox(mesh, -0.92, 0.72,  2.46, -0.70, 0.88,  2.55, 250, 230, 255, 15)
    addBox(mesh,  0.70, 0.72,  2.46,  0.92, 0.88,  2.55, 250, 230, 255, 15)

    return mesh
end

function Models.buildOceanicBrakeLights()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -0.98, 0.78, -2.56, -0.78, 1.02, -2.48, 255, 255, 255, 20)
    addBox(mesh,  0.78, 0.78, -2.56,  0.98, 1.02, -2.48, 255, 255, 255, 20)
    return mesh
end

function Models.buildCharacterParts()
    local parts = {}
    parts.torso = { verts = {}, faces = {} }
    addBox(parts.torso, -0.26, 0.82, -0.14,  0.26, 1.44,  0.14, 235, 220, 230, 18)
    addBox(parts.torso, -0.14, 1.44, -0.13,  0.14, 1.72,  0.13, 180, 175, 185, 20)
    addBox(parts.torso, -0.15, 1.66, -0.14,  0.15, 1.78,  0.14,  30,  25,  25, nil)

    parts.leg = { verts = {}, faces = {} }
    addBox(parts.leg, -0.10, -0.82, -0.10,  0.10, 0.0,  0.10, 75, 65, 70, 18)

    parts.arm = { verts = {}, faces = {} }
    addBox(parts.arm, -0.08, -0.58, -0.08,  0.08, 0.0,  0.08, 210, 195, 200, 18)
    return parts
end

function Models.buildPalmTree(height)
    local h = height or 11.5
    local mesh = { verts = {}, faces = {} }
    local v, f = mesh.verts, mesh.faces

    addBox(mesh, -0.26, 0.0,   -0.26,  0.26, h*0.35, 0.26, 120,  95, 100, 25)
    addBox(mesh, -0.16, h*0.34,-0.22,  0.34, h*0.70, 0.22, 125, 100, 105, 25)
    addBox(mesh, -0.02, h*0.68,-0.18,  0.42, h,      0.18, 130, 105, 110, 25)

    local cx, cy, cz = 0.20, h, 0.0
    for i = 0, 5 do
        local a = (i / 6) * 6.2831853
        local dx, dz = math_cos(a), math_sin(a)
        local px, pz = -dz * 0.55, dx * 0.55
        local b = #v
        v[b+1] = {cx, cy, cz}
        v[b+2] = {cx + dx * 2.2 + px, cy + 0.55, cz + dz * 2.2 + pz}
        v[b+3] = {cx + dx * 4.4,      cy - 1.15, cz + dz * 4.4}
        v[b+4] = {cx + dx * 2.2 - px, cy + 0.55, cz + dz * 2.2 - pz}
        local col = (i % 2 == 0) and 58 or 82
        f[#f+1] = {b+1, b+2, b+3, col, true, 15, b+4}
    end
    return mesh
end

function Models.buildArtDecoBuilding(bw, bh, bd, base_shade)
    local mesh = { verts = {}, faces = {} }
    local hw, hd = bw * 0.5, bd * 0.5
    local bs = base_shade or 205

    addBox(mesh, -hw, 0, -hd, hw, bh, hd, bs + 20, bs - 15, bs, 25)
    addBox(mesh, -hw*0.65, bh, -hd*0.65, hw*0.65, bh + 3.2, hd*0.65, 245, 225, 235, 22)

    local floors = math.max(1, math.min(5, math.floor(bh / 4.2)))
    for fl = 1, floors do
        local y0 = fl * 3.6 - 1.2
        if y0 + 1.4 < bh then
            addBox(mesh, hw, y0, -hd*0.78, hw + 0.14, y0 + 1.3, hd*0.78, 45, 38, 40, nil)
            addBox(mesh, -hw*0.78, y0, hd, hw*0.78, y0 + 1.3, hd + 0.14, 45, 38, 40, nil)
        end
    end
    return mesh
end

function Models.buildYacht()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -2.4, 0.0, -7.5,  2.4, 1.8,  5.5, 245, 225, 235, 20)
    addBox(mesh, -1.8, 1.8, -5.0,  1.8, 3.6,  2.0, 252, 235, 240, 20)
    addBox(mesh, -1.6, 2.3,  1.9,  1.6, 3.2,  2.2,  35,  35,  35, nil)
    local v, f = mesh.verts, mesh.faces
    local b = #v
    v[b+1] = {-2.4, 1.8,  5.5}
    v[b+2] = { 2.4, 1.8,  5.5}
    v[b+3] = { 0.0, 2.1,  9.8}
    v[b+4] = { 0.0, 0.0,  8.8}
    f[#f+1] = {b+1, b+2, b+3, 250, true, 18}
    f[#f+1] = {b+1, b+3, b+4, 215, true, 18}
    f[#f+1] = {b+2, b+4, b+3, 215, true, 18}
    return mesh
end

function Models.buildLighthouse()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -3.4,  0.0, -3.4,  3.4, 10.0,  3.4, 245, 240, 242, 20)
    addBox(mesh, -2.8, 10.0, -2.8,  2.8, 18.0,  2.8,  45,  40,  42, 20)
    addBox(mesh, -2.3, 18.0, -2.3,  2.3, 26.0,  2.3, 245, 240, 242, 20)
    addBox(mesh, -2.6, 26.0, -2.6,  2.6, 29.0,  2.6, 255, 250, 255, 18)
    addBox(mesh, -2.8, 29.0, -2.8,  2.8, 30.8,  2.8,  30,  25,  25, 18)
    return mesh
end

function Models.buildFountain()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -6.5, 0.0, -6.5,  6.5, 1.1,  6.5, 210, 185, 195, 20)
    addBox(mesh, -5.6, 1.0, -5.6,  5.6, 1.15, 5.6, 130, 130, 130, nil)
    addBox(mesh, -1.6, 1.1, -1.6,  1.6, 4.4,  1.6, 235, 215, 225, 20)
    addBox(mesh, -3.0, 3.8, -3.0,  3.0, 4.6,  3.0, 248, 230, 238, 20)
    return mesh
end

function Models.buildGasStation()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -9.0, 4.6, -6.0,  9.0, 5.8,  6.0, 245, 215, 230, 18)
    addBox(mesh, -7.2, 0.0, -4.0, -6.2, 4.6, -3.0,  70,  60,  65, 18)
    addBox(mesh,  6.2, 0.0, -4.0,  7.2, 4.6, -3.0,  70,  60,  65, 18)
    addBox(mesh, -7.2, 0.0,  3.0, -6.2, 4.6,  4.0,  70,  60,  65, 18)
    addBox(mesh,  6.2, 0.0,  3.0,  7.2, 4.6,  4.0,  70,  60,  65, 18)
    addBox(mesh, -2.6, 0.0, -0.6, -1.6, 1.9,  0.6, 230, 180, 190, 18)
    addBox(mesh,  1.6, 0.0, -0.6,  2.6, 1.9,  0.6, 230, 180, 190, 18)
    return mesh
end

function Models.buildLifeguardTower()
    local mesh = { verts = {}, faces = {} }
    addBox(mesh, -1.5, 0.0, -1.5, -1.1, 3.2, -1.1, 140, 120, 125, 18)
    addBox(mesh,  1.1, 0.0, -1.5,  1.5, 3.2, -1.1, 140, 120, 125, 18)
    addBox(mesh, -1.5, 0.0,  1.1, -1.1, 3.2,  1.5, 140, 120, 125, 18)
    addBox(mesh,  1.1, 0.0,  1.1,  1.5, 3.2,  1.5, 140, 120, 125, 18)
    addBox(mesh, -1.8, 3.2, -1.8,  1.8, 5.4,  1.8, 245, 225, 235, 18)
    return mesh
end

return Models
