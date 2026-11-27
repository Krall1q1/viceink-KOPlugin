-- Vice Ink: Oceanic 3D - Aspect-Aware Software 3D Renderer + 4x4 Bayer E-Ink Dithering
-- Automatically adapts focal length and frustum culling to ANY device resolution & aspect ratio.

local ok_ffi, ffi = pcall(require, "ffi")
local math_floor = math.floor
local math_ceil = math.ceil
local math_min = math.min
local math_max = math.max
local math_abs = math.abs
local math_sin = math.sin
local math_cos = math.cos
local math_sqrt = math.sqrt

local Renderer = {}
Renderer.__index = Renderer

-- 4x4 Ordered Bayer Matrix normalized to [-16, +15] offset for E-Ink HD halftone dithering
local BAYER4 = {
    { -16,   0, -12,   4 },
    {   8,  -8,  12,  -4 },
    { -10,   6, -14,   2 },
    {  14,  -2,  10,  -6 },
}

-- Crisp 5x7 ASCII Bitmap Font for zero-dependency HUD rendering
local FONT5X7 = {
    [" "] = {0,0,0,0,0,0,0},
    ["0"] = {14,17,19,21,25,17,14},
    ["1"] = {4,12,4,4,4,4,14},
    ["2"] = {14,17,1,2,4,8,31},
    ["3"] = {30,1,1,14,1,1,30},
    ["4"] = {2,6,10,18,31,2,2},
    ["5"] = {31,16,30,1,1,17,14},
    ["6"] = {6,8,16,30,17,17,14},
    ["7"] = {31,1,2,4,8,8,8},
    ["8"] = {14,17,17,14,17,17,14},
    ["9"] = {14,17,17,15,1,2,12},
    ["A"] = {14,17,17,31,17,17,17},
    ["B"] = {30,17,17,30,17,17,30},
    ["C"] = {14,17,16,16,16,17,14},
    ["D"] = {28,18,17,17,17,18,28},
    ["E"] = {31,16,16,30,16,16,31},
    ["F"] = {31,16,16,30,16,16,16},
    ["G"] = {14,17,16,23,17,17,15},
    ["H"] = {17,17,17,31,17,17,17},
    ["I"] = {14,4,4,4,4,4,14},
    ["J"] = {7,2,2,2,18,18,12},
    ["K"] = {17,18,20,24,20,18,17},
    ["L"] = {16,16,16,16,16,16,31},
    ["M"] = {17,27,21,21,17,17,17},
    ["N"] = {17,25,21,19,17,17,17},
    ["O"] = {14,17,17,17,17,17,14},
    ["P"] = {30,17,17,30,16,16,16},
    ["Q"] = {14,17,17,17,21,18,13},
    ["R"] = {30,17,17,30,20,18,17},
    ["S"] = {15,16,16,14,1,1,30},
    ["T"] = {31,4,4,4,4,4,4},
    ["U"] = {17,17,17,17,17,17,14},
    ["V"] = {17,17,17,17,17,10,4},
    ["W"] = {17,17,17,21,21,27,17},
    ["X"] = {17,17,10,4,10,17,17},
    ["Y"] = {17,17,10,4,4,4,4},
    ["Z"] = {31,1,2,4,8,16,31},
    [":"] = {0,4,4,0,4,4,0},
    ["/"] = {1,2,2,4,8,8,16},
    ["-"] = {0,0,0,31,0,0,0},
    ["."] = {0,0,0,0,0,12,12},
    ["("] = {2,4,8,8,8,4,2},
    [")"] = {8,4,2,2,2,4,8},
    ["|"] = {4,4,4,4,4,4,4},
    ["%"] = {25,26,2,4,8,11,19},
    ["+"] = {0,4,4,31,4,4,0},
    ["!"] = {4,4,4,4,4,0,4},
    ["["] = {14,8,8,8,8,8,14},
    ["]"] = {14,2,2,2,2,2,14},
}

function Renderer.new(w, h, vfov_scale, near_clip, dither_mode)
    local self = setmetatable({}, Renderer)
    self.w = w
    self.h = h
    self.half_w = w * 0.5
    self.half_h = h * 0.5
    -- Vertical-normalized focal length so 4:3, 16:10, 16:9, 20:9 all have identical vertical scale
    self.focal = math_min(w, h) * (vfov_scale or 1.18)
    -- Exact horizontal half-FOV tangent for dynamic aspect-aware frustum culling
    self.frustum_tan_x = (self.half_w / self.focal) + 0.14
    self.near_clip = near_clip or 0.9
    self.dither_mode = dither_mode or 1 -- 1 = 16-level HD Bayer, 2 = 4-level High-Contrast Ink Bayer
    self.size = w * h

    if ok_ffi then
        self.use_ffi = true
        self.fbuf = ffi.new("uint8_t[?]", self.size)
        self.outbuf = ffi.new("uint8_t[?]", self.size)
        self.zbuf = ffi.new("float[?]", self.size)
    else
        self.use_ffi = false
        self.fbuf = {}
        self.outbuf = {}
        self.zbuf = {}
        for i = 0, self.size - 1 do
            self.fbuf[i] = 255
            self.outbuf[i] = 255
            self.zbuf[i] = 1e6
        end
    end

    self.cx = 0; self.cy = 3; self.cz = 0
    self.sin_y = 0; self.cos_y = 1
    self.sin_p = 0; self.cos_p = 1

    local lx, ly, lz = 0.45, 0.78, 0.43
    local ll = math_sqrt(lx*lx + ly*ly + lz*lz)
    self.sun_x = lx / ll
    self.sun_y = ly / ll
    self.sun_z = lz / ll

    self.tris_drawn = 0
    self.tris_culled = 0

    return self
end

function Renderer:setCamera(x, y, z, yaw, pitch)
    self.cx = x
    self.cy = y
    self.cz = z
    self.cam_yaw = yaw
    self.cam_pitch = pitch
    self.sin_y = math_sin(yaw)
    self.cos_y = math_cos(yaw)
    self.sin_p = math_sin(pitch)
    self.cos_p = math_cos(pitch)
    self.fwd_x = self.sin_y
    self.fwd_z = self.cos_y
end

-- Aspect-aware sphere culling against behind-camera plane, distance, and horizontal frustum
function Renderer:isSphereVisible(wx, wy, wz, radius, max_dist)
    local dx = wx - self.cx
    local dz = wz - self.cz
    local d2 = dx * dx + dz * dz
    local lim = max_dist + radius
    if d2 > lim * lim then
        return false
    end
    local rz = dx * self.sin_y + dz * self.cos_y
    if rz < -radius then
        return false
    end
    local rx = dx * self.cos_y - dz * self.sin_y
    local max_x = (rz + radius) * self.frustum_tan_x + radius
    if rx > max_x or rx < -max_x then
        return false
    end
    return true, rz
end

function Renderer:clear(time_sec)
    local w, h = self.w, self.h
    local fbuf = self.fbuf
    local zbuf = self.zbuf

    local horizon_y = math_floor(self.half_h - (self.sin_p / math_max(0.1, self.cos_p)) * self.focal)
    if horizon_y < 8 then horizon_y = 8 end
    if horizon_y > h - 8 then horizon_y = h - 8 end
    self.horizon_y = horizon_y

    for y = 0, h - 1 do
        local row = y * w
        local col
        if y < horizon_y then
            local t = y / math_max(1, horizon_y)
            col = math_floor(205 + t * 43)
        elseif y == horizon_y then
            col = 90
        else
            local t = (y - horizon_y) / math_max(1, h - horizon_y)
            col = math_floor(210 - t * 30)
        end
        for x = 0, w - 1 do
            local idx = row + x
            fbuf[idx] = col
            zbuf[idx] = 1e5
        end
    end

    local sun_rx = self.sun_x * self.cos_y - self.sun_z * self.sin_y
    local sun_rz = self.sun_x * self.sin_y + self.sun_z * self.cos_y
    if sun_rz > 0.2 then
        local sun_cy = self.sun_y * self.cos_p + sun_rz * self.sin_p
        local sun_cz = -self.sun_y * self.sin_p + sun_rz * self.cos_p
        if sun_cz > 0.1 then
            local sx = math_floor(self.half_w + (sun_rx / sun_cz) * self.focal)
            local sy = math_floor(self.half_h - (sun_cy / sun_cz) * self.focal)
            local r = math_max(7, math_floor(math_min(w, h) * 0.045))
            if sy < horizon_y - 2 and sx > -r and sx < w + r then
                self:fillCircle2D(sx, sy, r, 255)
                self:drawCircleOutline2D(sx, sy, r + 1, 130)
            end
        end
    end

    self.tris_drawn = 0
    self.tris_culled = 0
end

function Renderer:worldToCam(wx, wy, wz)
    local dx = wx - self.cx
    local dy = wy - self.cy
    local dz = wz - self.cz
    local rx = dx * self.cos_y - dz * self.sin_y
    local rz = dx * self.sin_y + dz * self.cos_y
    local cy = dy * self.cos_p + rz * self.sin_p
    local cz = -dy * self.sin_p + rz * self.cos_p
    return rx, cy, cz
end

function Renderer:rasterTri(x1, y1, z1, x2, y2, z2, x3, y3, z3, shade, outline)
    local area = (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
    if area == 0 then return end

    local w, h = self.w, self.h
    local minx = math_max(0, math_floor(math_min(x1, x2, x3)))
    local maxx = math_min(w - 1, math_ceil(math_max(x1, x2, x3)))
    local miny = math_max(0, math_floor(math_min(y1, y2, y3)))
    local maxy = math_min(h - 1, math_ceil(math_max(y1, y2, y3)))

    if minx > maxx or miny > maxy then
        self.tris_culled = self.tris_culled + 1
        return
    end

    if area < 0 then
        x2, x3 = x3, x2
        y2, y3 = y3, y2
        z2, z3 = z3, z2
        area = -area
    end

    local inv_area = 1.0 / area
    local iz1, iz2, iz3 = 1.0 / z1, 1.0 / z2, 1.0 / z3
    local fbuf = self.fbuf
    local zbuf = self.zbuf

    local dy23 = y2 - y3
    local dx32 = x3 - x2
    local dy31 = y3 - y1
    local dx13 = x1 - x3

    local px_start = minx + 0.5
    local py_start = miny + 0.5

    local w1_row = (px_start - x3) * dy23 + (py_start - y3) * dx32
    local w2_row = (px_start - x1) * dy31 + (py_start - y1) * dx13

    for y = miny, maxy do
        local row_off = y * w
        local w1 = w1_row
        local w2 = w2_row
        for x = minx, maxx do
            if w1 >= -0.001 and w2 >= -0.001 then
                local w3 = area - w1 - w2
                if w3 >= -0.001 then
                    local b1 = w1 * inv_area
                    local b2 = w2 * inv_area
                    local b3 = 1.0 - b1 - b2
                    local inv_z = b1 * iz1 + b2 * iz2 + b3 * iz3
                    local z = 1.0 / inv_z
                    local idx = row_off + x
                    if z < zbuf[idx] then
                        zbuf[idx] = z
                        fbuf[idx] = shade
                    end
                end
            end
            w1 = w1 + dy23
            w2 = w2 + dy31
        end
        w1_row = w1_row + dx32
        w2_row = w2_row + dx13
    end

    if outline then
        self:drawLineZ(x1, y1, z1 - 0.08, x2, y2, z2 - 0.08, outline)
        self:drawLineZ(x2, y2, z2 - 0.08, x3, y3, z3 - 0.08, outline)
        self:drawLineZ(x3, y3, z3 - 0.08, x1, y1, z1 - 0.08, outline)
    end

    self.tris_drawn = self.tris_drawn + 1
end

function Renderer:projectAndDrawTri(ax, ay, az, bx, by, bz, cx, cy, cz, shade, double_sided, outline)
    local f = self.focal
    local hw, hh = self.half_w, self.half_h

    local x1 = hw + (ax / az) * f
    local y1 = hh - (ay / az) * f
    local x2 = hw + (bx / bz) * f
    local y2 = hh - (by / bz) * f
    local x3 = hw + (cx / cz) * f
    local y3 = hh - (cy / cz) * f

    if not double_sided then
        local cross = (x2 - x1) * (y3 - y1) - (y2 - y1) * (x3 - x1)
        if cross >= 0 then
            self.tris_culled = self.tris_culled + 1
            return
        end
    end

    self:rasterTri(x1, y1, az, x2, y2, bz, x3, y3, cz, shade, outline)
end

function Renderer:drawCamTri(ax, ay, az, bx, by, bz, cx, cy, cz, shade, double_sided, outline)
    local near = self.near_clip
    local a_in = az >= near
    local b_in = bz >= near
    local c_in = cz >= near

    if a_in and b_in and c_in then
        self:projectAndDrawTri(ax, ay, az, bx, by, bz, cx, cy, cz, shade, double_sided, outline)
        return
    end
    if (not a_in) and (not b_in) and (not c_in) then
        self.tris_culled = self.tris_culled + 1
        return
    end

    local vx = {ax, bx, cx}
    local vy = {ay, by, cy}
    local vz = {az, bz, cz}
    local vin = {a_in, b_in, c_in}

    local ox, oy, oz = {}, {}, {}
    local n = 0
    for i = 1, 3 do
        local j = (i % 3) + 1
        local i_in, j_in = vin[i], vin[j]
        if i_in then
            n = n + 1
            ox[n], oy[n], oz[n] = vx[i], vy[i], vz[i]
        end
        if i_in ~= j_in then
            local t = (near - vz[i]) / (vz[j] - vz[i])
            n = n + 1
            ox[n] = vx[i] + t * (vx[j] - vx[i])
            oy[n] = vy[i] + t * (vy[j] - vy[i])
            oz[n] = near
        end
    end

    if n >= 3 then
        self:projectAndDrawTri(ox[1], oy[1], oz[1], ox[2], oy[2], oz[2], ox[3], oy[3], oz[3], shade, double_sided, outline)
    end
    if n == 4 then
        self:projectAndDrawTri(ox[1], oy[1], oz[1], ox[3], oy[3], oz[3], ox[4], oy[4], oz[4], shade, double_sided, outline)
    end
end

function Renderer:drawTri3D(x1, y1, z1, x2, y2, z2, x3, y3, z3, base_shade, double_sided, outline)
    local ux, uy, uz = x2 - x1, y2 - y1, z2 - z1
    local vx, vy, vz = x3 - x1, y3 - y1, z3 - z1
    local nx = uz * vy - uy * vz
    local ny = ux * vz - uz * vx
    local nz = uy * vx - ux * vy
    local nl = math_sqrt(nx*nx + ny*ny + nz*nz)
    local lit = 0.72
    if nl > 1e-6 then
        local dot = (nx * self.sun_x + ny * self.sun_y + nz * self.sun_z) / nl
        if double_sided then dot = math_abs(dot) end
        if dot < 0 then dot = 0 end
        lit = 0.48 + dot * 0.58
    end

    local ax, ay, az = self:worldToCam(x1, y1, z1)
    local bx, by, bz = self:worldToCam(x2, y2, z2)
    local cx, cy, cz = self:worldToCam(x3, y3, z3)

    local avg_z = (az + bz + cz) * 0.3333
    local shade = base_shade * lit
    if avg_z > 90 then
        local fog = math_min(0.65, (avg_z - 90) / 140)
        shade = shade * (1 - fog) + 225 * fog
    end
    shade = math_max(0, math_min(255, math_floor(shade)))

    self:drawCamTri(ax, ay, az, bx, by, bz, cx, cy, cz, shade, double_sided, outline)
end

function Renderer:drawQuad3D(x1, y1, z1, x2, y2, z2, x3, y3, z3, x4, y4, z4, base_shade, double_sided, outline)
    self:drawTri3D(x1, y1, z1, x2, y2, z2, x3, y3, z3, base_shade, double_sided, outline)
    self:drawTri3D(x1, y1, z1, x3, y3, z3, x4, y4, z4, base_shade, double_sided, outline)
end

function Renderer:drawLineZ(x0, y0, z0, x1, y1, z1, col)
    local w, h = self.w, self.h
    local dx = x1 - x0
    local dy = y1 - y0
    local steps = math_floor(math_max(math_abs(dx), math_abs(dy)))
    if steps <= 0 then return end
    if steps > 460 then steps = 460 end
    local ix = dx / steps
    local iy = dy / steps
    local iz = (z1 - z0) / steps
    local fbuf, zbuf = self.fbuf, self.zbuf
    local x, y, z = x0, y0, z0
    for _ = 0, steps do
        local px = math_floor(x)
        local py = math_floor(y)
        if px >= 0 and px < w and py >= 0 and py < h then
            local idx = py * w + px
            if z < zbuf[idx] then
                zbuf[idx] = z
                fbuf[idx] = col
            end
        end
        x = x + ix
        y = y + iy
        z = z + iz
    end
end

function Renderer:drawLine3D(x1, y1, z1, x2, y2, z2, col)
    local ax, ay, az = self:worldToCam(x1, y1, z1)
    local bx, by, bz = self:worldToCam(x2, y2, z2)
    local near = self.near_clip
    if az < near and bz < near then return end
    if az < near then
        local t = (near - az) / (bz - az)
        ax = ax + t * (bx - ax)
        ay = ay + t * (by - ay)
        az = near
    elseif bz < near then
        local t = (near - bz) / (az - bz)
        bx = bx + t * (ax - bx)
        by = by + t * (ay - by)
        bz = near
    end
    local f = self.focal
    local sx1 = self.half_w + (ax / az) * f
    local sy1 = self.half_h - (ay / az) * f
    local sx2 = self.half_w + (bx / bz) * f
    local sy2 = self.half_h - (by / bz) * f
    self:drawLineZ(sx1, sy1, az - 0.05, sx2, sy2, bz - 0.05, col)
end

function Renderer:drawMesh(mesh, wx, wy, wz, yaw, pitch, roll, scale, shade_mult, outline)
    local sy, cy = math_sin(yaw or 0), math_cos(yaw or 0)
    local sp, cp = math_sin(pitch or 0), math_cos(pitch or 0)
    local sr, cr = math_sin(roll or 0), math_cos(roll or 0)
    local sc = scale or 1.0
    local sm = shade_mult or 1.0

    local verts = mesh.verts
    local nverts = #verts
    local tx, ty, tz = {}, {}, {}

    for i = 1, nverts do
        local v = verts[i]
        local lx = v[1] * sc
        local ly = v[2] * sc
        local lz = v[3] * sc

        if roll and roll ~= 0 then
            local rx = lx * cr - ly * sr
            local ry = lx * sr + ly * cr
            lx, ly = rx, ry
        end
        if pitch and pitch ~= 0 then
            local py = ly * cp - lz * sp
            local pz = ly * sp + lz * cp
            ly, lz = py, pz
        end
        local rx = lx * cy + lz * sy
        local rz = -lx * sy + lz * cy

        tx[i] = wx + rx
        ty[i] = wy + ly
        tz[i] = wz + rz
    end

    local faces = mesh.faces
    for i = 1, #faces do
        local f = faces[i]
        local shade = math_min(255, math_max(0, math_floor(f[4] * sm)))
        local ds = f[5] or false
        local ol = f[6]
        if ol == nil then ol = outline end
        if f[7] then
            local i1, i2, i3, i4 = f[1], f[2], f[3], f[7]
            self:drawQuad3D(
                tx[i1], ty[i1], tz[i1],
                tx[i2], ty[i2], tz[i2],
                tx[i3], ty[i3], tz[i3],
                tx[i4], ty[i4], tz[i4],
                shade, ds, ol
            )
        else
            local i1, i2, i3 = f[1], f[2], f[3]
            self:drawTri3D(
                tx[i1], ty[i1], tz[i1],
                tx[i2], ty[i2], tz[i2],
                tx[i3], ty[i3], tz[i3],
                shade, ds, ol
            )
        end
    end
end

function Renderer:applyBayerDither()
    local w, h = self.w, self.h
    local fbuf = self.fbuf
    local outbuf = self.outbuf
    local mode = self.dither_mode

    if mode == 2 then
        for y = 0, h - 1 do
            local brow = BAYER4[(y % 4) + 1]
            local row = y * w
            for x = 0, w - 1 do
                local idx = row + x
                local v = fbuf[idx] + brow[(x % 4) + 1] * 2
                if v < 48 then
                    outbuf[idx] = 0
                elseif v < 128 then
                    outbuf[idx] = 85
                elseif v < 204 then
                    outbuf[idx] = 170
                else
                    outbuf[idx] = 255
                end
            end
        end
    else
        for y = 0, h - 1 do
            local brow = BAYER4[(y % 4) + 1]
            local row = y * w
            for x = 0, w - 1 do
                local idx = row + x
                local v = fbuf[idx] + brow[(x % 4) + 1]
                if v < 0 then v = 0 elseif v > 255 then v = 255 end
                outbuf[idx] = math_floor(v / 17 + 0.5) * 17
            end
        end
    end
end

-- ============================================================================
-- 2D HUD Drawing Primitives
-- ============================================================================
function Renderer:setOutPixel(x, y, col)
    if x >= 0 and x < self.w and y >= 0 and y < self.h then
        self.outbuf[y * self.w + x] = col
    end
end

function Renderer:fillRect2D(x, y, rw, rh, col, target_out)
    local buf = target_out and self.outbuf or self.fbuf
    local x0 = math_max(0, math_floor(x))
    local y0 = math_max(0, math_floor(y))
    local x1 = math_min(self.w - 1, math_floor(x + rw - 1))
    local y1 = math_min(self.h - 1, math_floor(y + rh - 1))
    local w = self.w
    for py = y0, y1 do
        local row = py * w
        for px = x0, x1 do
            buf[row + px] = col
        end
    end
end

function Renderer:drawRect2D(x, y, rw, rh, col, target_out)
    local x0, y0 = math_floor(x), math_floor(y)
    local x1, y1 = x0 + math_floor(rw) - 1, y0 + math_floor(rh) - 1
    self:fillRect2D(x0, y0, rw, 1, col, target_out)
    self:fillRect2D(x0, y1, rw, 1, col, target_out)
    self:fillRect2D(x0, y0, 1, rh, col, target_out)
    self:fillRect2D(x1, y0, 1, rh, col, target_out)
end

function Renderer:fillCircle2D(cx, cy, r, col, target_out)
    local buf = target_out and self.outbuf or self.fbuf
    local w, h = self.w, self.h
    local r2 = r * r
    local x0 = math_max(0, math_floor(cx - r))
    local x1 = math_min(w - 1, math_ceil(cx + r))
    local y0 = math_max(0, math_floor(cy - r))
    local y1 = math_min(h - 1, math_ceil(cy + r))
    for py = y0, y1 do
        local dy = py - cy
        local dy2 = dy * dy
        local row = py * w
        for px = x0, x1 do
            local dx = px - cx
            if dx * dx + dy2 <= r2 then
                buf[row + px] = col
            end
        end
    end
end

function Renderer:drawCircleOutline2D(cx, cy, r, col, target_out)
    local buf = target_out and self.outbuf or self.fbuf
    local w, h = self.w, self.h
    local steps = math_max(24, math_floor(r * 6.5))
    for i = 0, steps do
        local a = (i / steps) * 6.2831853
        local px = math_floor(cx + math_cos(a) * r + 0.5)
        local py = math_floor(cy + math_sin(a) * r + 0.5)
        if px >= 0 and px < w and py >= 0 and py < h then
            buf[py * w + px] = col
        end
    end
end

function Renderer:drawLine2D(x0, y0, x1, y1, col, target_out)
    local buf = target_out and self.outbuf or self.fbuf
    local w, h = self.w, self.h
    local dx = x1 - x0
    local dy = y1 - y0
    local steps = math_floor(math_max(math_abs(dx), math_abs(dy)))
    if steps <= 0 then
        local px, py = math_floor(x0), math_floor(y0)
        if px >= 0 and px < w and py >= 0 and py < h then
            buf[py * w + px] = col
        end
        return
    end
    local ix, iy = dx / steps, dy / steps
    local x, y = x0, y0
    for _ = 0, steps do
        local px, py = math_floor(x + 0.5), math_floor(y + 0.5)
        if px >= 0 and px < w and py >= 0 and py < h then
            buf[py * w + px] = col
        end
        x = x + ix
        y = y + iy
    end
end

function Renderer:drawText(x, y, text, col, scale)
    scale = scale or 1
    local str = tostring(text):upper()
    local cx = math_floor(x)
    local cy = math_floor(y)
    local outbuf = self.outbuf
    local w, h = self.w, self.h

    for i = 1, #str do
        local ch = str:sub(i, i)
        local glyph = FONT5X7[ch] or FONT5X7[" "]
        for row = 1, 7 do
            local bits = glyph[row]
            if bits ~= 0 then
                for bit = 0, 4 do
                    local mask = 2 ^ (4 - bit)
                    if math_floor(bits / mask) % 2 == 1 then
                        local bx = cx + bit * scale
                        local by = cy + (row - 1) * scale
                        for sy = 0, scale - 1 do
                            local py = by + sy
                            if py >= 0 and py < h then
                                local r_off = py * w
                                for sx = 0, scale - 1 do
                                    local px = bx + sx
                                    if px >= 0 and px < w then
                                        outbuf[r_off + px] = col
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        cx = cx + 6 * scale
    end
end

return Renderer
