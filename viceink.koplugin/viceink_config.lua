-- Vice Ink: Oceanic 3D - Global Configuration (v2.0)
-- Auto-Landscape & Responsive Multi-Device scaling for Kindle Paperwhite 11+,
-- Kindle Scribe, Kindle Oasis, Kobo, PocketBook, and Android KOReader devices.

local Config = {
    VERSION = "2.0.0",
    TITLE = "VICE INK: OCEANIC",

    -- Display, Auto-Landscape & Adaptive Resolution
    FORCE_LANDSCAPE = true,       -- Automatically switch device to Landscape on launch & restore on exit
    TARGET_FPS = 8,               -- Hard lock at 8 FPS for E-Ink stability
    FRAME_DT = 0.125,             -- 1 / 8 second per displayed frame
    PHYSICS_SUBSTEPS = 4,         -- 4x 32Hz physics sub-steps per frame for smooth handling
    TARGET_PIXEL_BUDGET = 69120,  -- ~304x228 (4:3) or ~352x196 (16:9) constant fast CPU load
    MIN_RENDER_W = 224,
    MAX_RENDER_W = 416,
    MIN_RENDER_H = 160,
    MAX_RENDER_H = 288,
    DEFAULT_REFRESH = "fast",     -- "fast" (8 FPS Carta 1200) or "partial" (16-gray crisp)
    AUTO_FULL_REFRESH_FRAMES = 0, -- 0 = manual only (E-INK CLN button)

    -- 3D Camera & Culling (vertical-normalized FOV so any aspect ratio looks natural)
    VFOV_SCALE = 1.18,            -- Focal length = min(rw, rh) * VFOV_SCALE
    NEAR_CLIP = 0.9,              -- Near plane clip (meters)
    DRAW_DIST = 210.0,            -- Max object draw distance (meters)
    CHUNK_SIZE = 120.0,           -- Spatial chunk grid size (meters)
    WORLD_HALF = 600.0,           -- 1200m x 1200m total map (-600..+600)

    -- 1957 Oceanic Heavy Cruiser Physics (1 unit = 1 meter)
    CAR_MAX_KMH = 72.0,           -- Top speed in KM/H (heavy, readable at 8 FPS)
    CAR_MAX_REV_KMH = 18.0,       -- Reverse speed cap in KM/H
    CAR_ACCEL = 3.4,              -- m/s^2 (~6s 0-60 KM/H)
    CAR_BRAKE = 9.5,              -- m/s^2 braking deceleration
    CAR_REV_ACCEL = 2.6,          -- m/s^2 reverse acceleration
    CAR_DRAG = 0.55,              -- Rolling/aero drag
    CAR_TURN_RATE = 1.55,         -- Radians/sec max yaw rate at cruise speed
    CAR_MAX_STEER_VIS = 0.52,     -- Max front wheel visual turn angle (rad)
    CAR_WHEEL_RADIUS = 0.36,      -- Meters

    -- On-Foot Character Physics
    FOOT_WALK_SPEED = 4.2,        -- m/s (~15 KM/H brisk jog for large map)
    FOOT_TURN_RATE = 2.6,         -- Radians/sec
    CAR_ENTER_DIST = 5.2,         -- Max distance (meters) to re-enter parked Oceanic

    -- Camera Follow Lag (Delayed cinematic turn)
    CAM_DIST_CAR = 8.4,
    CAM_HEIGHT_CAR = 3.1,
    CAM_PITCH_CAR = 0.16,
    CAM_DIST_FOOT = 4.8,
    CAM_HEIGHT_FOOT = 2.2,
    CAM_PITCH_FOOT = 0.14,
    CAM_FOLLOW_LAG = 2.8,         -- Smooth delayed camera follow speed
    CAM_FREELOOK_RETURN = 2.2,    -- Speed camera glides back when driving again
}

return Config
