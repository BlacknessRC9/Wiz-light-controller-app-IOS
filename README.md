# WiZ Sync Controller for iOS v1.3.0

Native SwiftUI iOS controller for **WiZ RGBIC LED strips** (10m & 2x5m) and **WiZ Colour Bulbs** over local UDP port `38899`.

## What's New in v1.3.0
- **Complete Audio Silence Blackout:** New **Turn Segments Completely Off in Silence** toggle in **Audio Sync** snaps quiet passages and unlit VU meter bars to pure `[0, 0, 0]` black instead of leaving a dim glow.
- **Individual LED Section Turn-Off & Lock-Off:** Select any individual LED zones (1–12) in **Color & LED** or a light's customizer sheet and tap **Turn Off Selected** (sets them to `[0, 0, 0]`) or **Keep Off (Audio/Anim)** to keep specific sections turned off even while gradients or Audio Sync are running.
- **Background Gradients When App Is Closed / Screen Locked:**
  1. **Silent Background Keep-Alive (`UIBackgroundModes: audio`):** Enabled by default in **Color & LED → Gradient Motion**—uses an inaudible `.mixWithOthers` audio loop so animated gradients keep running when you switch apps or lock your iPhone without interrupting Spotify or YouTube.
  2. **ReplayKit Broadcast Gradient Modes:** Switch **Broadcast Mode** in **Audio Sync** to **Audio + Gradient on Silence** or **Background Gradient Only** so your ReplayKit broadcast extension keeps animating gradients in the background even when audio pauses.
