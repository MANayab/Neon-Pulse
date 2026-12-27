# 🌃 NEON PULSE: Skyline Rush

> Run the rooftops. Ride the beat. Light up the city.

A vertical 3D rhythm-parkour runner for Android. Every wall-run, rail-grind, and hover-boot boost
snaps to the beat of an electronic soundtrack, while a rainy neon Hyderabad skyline pulses with the music.

![Godot 4](https://img.shields.io/badge/Godot-4.4.1-478CBF?logo=godotengine&logoColor=white)
![Platform](https://img.shields.io/badge/Platform-Android-3DDC84?logo=android&logoColor=white)
![Build](https://img.shields.io/github/actions/workflow/status/MANayab/Neon-Pulse/android.yml?label=APK%20Build)
![License](https://img.shields.io/badge/License-MIT-FF2BD6)

## 📥 Download
Grab the latest `.apk` from the [Releases](https://github.com/MANayab/Neon-Pulse/releases) page and install it on your Android phone.

## 🎮 Planned features
- **3 Tracks**: Charminar Nights (110 BPM), Hi-Tech Drift (128 BPM), Neon Monsoon (140 BPM)
- **Rhythm Parkour**: Jump, slide, dash, wall-run, and rail-grind on the beat
- **Judgements**: PERFECT / GREAT / GOOD timing with combo multipliers up to x4
- **Procedural Everything**: Graphics, music, and SFX are generated in code with zero external assets
- **Mobile-First**: Portrait two-thumb controls, 60 FPS target, under 80 MB

**In v0.7:** the visual polish pass, full settings and sound effects, three tracks, a tutorial, menus, results and saving, plus wall-runs, DASH, TAP/GRAB and beat orbs, plus one 110 BPM track, jump, slide, lanes, rail-grinds, COMBO BOOST pads and synth music (no SFX yet).

**Controls:** swipe or use the stick to change lanes; JUMP and SLIDE on the beat. To grind, be in the rail’s lane and jump. Run over a gold pad for a x2 boost.

## Release signing (optional)

Add repository secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`. Without them the APK is debug-signed. Never commit the keystore.
