# 🥊 Bloody Brawler

A physics-based 2D ragdoll fighting game built with **Godot 4.6**. Two ragdoll fighters battle it out with weapon swings, power-ups, stamina management, and cinematic knockouts — all in a best-of-3 round format.

> **Platforms:** PC (keyboard/mouse) · Mobile (touch joysticks, landscape)

---

## 🎮 Gameplay

Two ragdoll fighters face off in a 2D arena. Movement and attacks are physics-driven — every swing has real momentum, and hits send body parts flying with blood effects and damage numbers.

### Core Mechanics

| Feature | Details |
|---------|---------|
| **Combat** | Dual-weapon ragdoll physics — swing arms with joystick drag/flick |
| **Health** | 500 HP per fighter, visible health bars |
| **Stamina** | 1000 max, attacks cost 15 each, regenerates at 150/s after 0.5s delay |
| **Power-Ups** | 🟢 Health Boost (+100 HP) · 🔵 Speed Boost (2× for 5s) — spawn every 5–10s |
| **Rounds** | Best of 3 — first to win 2 rounds wins the match |
| **Timer** | 60-second countdown per round |
| **Sudden Death** | Equal HP at timeout → both set to 1 HP, first hit wins |
| **Knockout FX** | Slow-motion (0.2×), camera zoom, screen shake on finishing blow |

---

## 📸 Screenshots

<!-- 
HOW TO ADD SCREENSHOTS:
1. Run the game in Godot (F5)
2. Press Print Screen or use Godot's screenshot tool
3. Save images to the screenshots/ folder
4. Update the paths below
-->

| Combat | Knockout |
|--------|----------|
| ![Combat](screenshots/combat.png) | ![Knockout](screenshots/knockout.png) |

| Power-Up | Sudden Death |
|----------|--------------|
| ![Power-Up](screenshots/powerup.png) | ![Sudden Death](screenshots/sudden_death.png) |

---

## 🛠️ Tech Stack

- **Engine:** Godot 4.6 (GL Compatibility renderer)
- **Language:** GDScript
- **Physics:** Ragdoll system with PinJoint2D, RigidBody2D
- **Architecture:** Fully code-driven (no editor scenes except main.tscn)

---

## 📁 Project Structure

```
bloddy-brawler/
├── main.tscn                    # Main scene (GameManager root)
├── project.godot                # Godot project config
├── scripts/
│   ├── game_manager.gd          # Game loop, HUD, rounds, camera, input
│   ├── fighter.gd               # Ragdoll fighter (health, stamina, combat)
│   ├── effects_manager.gd       # Blood, shake, flash, damage numbers
│   ├── virtual_joystick.gd      # Touch/mouse joystick (mobile + PC)
│   ├── power_up.gd              # Collectible power-ups (health/speed)
│   └── power_up_spawner.gd      # Timer-based power-up spawning
├── assets/
│   ├── audio/
│   ├── particles/
│   └── sprites/
└── screenshots/                 # Game screenshots for README
```

---

## 🚀 How to Run

1. Install [Godot 4.6](https://godotengine.org/download/)
2. Clone this repository:
   ```bash
   git clone https://github.com/tk25csb0b11-rgb/bloddy-bastards.git
   ```
3. Open Godot → **Import** → select `project.godot`
4. Press **F5** to play

---

## 🎯 Controls

### PC (Keyboard/Mouse)
| Action | Control |
|--------|---------|
| Move | Left joystick (click + drag) |
| Attack | Right joystick (drag to swing, flick for power hit) |

### Mobile (Touch)
| Action | Control |
|--------|---------|
| Move | Left on-screen joystick |
| Attack | Right on-screen joystick |

---

## ✨ Features Breakdown

### Round System
- Best of 3 rounds with animated "ROUND X" → "FIGHT!" announcements
- 60-second countdown timer (flashes red at ≤10s)
- Round indicator dots track wins for each player
- Full fighter reset between rounds (HP, stamina, position, physics)

### Cinematic Knockout
- 0.2× slow-motion on finishing blow
- Camera zooms to 2.2× on impact point
- Heavy screen shake (intensity 25)
- Smooth tween restoration of time and zoom

### Sudden Death
- Triggers when both fighters have equal HP at timeout
- Both fighters set to 1 HP
- Red screen overlay for tension
- First hit wins the round

### Power-Up System
- Random spawning every 5–10 seconds
- Only 1 power-up active at a time
- Auto-despawns after 8 seconds if uncollected
- Health Boost: +100 HP (green, white + icon)
- Speed Boost: 2× movement for 5 seconds (blue, ⚡ icon)

### Stamina System
- 1000 max stamina, 15 cost per attack
- Regenerates at 150/sec after 0.5s post-attack delay
- Bar flashes red when below 200
- Attacks blocked when stamina < 15

---

## 👥 Team

> Add your team members here

---

## 📄 License

This project is for educational purposes.
