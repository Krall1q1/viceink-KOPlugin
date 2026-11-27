-- Vice Ink: Oceanic 3D - Fully Adaptive E-Ink HUD, Circular Radar & Single-Touch Controls
-- Automatically reflows and scales all controls, hitboxes, radar, and banners to ANY
-- screen size or aspect ratio (4:3 Kindle PW11/Scribe/Oasis, Kobo, 16:9/20:9 tablets & phones).

local math_sin = math.sin
local math_cos = math.cos
local math_floor = math.floor
local math_sqrt = math.sqrt
local math_min = math.min
local math_max = math.max

local HUD = {}
HUD.__index = HUD

function HUD.new(rw, rh, screen_w, screen_h)
    local self = setmetatable({}, HUD)
    self.status_msg = nil
    self.status_timer = 0
    self:reflow(rw, rh, screen_w, screen_h)
    return self
end

-- Dynamically compute responsive layout for any framebuffer (rw x rh) & physical screen
function HUD:reflow(rw, rh, screen_w, screen_h)
    self.rw = rw
    self.rh = rh
    self.screen_w = screen_w or rw
    self.screen_h = screen_h or rh

    local u = math_min(rw, rh)
    local pad = math_max(4, math_floor(u * 0.026))
    self.pad = pad

    -- 1. Adaptive Circular Vice City Radar (Top-Left)
    local rr = math_max(18, math_min(26, math_floor(u * 0.11)))
    self.radar = {
        cx = pad + rr + 1,
        cy = pad + rr + 1,
        radius = rr,
        scale = (rr / 24.0) * 0.095,
    }

    -- 2. Adaptive Single-Touch Analog Stick (Bottom-Left)
    local sr = math_max(23, math_min(33, math_floor(u * 0.14)))
    local kr = math_max(8, math_floor(sr * 0.36))
    self.stick = {
        cx = pad + sr + 3,
        cy = rh - pad - sr - 3,
        radius = sr,
        knob_r = kr,
    }

    -- 3. Adaptive Action Buttons (Right Edge - guaranteed non-overlapping on every screen!)
    local bh = math_max(15, math_min(19, math_floor(rh * 0.082)))
    local bw = math_max(54, math_min(60, math_floor(rw * 0.185)))
    local gap = math_max(3, math_floor(pad * 0.7))
    local rx = rw - bw - pad
    local rx2 = rx - bw - gap

    -- Top-Right utility cluster: E-INK CLN + QUIT (col 1), BAYER + FLIP (col 2 if wide enough)
    local two_col_top = (rw >= 292)
    self.buttons = {
        -- Bottom-Right gameplay buttons
        { id = "mode",    x = rx, y = rh - pad - bh,             w = bw, h = bh, label = "EXIT CAR" },
        { id = "lights",  x = rx, y = rh - pad - (bh * 2) - gap, w = bw, h = bh, label = "LIGHTS:ON" },
        -- Top-Right system/display buttons
        { id = "refresh", x = rx, y = pad,                       w = bw, h = bh, label = "E-INK CLN" },
        { id = "quit",    x = rx, y = pad + bh + gap,            w = bw, h = bh, label = "QUIT" },
    }

    if two_col_top then
        self.buttons[#self.buttons + 1] = { id = "dither", x = rx2, y = pad,            w = bw, h = bh, label = "16G BAYER" }
        self.buttons[#self.buttons + 1] = { id = "flip",   x = rx2, y = pad + bh + gap, w = bw, h = bh, label = "FLIP 180" }
        self.top_right_left_edge = rx2 - gap
    else
        -- Compact narrow-screen stack
        self.buttons[#self.buttons + 1] = { id = "dither", x = rx,  y = pad + (bh + gap) * 2, w = bw, h = bh, label = "16G BAYER" }
        self.buttons[#self.buttons + 1] = { id = "flip",   x = rx,  y = pad + (bh + gap) * 3, w = bw, h = bh, label = "FLIP 180" }
        self.top_right_left_edge = rx - gap
    end

    -- 4. Adaptive Top Telemetry Banner (fits cleanly between Radar and Top-Right Buttons)
    local bx0 = self.radar.cx + self.radar.radius + pad
    local bx1 = self.top_right_left_edge
    local banner_w = math_max(72, bx1 - bx0)
    self.banner = {
        x = bx0,
        y = pad,
        w = banner_w,
        h = 22,
        max_chars = math_max(10, math_floor((banner_w - 6) / 6)),
    }

    -- 5. Adaptive Bottom Speedometer (centered cleanly between Analog Stick and Right Buttons)
    local sp_w = 76
    local sp_h = 25
    local left_bound = self.stick.cx + self.stick.radius + pad
    local right_bound = rx - pad
    local mid_x = math_floor((left_bound + right_bound - sp_w) * 0.5)
    mid_x = math_max(left_bound, math_min(right_bound - sp_w, mid_x))
    self.speedo = {
        x = mid_x,
        y = rh - pad - sp_h,
        w = sp_w,
        h = sp_h,
    }
end

function HUD:flashMessage(msg, secs)
    self.status_msg = msg
    self.status_timer = secs or 2.0
end

function HUD:hitButton(fx, fy)
    -- Slightly generous touch padding (+3px) for comfortable finger taps on E-Ink
    for i = 1, #self.buttons do
        local b = self.buttons[i]
        if fx >= b.x - 3 and fx <= b.x + b.w + 3 and fy >= b.y - 3 and fy <= b.y + b.h + 3 then
            return b.id
        end
    end
    return nil
end

function HUD:isInsideStick(fx, fy, pad_mult)
    local s = self.stick
    local dx = fx - s.cx
    local dy = fy - s.cy
    local r = s.radius * (pad_mult or 1.45)
    return (dx * dx + dy * dy) <= (r * r)
end

function HUD:computeStick(fx, fy)
    local s = self.stick
    local dx = fx - s.cx
    local dy = s.cy - fy
    local dist = math_sqrt(dx * dx + dy * dy)
    if dist < 2.0 then
        return 0, 0
    end
    local mag = math_min(1.0, dist / s.radius)
    return (dx / dist) * mag, (dy / dist) * mag
end

function HUD:drawRadar(r, physics)
    local rad = self.radar
    local cx, cy, rr = rad.cx, rad.cy, rad.radius
    local sc = rad.scale

    local p = (physics.mode == "car") and physics.car or physics.foot
    local cam_yaw = physics.cam.yaw
    local sin_y, cos_y = math_sin(cam_yaw), math_cos(cam_yaw)

    r:fillCircle2D(cx, cy, rr, 255, true)
    r:drawCircleOutline2D(cx, cy, rr, 0, true)
    r:drawCircleOutline2D(cx, cy, rr - 1, 0, true)

    local function toRadar(wx, wz)
        local dx = wx - p.x
        local dz = wz - p.z
        local rx = (dx * cos_y - dz * sin_y) * sc
        local ry = -(dx * sin_y + dz * cos_y) * sc
        return cx + rx, cy + ry
    end

    local function radarRoad(x1, z1, x2, z2, col)
        local px1, py1 = toRadar(x1, z1)
        local px2, py2 = toRadar(x2, z2)
        local steps = 16
        for i = 0, steps do
            local t = i / steps
            local px = px1 + (px2 - px1) * t
            local py = py1 + (py2 - py1) * t
            local ddx, ddy = px - cx, py - cy
            if ddx * ddx + ddy * ddy <= (rr - 3) * (rr - 3) then
                r:setOutPixel(math_floor(px), math_floor(py), col)
                r:setOutPixel(math_floor(px) + 1, math_floor(py), col)
            end
        end
    end

    radarRoad(0, -480, 0, 480, 85)
    radarRoad(-180, -440, -180, 440, 85)
    radarRoad(-540, 0, 240, 0, 85)
    radarRoad(-200, -220, 14, -220, 110)
    radarRoad(-200, 220, 14, 220, 110)
    radarRoad(102, -450, 102, 450, 170)

    if physics.mode == "foot" then
        local carx, cary = toRadar(physics.car.x, physics.car.z)
        local ddx, ddy = carx - cx, cary - cy
        local d = math_sqrt(ddx * ddx + ddy * ddy)
        if d > rr - 4 then
            carx = cx + (ddx / d) * (rr - 4)
            cary = cy + (ddy / d) * (rr - 4)
        end
        r:fillRect2D(carx - 2, cary - 2, 5, 5, 0, true)
        r:setOutPixel(math_floor(carx), math_floor(cary), 255)
    end

    local nx = cx - sin_y * (rr - 4)
    local ny = cy - cos_y * (rr - 4)
    r:fillCircle2D(nx, ny, 4, 0, true)
    r:drawText(nx - 2, ny - 3, "N", 255, 1)

    r:fillCircle2D(cx, cy, 3, 0, true)
    r:drawLine2D(cx, cy - 5, cx, cy, 0, true)
end

function HUD:drawStick(r, physics)
    local s = self.stick
    local cx, cy, rr = s.cx, s.cy, s.radius

    r:fillCircle2D(cx, cy, rr, 245, true)
    r:drawCircleOutline2D(cx, cy, rr, 0, true)
    r:drawCircleOutline2D(cx, cy, rr - 1, 0, true)

    r:drawLine2D(cx - rr + 4, cy, cx + rr - 4, cy, 170, true)
    r:drawLine2D(cx, cy - rr + 4, cx, cy + rr - 4, 170, true)
    r:drawText(cx - 8, cy - rr + 3, "GAS", 85, 1)
    r:drawText(cx - 8, cy + rr - 10, "REV", 85, 1)

    local kx = cx + physics.input.steer * (rr - s.knob_r + 2)
    local ky = cy - physics.input.throttle * (rr - s.knob_r + 2)
    local knob_col = physics.input.stick_active and 0 or 68
    r:fillCircle2D(kx, ky, s.knob_r, knob_col, true)
    r:drawCircleOutline2D(kx, ky, s.knob_r, 0, true)
    r:fillCircle2D(kx, ky, 3, 255, true)
end

function HUD:draw(r, physics, world, drawn_objs, total_objs, culled_objs, refresh_mode)
    for i = 1, #self.buttons do
        local b = self.buttons[i]
        if b.id == "mode" then
            if physics.mode == "car" then
                b.label = "EXIT CAR"
            elseif physics:canEnterCar() then
                b.label = "ENTER CAR"
            else
                b.label = "ON FOOT"
            end
        elseif b.id == "lights" then
            b.label = physics.car.lights_on and "LIGHTS:ON" or "LIGHTS:OF"
        elseif b.id == "dither" then
            b.label = (r.dither_mode == 1) and "16G BAYER" or "4G SHARP"
        end
    end

    -- 1. Adaptive Top Telemetry Banner
    local bn = self.banner
    local p = (physics.mode == "car") and physics.car or physics.foot
    local district = world:getDistrictName(p.x, p.z)
    local stats_full = string.format("8FPS | OB:%d/%d C:%d", drawn_objs, total_objs, culled_objs)
    local stats_short = string.format("8FPS %d/%d", drawn_objs, total_objs)
    local stats = (#stats_full <= bn.max_chars) and stats_full or stats_short
    if #district > bn.max_chars then
        district = district:sub(1, bn.max_chars)
    end

    r:fillRect2D(bn.x, bn.y, bn.w, bn.h, 255, true)
    r:drawRect2D(bn.x, bn.y, bn.w, bn.h, 0, true)
    r:drawText(bn.x + 3, bn.y + 3, district, 0, 1)
    r:drawText(bn.x + 3, bn.y + 12, stats, 85, 1)

    -- 2. Circular Radar & Analog Stick
    self:drawRadar(r, physics)
    self:drawStick(r, physics)

    -- 3. Adaptive Speedometer (KM/H + Gear)
    local sp = self.speedo
    local kmh = math_floor(physics:getKMH() + 0.5)
    local gear = physics:getGear()
    r:fillRect2D(sp.x, sp.y, sp.w, sp.h, 255, true)
    r:drawRect2D(sp.x, sp.y, sp.w, sp.h, 0, true)
    r:drawText(sp.x + 5, sp.y + 4, string.format("%02d", kmh), 0, 2)
    r:drawText(sp.x + 34, sp.y + 5, "KM/H", 0, 1)
    r:drawText(sp.x + 34, sp.y + 14, "GEAR:" .. gear, 85, 1)

    -- 4. Adaptive Action Buttons (centered labels inside each button)
    for i = 1, #self.buttons do
        local b = self.buttons[i]
        local active = (b.id == "mode" and physics.mode == "foot" and physics:canEnterCar())
        local bg = active and 0 or 255
        local fg = active and 255 or 0
        r:fillRect2D(b.x, b.y, b.w, b.h, bg, true)
        r:drawRect2D(b.x, b.y, b.w, b.h, 0, true)
        local txt_w = #b.label * 6 - 1
        local tx = b.x + math_max(2, math_floor((b.w - txt_w) * 0.5))
        local ty = b.y + math_max(2, math_floor((b.h - 7) * 0.5))
        r:drawText(tx, ty, b.label, fg, 1)
    end

    -- 5. Toast Notification Banner (centered below top banner)
    if self.status_msg and self.status_timer > 0 then
        local tw = math_min(self.rw - 12, #self.status_msg * 6 + 10)
        local tx = math_floor((self.rw - tw) * 0.5)
        local ty = bn.y + bn.h + 5
        r:fillRect2D(tx, ty, tw, 15, 0, true)
        r:drawRect2D(tx, ty, tw, 15, 255, true)
        r:drawText(tx + 5, ty + 4, self.status_msg, 255, 1)
    end
end

return HUD
