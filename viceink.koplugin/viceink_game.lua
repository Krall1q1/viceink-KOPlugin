-- Vice Ink: Oceanic 3D - KOReader Fullscreen Game Widget (v2.0)
-- Auto-switches ANY device to Landscape on launch (restores original rotation on exit),
-- dynamically computes aspect-exact framebuffer & responsive HUD for any e-reader/tablet,
-- locks rendering at 8 FPS, and routes Single-Touch controls.

local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local UIManager = require("ui/uimanager")
local Screen = Device.screen

local Config = require("viceink_config")
local Renderer = require("viceink_renderer")
local Models = require("viceink_models")
local World = require("viceink_world")
local Physics = require("viceink_physics")
local HUD = require("viceink_hud")

local math_sin = math.sin
local math_cos = math.cos
local math_floor = math.floor
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt

local COLOR8_LUT = {}
for i = 0, 255 do
    COLOR8_LUT[i] = Blitbuffer.Color8(i)
end

local ViceInkGame = InputContainer:extend{
    name = "viceink_game",
    covers_fullscreen = true,
    is_always_active = true,
}

-- Force device into Landscape mode automatically (saving previous orientation to restore on exit)
function ViceInkGame:enterLandscape()
    if not Config.FORCE_LANDSCAPE then return end
    if self.prev_rotation_mode == nil and Screen.getRotationMode then
        local ok, cur_rot = pcall(function() return Screen:getRotationMode() end)
        if ok then
            self.prev_rotation_mode = cur_rot
        end
    end
    local is_landscape = (Screen:getWidth() >= Screen:getHeight())
    if Screen.getScreenMode then
        local ok, sm = pcall(function() return Screen:getScreenMode() end)
        if ok and sm == "landscape" then
            is_landscape = true
        elseif ok and sm == "portrait" then
            is_landscape = false
        end
    end
    if not is_landscape and Screen.setRotationMode then
        local target_rot = Screen.DEVICE_ROTATED_CLOCKWISE or 1
        pcall(function() Screen:setRotationMode(target_rot) end)
    end
end

-- Flip Landscape 180 degrees (Clockwise <-> Counter-Clockwise) for left/right bezel grip
function ViceInkGame:flipLandscape()
    if not Screen.setRotationMode or not Screen.getRotationMode then
        self.hud:flashMessage("ROTATION NOT SUPPORTED", 1.5)
        return
    end
    local cw  = Screen.DEVICE_ROTATED_CLOCKWISE or 1
    local ccw = Screen.DEVICE_ROTATED_COUNTER_CLOCKWISE or 3
    local cur = Screen:getRotationMode()
    local next_rot = (cur == cw) and ccw or cw
    pcall(function() Screen:setRotationMode(next_rot) end)
    self:setupViewport()
    self:renderScene()
    self.hud:flashMessage("LANDSCAPE FLIPPED", 1.4)
    UIManager:setDirty(self, "full")
end

-- Restore user's original KOReader rotation mode cleanly when exiting
function ViceInkGame:restoreRotation()
    if self.restored_rotation then return end
    self.restored_rotation = true
    if self.prev_rotation_mode ~= nil and Screen.setRotationMode and Screen.getRotationMode then
        local ok, cur = pcall(function() return Screen:getRotationMode() end)
        if ok and cur ~= self.prev_rotation_mode then
            pcall(function() Screen:setRotationMode(self.prev_rotation_mode) end)
        end
    end
end

-- Dynamically adapt internal 3D resolution, aspect ratio, FOV, HUD & touch zones to current screen
function ViceInkGame:setupViewport()
    local sw = Screen:getWidth()
    local sh = Screen:getHeight()
    self.dimen = Geom:new{ w = sw, h = sh }

    -- Compute exact aspect-matched framebuffer within constant fast pixel budget (multiples of 4 for Bayer 4x4)
    local aspect = sw / math_max(1, sh)
    local rw = math_floor(math_sqrt(Config.TARGET_PIXEL_BUDGET * aspect) / 4) * 4
    rw = math_max(Config.MIN_RENDER_W, math_min(Config.MAX_RENDER_W, rw))
    local rh = math_floor((rw / aspect) / 4) * 4
    rh = math_max(Config.MIN_RENDER_H, math_min(Config.MAX_RENDER_H, rh))

    local prev_dither = self.renderer and self.renderer.dither_mode or 1
    self.rw = rw
    self.rh = rh
    self.renderer = Renderer.new(rw, rh, Config.VFOV_SCALE, Config.NEAR_CLIP, prev_dither)

    if self.hud then
        self.hud:reflow(rw, rh, sw, sh)
    else
        self.hud = HUD.new(rw, rh, sw, sh)
    end

    -- Refresh single-touch gesture hitboxes to cover the full adapted screen
    self.ges_events = {
        Tap         = { GestureRange:new{ ges = "tap", range = self.dimen } },
        Pan         = { GestureRange:new{ ges = "pan", range = self.dimen } },
        PanRelease  = { GestureRange:new{ ges = "pan_release", range = self.dimen } },
        Hold        = { GestureRange:new{ ges = "hold", range = self.dimen } },
        HoldRelease = { GestureRange:new{ ges = "hold_release", range = self.dimen } },
        Swipe       = { GestureRange:new{ ges = "swipe", range = self.dimen } },
    }
end

function ViceInkGame:init()
    self.refresh_mode = Config.DEFAULT_REFRESH
    self.frame_count = 0
    self.running = true
    self.restored_rotation = false

    -- 1. Switch device automatically to Landscape
    self:enterLandscape()

    -- 2. Dynamically adapt framebuffer, FOV & HUD to this exact device's screen
    self:setupViewport()

    -- 3. Initialize World, Heavy KM/H Physics & 3D Models
    self.world = World.new()
    self.physics = Physics.new()
    self.oceanic_body = Models.buildOceanicBody()
    self.oceanic_brakes = Models.buildOceanicBrakeLights()
    self.oceanic_wheel = Models.buildWheelMesh(Config.CAR_WHEEL_RADIUS, 0.24)
    self.char_parts = Models.buildCharacterParts()

    self.drag_mode = nil
    self.last_pan_x = nil
    self.last_pan_y = nil

    self:renderScene()
    self.hud:flashMessage(string.format("AUTO %dx%d | 8FPS", self.dimen.w, self.dimen.h), 2.5)

    self.tick_cb = function()
        self:onTick()
    end
    UIManager:scheduleIn(Config.FRAME_DT, self.tick_cb)
end

-- Automatically reflow if screen size/orientation changes while running (e.g., foldables, Android, Kobo gyro)
function ViceInkGame:onScreenResize()
    if not self.running then return end
    self:setupViewport()
    self:renderScene()
    UIManager:setDirty(self, "full")
end

function ViceInkGame:screenToBuf(sx, sy)
    local fx = (sx / math_max(1, self.dimen.w)) * self.rw
    local fy = (sy / math_max(1, self.dimen.h)) * self.rh
    return fx, fy
end

function ViceInkGame:drawOceanic()
    local r = self.renderer
    local c = self.physics.car

    r:drawMesh(self.oceanic_body, c.x, c.y, c.z, c.yaw, c.pitch, c.roll, 1.0, 1.0, nil)

    local brake_mult = c.braking and 1.0 or 0.35
    r:drawMesh(self.oceanic_brakes, c.x, c.y, c.z, c.yaw, c.pitch, c.roll, 1.0, brake_mult, nil)

    local sy, cy = math_sin(c.yaw), math_cos(c.yaw)
    local wheel_offsets = {
        { -0.96, 0.36,  1.58, true  },
        {  0.96, 0.36,  1.58, true  },
        { -0.96, 0.36, -1.52, false },
        {  0.96, 0.36, -1.52, false },
    }
    for i = 1, 4 do
        local wo = wheel_offsets[i]
        local lx, ly, lz, is_front = wo[1], wo[2], wo[3], wo[4]
        local wx = c.x + lx * cy + lz * sy
        local wz = c.z - lx * sy + lz * cy
        local wy = c.y + ly
        local wyaw = c.yaw + (is_front and c.steer or 0.0)
        r:drawMesh(self.oceanic_wheel, wx, wy, wz, wyaw, c.wheel_spin, 0, 1.0, 1.0, nil)
    end

    if c.lights_on then
        local fx, fz = sy, cy
        local rx, rz = cy, -sy
        local bx = c.x + fx * 2.65
        local bz = c.z + fz * 2.65
        local ex = c.x + fx * 15.0
        local ez = c.z + fz * 15.0
        local gy = c.y + 0.14
        r:drawLine3D(bx - rx * 0.78, gy, bz - rz * 0.78, ex - rx * 2.4, gy, ez - rz * 2.4, 245)
        r:drawLine3D(bx + rx * 0.78, gy, bz + rz * 0.78, ex + rx * 2.4, gy, ez + rz * 2.4, 245)
    end
end

function ViceInkGame:drawCharacter()
    local r = self.renderer
    local f = self.physics.foot
    local sy, cy = math_sin(f.yaw), math_cos(f.yaw)
    local swing = math_sin(f.walk_phase) * 0.55

    r:drawMesh(self.char_parts.torso, f.x, f.y, f.z, f.yaw, 0, 0, 1.0, 1.0, nil)
    r:drawMesh(self.char_parts.leg, f.x - 0.14 * cy, f.y + 0.82, f.z + 0.14 * sy, f.yaw,  swing, 0, 1.0, 1.0, nil)
    r:drawMesh(self.char_parts.leg, f.x + 0.14 * cy, f.y + 0.82, f.z - 0.14 * sy, f.yaw, -swing, 0, 1.0, 1.0, nil)
    r:drawMesh(self.char_parts.arm, f.x - 0.34 * cy, f.y + 1.38, f.z + 0.34 * sy, f.yaw, -swing * 0.85, 0, 1.0, 1.0, nil)
    r:drawMesh(self.char_parts.arm, f.x + 0.34 * cy, f.y + 1.38, f.z - 0.34 * sy, f.yaw,  swing * 0.85, 0, 1.0, 1.0, nil)
end

function ViceInkGame:renderScene()
    -- Auto-detect silent screen dimension changes (some devices resize asynchronously)
    if Screen:getWidth() ~= self.dimen.w or Screen:getHeight() ~= self.dimen.h then
        self:setupViewport()
    end

    local r = self.renderer
    local cam = self.physics.cam

    r:setCamera(cam.x, cam.y, cam.z, cam.yaw, cam.pitch)
    r:clear(self.physics.time_sec)

    self.world:renderGround(r, self.physics.time_sec)
    local drawn, total, culled = self.world:renderObjects(r)
    self:drawOceanic()

    if self.physics.mode == "foot" then
        self:drawCharacter()
    end

    r:applyBayerDither()
    self.hud:draw(r, self.physics, self.world, drawn, total, culled, self.refresh_mode)
end

function ViceInkGame:onTick()
    if not self.running then return end

    local sub_dt = Config.FRAME_DT / Config.PHYSICS_SUBSTEPS
    for _ = 1, Config.PHYSICS_SUBSTEPS do
        self.physics:step(sub_dt, self.world)
    end

    if self.hud.status_timer > 0 then
        self.hud.status_timer = self.hud.status_timer - Config.FRAME_DT
    end

    self:renderScene()
    self.frame_count = self.frame_count + 1

    local rmode = self.refresh_mode
    if Config.AUTO_FULL_REFRESH_FRAMES > 0 and (self.frame_count % Config.AUTO_FULL_REFRESH_FRAMES == 0) then
        rmode = "full"
    end
    UIManager:setDirty(self, rmode)
    UIManager:scheduleIn(Config.FRAME_DT, self.tick_cb)
end

function ViceInkGame:paintTo(bb, x, y)
    local sw, sh = self.dimen.w, self.dimen.h
    local rw, rh = self.rw, self.rh
    local outbuf = self.renderer.outbuf

    for py = 0, rh - 1 do
        local sy0 = y + math_floor((py * sh) / rh)
        local sy1 = y + math_floor(((py + 1) * sh) / rh)
        local sh_span = sy1 - sy0
        if sh_span > 0 then
            local row = py * rw
            local px = 0
            while px < rw do
                local col = outbuf[row + px]
                local run_end = px + 1
                while run_end < rw and outbuf[row + run_end] == col do
                    run_end = run_end + 1
                end
                local sx0 = x + math_floor((px * sw) / rw)
                local sx1 = x + math_floor((run_end * sw) / rw)
                local sw_span = sx1 - sx0
                if sw_span > 0 then
                    bb:paintRect(sx0, sy0, sw_span, sh_span, COLOR8_LUT[col])
                end
                px = run_end
            end
        end
    end
end

function ViceInkGame:onTap(_, ges)
    if not ges or not ges.pos then return true end
    local fx, fy = self:screenToBuf(ges.pos.x, ges.pos.y)
    local btn = self.hud:hitButton(fx, fy)

    if btn == "quit" then
        self:closeGame()
        return true
    elseif btn == "refresh" then
        self.hud:flashMessage("E-INK FULL REFRESH", 1.2)
        UIManager:setDirty(self, "full")
        return true
    elseif btn == "flip" then
        self:flipLandscape()
        return true
    elseif btn == "dither" then
        self.renderer.dither_mode = (self.renderer.dither_mode == 1) and 2 or 1
        self.hud:flashMessage((self.renderer.dither_mode == 1) and "16-GRAY HD BAYER" or "4-GRAY SHARP INK", 1.5)
        return true
    elseif btn == "lights" then
        self.physics.car.lights_on = not self.physics.car.lights_on
        self.hud:flashMessage(self.physics.car.lights_on and "HEADLIGHTS ON" or "HEADLIGHTS OFF", 1.2)
        return true
    elseif btn == "mode" then
        local ok, msg = self.physics:toggleMode(self.world)
        self.hud:flashMessage(ok and msg or "WALK CLOSER TO CAR", 1.6)
        return true
    end

    if self.hud:isInsideStick(fx, fy, 1.35) then
        local st, th = self.hud:computeStick(fx, fy)
        self.physics.input.steer = st
        self.physics.input.throttle = th
        self.physics.input.stick_active = true
        UIManager:scheduleIn(0.25, function()
            if self.running and self.drag_mode ~= "stick" then
                self.physics.input.steer = 0
                self.physics.input.throttle = 0
                self.physics.input.stick_active = false
            end
        end)
    else
        self.physics.cam.free_yaw = 0
        self.physics.cam.free_pitch = 0
    end
    return true
end

function ViceInkGame:onHold(_, ges)
    if not ges or not ges.pos then return true end
    local fx, fy = self:screenToBuf(ges.pos.x, ges.pos.y)
    if self.hud:isInsideStick(fx, fy, 1.5) then
        self.drag_mode = "stick"
        local st, th = self.hud:computeStick(fx, fy)
        self.physics.input.steer = st
        self.physics.input.throttle = th
        self.physics.input.stick_active = true
    end
    return true
end

function ViceInkGame:onHoldRelease(_, _)
    if self.drag_mode == "stick" then
        self.drag_mode = nil
        self.physics.input.steer = 0
        self.physics.input.throttle = 0
        self.physics.input.stick_active = false
    end
    return true
end

function ViceInkGame:onPan(_, ges)
    if not ges or not ges.pos then return true end
    local fx, fy = self:screenToBuf(ges.pos.x, ges.pos.y)

    if not self.drag_mode then
        if self.hud:isInsideStick(fx, fy, 1.55) then
            self.drag_mode = "stick"
        else
            self.drag_mode = "camera"
            self.last_pan_x = fx
            self.last_pan_y = fy
        end
    end

    if self.drag_mode == "stick" then
        local st, th = self.hud:computeStick(fx, fy)
        self.physics.input.steer = st
        self.physics.input.throttle = th
        self.physics.input.stick_active = true
    elseif self.drag_mode == "camera" then
        if self.last_pan_x then
            local dx = fx - self.last_pan_x
            local dy = fy - self.last_pan_y
            self.physics:addFreeLook(dx * 0.022, dy * 0.008)
        end
        self.last_pan_x = fx
        self.last_pan_y = fy
    end
    return true
end

function ViceInkGame:onPanRelease(_, _)
    if self.drag_mode == "stick" then
        self.physics.input.steer = 0
        self.physics.input.throttle = 0
        self.physics.input.stick_active = false
    elseif self.drag_mode == "camera" then
        self.physics:releaseFreeLook()
    end
    self.drag_mode = nil
    self.last_pan_x = nil
    self.last_pan_y = nil
    return true
end

function ViceInkGame:onSwipe(_, ges)
    if not ges or not ges.direction then return true end
    if ges.direction == "west" then
        self.physics:addFreeLook(-0.55, 0)
        self.physics:releaseFreeLook()
    elseif ges.direction == "east" then
        self.physics:addFreeLook(0.55, 0)
        self.physics:releaseFreeLook()
    end
    return true
end

function ViceInkGame:closeGame()
    self.running = false
    if self.tick_cb then
        UIManager:unschedule(self.tick_cb)
        self.tick_cb = nil
    end
    UIManager:close(self)
    self:restoreRotation()
    UIManager:setDirty("all", "full")
end

function ViceInkGame:onCloseWidget()
    self.running = false
    if self.tick_cb then
        UIManager:unschedule(self.tick_cb)
        self.tick_cb = nil
    end
    self:restoreRotation()
end

return ViceInkGame
