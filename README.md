<img width="1584" height="2340" alt="Welcome to the Vice İnk" src="https://github.com/user-attachments/assets/23ee3f63-a710-4b1d-b14f-47d5b8d3c153" />
# 🌴 Vice Ink: Oceanic 3D (`viceink.koplugin`)

![Platform](https://img.shields.io/badge/Platform-KOReader-black)
![Device](https://img.shields.io/badge/Kindle-Paperwhite%2011%2B%20%7C%20E--Ink-lightgrey)
![FPS](https://img.shields.io/badge/E--Ink%20Lock-8%20FPS-white)
![Language](https://img.shields.io/badge/Engine-Pure%20LuaJIT%203D-blue)

A GTA Vice City–inspired 3D driving and on-foot exploration plugin for **KOReader**, built from scratch in pure LuaJIT and **hard-locked at 8 FPS** for **Kindle Paperwhite 11+ (Carta 1200 E-Ink)** and other KOReader-supported devices.

No external 3D models, textures, or heavy libraries are required—the entire 3D world, vehicle, HUD, and **4×4 Ordered Bayer Dithering** E-Ink output are generated procedurally on the fly (~31 KB total).

---

## ✨ Features

- **8 FPS E-Ink Lock & 32Hz Physics:** Locks screen refreshes at a stable 8 FPS for Carta 1200 E-Ink panels while running 32Hz sub-stepped physics underneath for smooth, predictable handling.
- **Auto-Landscape & Multi-Device Scaling:** Automatically switches the device into Landscape mode on launch and restores your previous screen orientation on `QUIT`. Dynamically adapts internal 3D resolution, FOV, frustum culling, and HUD/touch hitboxes to fit Kindle Paperwhite 11/12, Kindle Scribe, Kindle Basic, Kobo, Boox, and Android screens without stretching or overlap.
- **1957 Oceanic 3D Model:** Light-gray body, pure white roof, slightly black side spear trim, canted rear tailfins, white front headlights, rear lights that stay white normally and turn hollow dark black when braking, plus 4 rotating and steering 3D whitewall wheels (`72 KM/H` top speed, `18 KM/H` reverse cap).
- **On-Foot Mode & ASCII Tommy Vercetti:** Exit the car anywhere to explore on foot as an animated, Z-buffered **ASCII Tommy Vercetti** sprite (facing the camera when you orbit around), track your parked Oceanic on the circular Vice City radar, and get back in when nearby.
- **Vice City Sunset Atmosphere (`main.lua`):** Tropical B&W turquoise-shaded ocean and Biscayne Bay water, a world-fixed GTA Vice City sunset sun on the horizon, subtle light-gray sunset sky streaks, and 5 sparse world-fixed clouds that never follow the car or camera.
- **1200m × 1200m Map & Aggressive Culling:** Explore Ocean Drive, Art Deco hotels, palm-lined boulevards, Ocean Beach, the drivable/walkable Ocean Pier, Central Fountain Park, Vice Gas Station, Downtown skyline, arched Causeway Bridge, Starfish Island, and Marina yachts. Two-level spatial chunk, frustum, and behind-camera culling skips off-screen geometry automatically.
- **Single-Touch Controls (No Multi-Touch Required):** Designed specifically for E-Ink touchscreens with an all-in-one analog stick and seamless free-look camera switching.

---

## 📦 Installation

1. Download the latest `viceink.koplugin` folder (or unzip `viceink.koplugin-v5.zip`).
2. Copy the `viceink.koplugin` folder into your device's KOReader plugins directory:
   ```text
   /mnt/us/koreader/plugins/viceink.koplugin/
