-- Vice Ink: Oceanic 3D - Heavy KM/H Cruiser Physics, On-Foot Mode & Delayed Auto-Camera

local Config = require("viceink_config")
local math_sin = math.sin
local math_cos = math.cos
local math_abs = math.abs
local math_max = math.max
local math_min = math.min
local math_sqrt = math.sqrt

local Physics = {}
Physics.__index = Physics

local function normAngle(a)
    while a > 3.14159265 do a = a - 6.2831853 end
    while a < -3.14159265 do a = a + 6.2831853 end
    return a
end

function Physics.new()
    local self = setmetatable({}, Physics)
    self:reset()
    return self
end

function Physics:reset()
    self.mode = "car"

    self.car = {
        x = 3.5,
        y = 0.0,
        z = -45.0,
        yaw = 0.0,
        speed = 0.0,
        steer = 0.0,
        wheel_spin = 0.0,
        pitch = 0.0,
        roll = 0.0,
        braking = false,
        lights_on = true,
    }

    self.foot = {
        x = 1.2,
        y = 0.0,
        z = -45.0,
        yaw = 0.0,
        speed = 0.0,
        walk_phase = 0.0,
    }

    self.cam = {
        x = 3.5,
        y = 3.2,
        z = -53.4,
        follow_yaw = 0.0,
        free_yaw = 0.0,
        free_pitch = 0.0,
        yaw = 0.0,
        pitch = Config.CAM_PITCH_CAR,
        is_freelooking = false,
    }

    self.input = {
        throttle = 0.0,
        steer = 0.0,
        stick_active = false,
    }

    self.time_sec = 0.0
end

function Physics:getKMH()
    if self.mode == "car" then
        return math_abs(self.car.speed) * 3.6
    else
        return math_abs(self.foot.speed) * 3.6
    end
end

function Physics:getGear()
    if self.mode == "foot" then
        return "W"
    end
    local s = self.car.speed
    if s < -0.25 then return "R"
    elseif s > 0.25 then return "D"
    else return "P" end
end

function Physics:distToCar()
    local dx = self.foot.x - self.car.x
    local dz = self.foot.z - self.car.z
    return math_sqrt(dx * dx + dz * dz)
end

function Physics:canEnterCar()
    return self.mode == "foot" and self:distToCar() <= Config.CAR_ENTER_DIST
end

function Physics:toggleMode(world)
    if self.mode == "car" then
        if math_abs(self.car.speed) * 3.6 > 28.0 then
            self.car.speed = self.car.speed * 0.4
        else
            self.car.speed = 0.0
        end
        self.car.braking = false

        local rx = math_cos(self.car.yaw)
        local rz = -math_sin(self.car.yaw)
        local sx = self.car.x - rx * 2.1
        local sz = self.car.z - rz * 2.1
        sx, sz = world:resolveCollision(self.car.x, self.car.z, sx, sz, 0.5)

        self.foot.x = sx
        self.foot.z = sz
        self.foot.y = world:getGroundY(sx, sz)
        self.foot.yaw = self.car.yaw
        self.foot.speed = 0.0
        self.foot.walk_phase = 0.0
        self.mode = "foot"
        return true, "ON FOOT"
    else
        if self:canEnterCar() then
            self.mode = "car"
            self.cam.free_yaw = 0.0
            self.cam.free_pitch = 0.0
            return true, "IN OCEANIC"
        end
        return false, "TOO FAR"
    end
end

function Physics:addFreeLook(dyaw, dpitch)
    self.cam.is_freelooking = true
    self.cam.free_yaw = normAngle(self.cam.free_yaw + dyaw)
    self.cam.free_pitch = math_max(-0.22, math_min(0.42, self.cam.free_pitch + dpitch))
end

function Physics:releaseFreeLook()
    self.cam.is_freelooking = false
end

function Physics:step(dt, world)
    self.time_sec = self.time_sec + dt
    local thr = self.input.throttle
    local str = self.input.steer

    if self.mode == "car" then
        local c = self.car
        local max_fwd = Config.CAR_MAX_KMH / 3.6
        local max_rev = Config.CAR_MAX_REV_KMH / 3.6
        local prev_speed = c.speed
        c.braking = false

        if thr > 0.05 then
            if c.speed < -0.2 then
                c.speed = math_min(0.0, c.speed + Config.CAR_BRAKE * thr * dt)
                c.braking = true
            else
                local curve = 1.0 - 0.35 * (c.speed / max_fwd)
                c.speed = math_min(max_fwd, c.speed + Config.CAR_ACCEL * thr * curve * dt)
            end
        elseif thr < -0.05 then
            local b = -thr
            if c.speed > 0.35 then
                c.speed = math_max(0.0, c.speed - Config.CAR_BRAKE * b * dt)
                c.braking = true
            else
                c.speed = math_max(-max_rev, c.speed - Config.CAR_REV_ACCEL * b * dt)
                c.braking = true
            end
        else
            if math_abs(c.speed) < 0.08 then
                c.speed = 0.0
            else
                local sign = (c.speed > 0) and 1 or -1
                c.speed = c.speed - sign * (Config.CAR_DRAG + math_abs(c.speed) * 0.05) * dt
            end
        end

        local target_steer = str * Config.CAR_MAX_STEER_VIS
        c.steer = c.steer + (target_steer - c.steer) * math_min(1.0, dt * 8.0)

        local abs_s = math_abs(c.speed)
        if abs_s > 0.15 then
            local dir = (c.speed >= 0) and 1.0 or -1.0
            local speed_factor = math_min(1.0, abs_s / 5.5) * (1.0 - 0.28 * (abs_s / max_fwd))
            c.yaw = normAngle(c.yaw + str * Config.CAR_TURN_RATE * speed_factor * dir * dt)
        end

        local nx = c.x + math_sin(c.yaw) * c.speed * dt
        local nz = c.z + math_cos(c.yaw) * c.speed * dt
        local rx, rz, hit = world:resolveCollision(c.x, c.z, nx, nz, 1.5)
        c.x, c.z = rx, rz
        c.y = world:getGroundY(rx, rz)
        if hit then
            c.speed = c.speed * 0.25
        end

        c.wheel_spin = (c.wheel_spin + (c.speed * dt) / Config.CAR_WHEEL_RADIUS) % 6.2831853

        local accel_now = (c.speed - prev_speed) / math_max(0.001, dt)
        local target_pitch = math_max(-0.045, math_min(0.045, -accel_now * 0.006))
        local target_roll = math_max(-0.07, math_min(0.07, -str * (c.speed / max_fwd) * 0.075))
        c.pitch = c.pitch + (target_pitch - c.pitch) * math_min(1.0, dt * 6.0)
        c.roll  = c.roll  + (target_roll  - c.roll)  * math_min(1.0, dt * 6.0)
    else
        local f = self.foot
        local mag = math_sqrt(thr * thr + str * str)
        if mag > 0.08 then
            f.yaw = normAngle(f.yaw + str * Config.FOOT_TURN_RATE * dt)
            local move_amt = thr
            if math_abs(move_amt) < 0.15 and math_abs(str) > 0.35 then
                move_amt = 0.0
            end
            f.speed = move_amt * Config.FOOT_WALK_SPEED
            local nx = f.x + math_sin(f.yaw) * f.speed * dt
            local nz = f.z + math_cos(f.yaw) * f.speed * dt
            local rx, rz = world:resolveCollision(f.x, f.z, nx, nz, 0.45)
            f.x, f.z = rx, rz
            f.y = world:getGroundY(rx, rz)
            f.walk_phase = (f.walk_phase + math_abs(f.speed) * dt * 2.4) % 6.2831853
        else
            f.speed = 0.0
            f.walk_phase = f.walk_phase * (1.0 - math_min(1.0, dt * 6.0))
        end

        local c = self.car
        if math_abs(c.speed) > 0.05 then
            local sign = (c.speed > 0) and 1 or -1
            c.speed = c.speed - sign * 4.5 * dt
            if sign * c.speed < 0 then c.speed = 0 end
            local nx = c.x + math_sin(c.yaw) * c.speed * dt
            local nz = c.z + math_cos(c.yaw) * c.speed * dt
            c.x, c.z = world:resolveCollision(c.x, c.z, nx, nz, 1.5)
            c.y = world:getGroundY(c.x, c.z)
            c.wheel_spin = (c.wheel_spin + (c.speed * dt) / Config.CAR_WHEEL_RADIUS) % 6.2831853
        end
    end

    local target = (self.mode == "car") and self.car or self.foot
    local cam = self.cam

    local diff = normAngle(target.yaw - cam.follow_yaw)
    local lag_speed = Config.CAM_FOLLOW_LAG
    if self.mode == "car" and math_abs(self.car.speed) > 2.0 then
        lag_speed = Config.CAM_FOLLOW_LAG * 1.15
    end
    cam.follow_yaw = normAngle(cam.follow_yaw + diff * math_min(1.0, dt * lag_speed))

    if (not cam.is_freelooking) and (self.input.stick_active or math_abs(target.speed) > 0.4) then
        local ret = math_min(1.0, dt * Config.CAM_FREELOOK_RETURN)
        cam.free_yaw = cam.free_yaw * (1.0 - ret)
        cam.free_pitch = cam.free_pitch * (1.0 - ret)
        if math_abs(cam.free_yaw) < 0.01 then cam.free_yaw = 0 end
        if math_abs(cam.free_pitch) < 0.01 then cam.free_pitch = 0 end
    end

    local total_yaw = normAngle(cam.follow_yaw + cam.free_yaw)
    local base_dist   = (self.mode == "car") and Config.CAM_DIST_CAR   or Config.CAM_DIST_FOOT
    local base_height = (self.mode == "car") and Config.CAM_HEIGHT_CAR or Config.CAM_HEIGHT_FOOT
    local base_pitch  = (self.mode == "car") and Config.CAM_PITCH_CAR  or Config.CAM_PITCH_FOOT

    cam.yaw = total_yaw
    cam.pitch = base_pitch + cam.free_pitch
    cam.x = target.x - math_sin(total_yaw) * base_dist
    cam.z = target.z - math_cos(total_yaw) * base_dist
    cam.y = target.y + base_height + cam.free_pitch * 3.5
end

return Physics
