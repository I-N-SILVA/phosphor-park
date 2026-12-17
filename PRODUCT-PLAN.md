# Phosphor Park · WallpaperMachine fork product plan

17 December 2026 · Product strategy and implementation roadmap

## Product decision

Build a native live-wallpaper app for Apple silicon Macs with original ’90s-inspired artwork and dependable everyday playback. **The reason to install is the art. The reason to leave it enabled is that it behaves predictably when the Mac sleeps, undocks, or goes on battery.** Keep WallpaperMachine’s renderer and mature display-management code as the foundation. Focus the fork on a better default experience, a distinctive collection, and recovery that we can verify on real hardware.

Phosphor Park is a working name. Before investing in identity assets, check relevant trademarks, the Mac App Store, domains, and social handles. Features, timelines, and thresholds in this plan are proposals. Competitor baselines still need to be measured on hardware.

## Who it serves

Start with Apple silicon Mac owners who personalize their desktop and use a laptop with an external display. Focus first on designers, developers, and desktop-setup enthusiasts who want a cohesive look and expect it to survive a normal workday. Steam Workshop owners are an important second segment. Someone with neither Steam nor a wallpaper collection should get the full first-run experience.

**Positioning.** Original live wallpapers for Mac, with a look for every screen and clear controls for when they move.

**First-run promise.** Pick a look, see it on your Mac, and apply it in under a minute without signing in.

**Reason to keep it.** The same setup comes back when you reconnect your monitor. You can understand why playback paused and undo a change in one click.

## Competitive position

| Benchmark | What it already delivers | How Phosphor Park earns a switch |
| --- | --- | --- |
| WallpaperMachine | Scene, video, and web playback, Workshop, saved display layouts, automatic layout apply on docking, rollback logic, power policies, and signed updates. | Put three original coordinated looks and their previews on the first screen. Add saved visual and power choices per look, visible recovery, and one-step Undo after a successful apply. Reuse upstream layout and rollback logic. |
| Wallper | Curated video library, desktop and Lock Screen playback, per-display control, and automatic resource management. | Prove that assigning and restoring a complete multi-display setup takes less effort. Compare the experience on the same hardware and content where possible. |
| Vivid Walls | Native Wallpaper Engine scene playback, other local formats, and a Windows library-transfer companion. | Make the support status and fallback behavior visible before applying a scene. Make the included collection good enough to use every day by itself. |
| RetroMac | Retro themes and CRT, VHS, and LCD effects for macOS. | Give desktop artwork its own original characters and story. Let people try the entire visual experience from the wallpaper preview. |

[WallpaperMachine feature guide](https://github.com/MMFoundation/WallpaperMachine#readme) · [Upstream display layouts](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/features/display-layouts.md) · [Wallper](https://www.wallper.app/) · [Vivid Walls](https://vividwalls.app/) · [RetroMac](https://myretromac.app/)

## Brand concept

**Phosphor Park** feels like a late-’90s CD-ROM about a tiny world inside your monitor. The reference to Hermes Agent is about giving an app a character people remember after one glance. The character here is **Pip**, a phosphor moth with a triangular silhouette, two square amber eyes, and a stepped wing edge. In the full-color icon it sits inside a rounded, ink-blue CRT frame with a soft mint glow. The menu-bar version is just the wing silhouette. Test recognition at 16 px in light and dark appearance, and test unaided recall the next day against a plain monitor icon.

Use deep ink `#121820`, warm plastic `#E6DCC8`, phosphor mint `#7DE6BD`, and amber `#F1A858`. Use native Mac system type for controls, with a compact mono face for playback status. Keep scan lines and dithering inside the artwork and icon. The library is a calm native window with a display preview, a small set of choices, and a prominent Apply button. Pip appears in the welcome scene and on the icon. Operational messages stay literal, such as “Paused on battery” and “External display disconnected.”

The first collection, **After Hours**, contains three original loops with matching stills and landscape and portrait compositions. **Rain Terminal** is a rain-streaked station sign. **Sleep Mode** is a low-motion server room. **Last Train** is a passing row of lit windows. Treat each look as one piece of art with a moving and still version. Place motion behind quiet areas of the composition so it can sit under desktop icons for hours. Audio starts muted. Commission or create art with documented distribution rights. Use the same illustration language for the icon, collection thumbnails, and launch video.

## The first experience

1. The app opens to the display preview, preselected to the current screen. Three bundled looks are available immediately, with a clear **Import Video** action.
2. The user previews a look and sees what will play on each connected display. They can choose a different crop or retain the current assignment on a screen. The **On Battery** control in the same view lets them preview the matching still.
3. **Apply** commits the validated setup and offers **Undo**. A failed apply retains the prior setup and identifies the affected screen. A disconnected display’s preference is remembered and restored when it can be matched safely.
4. The menu bar shows whether the current wallpaper is playing, paused by a power policy, or displaying a still after an error. Pause and resume are available there. A user can return to a saved setup from the same menu.

**Signature experience.** A look sets the moving artwork, matching still, and crop for each screen. The user can save it as their work setup and preview exactly what happens when power or displays change. Upstream layouts already save wallpaper assignments and can apply them on docking. They use the destination’s existing wallpaper options and preserve current playback state. Extend the existing layout flow to save the visual choices with the design, with an optional policy override that respects system power and thermal limits. Offer one-step Undo after a successful apply. Prove that the bundled still looks intentional and returns to the right animation when conditions allow. [Upstream layout behavior](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/features/display-layouts.md)

## Scope and engineering sequence

| Phase | Deliverable | Exit condition |
| --- | --- | --- |
| Week 1 · Baseline | Fork the supplied repo, preserve Git history, add an `upstream` remote, and pin a known revision. Build and run upstream tests. Record clean install, first apply, sleep/wake, hot-plug, and paused-power behavior. Interview six target users and observe their current setup. | Reproducible build and recorded hardware baseline. Choose the first two measurable problems to fix. |
| Weeks 2–3 · Reliability | Reuse the SwiftUI/AppKit shell and existing Rust/Metal renderer. Extend upstream display transfer, preflight, and recovery where the baseline shows gaps. Cover physical docking, lid-closed displays, mirrored screens, and sleep/wake before changing renderer internals. Add a recoverable setup snapshot for user-facing Undo and test preference migration. | Simulated and real display failures keep a usable desktop. Upgrade and restart preserve assignments. |
| Weeks 4–5 · Product alpha | Ship a redesigned library, display preview, setup switcher, manual pause, Undo, local MP4/MOV import, and the three original looks. Preserve upstream paths for existing formats and Workshop access while validating any inherited feature that remains visible. | A first-time user can finish the Steam-free path and restore the previous setup without help. |
| Weeks 6–8 · Beta and release | Recruit 20–30 target testers across MacBook-only and docked setups. Exercise Steam failures separately. Sign, notarize, and validate clean install plus upgrade. Publish a tested compatibility matrix and a short demo. | Reliability gates pass and testers demonstrate repeat use. Treat timeline as a one-builder estimate and keep public beta gated by signing and test results. |

**Repository and release work.** Use original icons, app name, bundle IDs, preferences domain, data directory, login-item identity, update signing keys, and update feed. Preserve attribution and vendor notices, disable inherited upstream telemetry in the fork, and audit service integrations for the new identity. Offer explicit import where practical so both apps can coexist. Keep upstream merges and shared fixes small and review upstream releases regularly. WallpaperMachine documents its source as GPL-3.0-only. Publish matching corresponding source, build scripts, and notices alongside each distributed binary. Workshop art and proprietary scene resources have separate rights. Keep Workshop downloads tied to the upstream ownership flow and use original or cleared artwork in bundled content and marketing. [Upstream licensing](https://github.com/MMFoundation/WallpaperMachine/blob/main/LICENSING.md) · [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)

**Compatibility.** Begin with the upstream Apple silicon and macOS 15+ floor. Verify the current supported macOS builds with actual hardware. Treat animated Lock Screen playback as optional and separately gated because upstream documents private APIs and OS-dependent behavior. Keep a known-good still for missing media, unsupported scenes, or failed rendering. `Preview → Apply → Confirm → Recover` should have one clear outcome even across sleep, disconnection, a render failure, or restarting midway. Put a scene editor, public marketplace, cloud sync, and expansion to Intel after evidence of repeat use. [Upstream architecture](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/architecture.md) · [Lock Screen caveats](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/features/lock-screen.md)

## Release gates and proof of improvement

These are initial targets. Run the comparison from the same Mac, OS, display configuration, power mode, and fixture. Record tooling, build versions, sample sizes, and limitations.

| Measure | Target and method |
| --- | --- |
| First apply | 8 of 10 new testers apply a bundled look unaided within 60 seconds of first opening the app. Compare with the pinned upstream build and Wallper, using each product’s equivalent first-run path. |
| Display recovery | Correct assignment and pause state within five seconds of stable display availability in at least 99 of 100 scripted/lab sleep, wake, and docking cycles across the supported matrix. Zero persistent black desktops. Check wrong-screen assignments separately. |
| Fault recovery | Zero lost setups in repeated tests for corrupt media, an offline Workshop request, disk full, a disconnected library drive, and a quit during apply. Each path either keeps the prior setup or shows the selected still with a useful reason. |
| Power and heat | Establish an upstream baseline with the same clips, resolutions, and target frame rate. Public hold for more than 10% regression in median measured power draw on any reference setup, after accounting for run-to-run variance. Validate that disabled animation stays stopped in Low Power Mode and while the display sleeps. |
| Repeat use | At least half of activated beta testers report the app still enabled on day 14. Gather whether they intentionally change setups, rely on automatic restore, or mainly keep one look. Report the raw counts. |

Use the upstream synthetic test suite for assignment, transfer, and scheduling cases. Add physical checks on an M1-class laptop and a newer Apple silicon Mac across the minimum and current supported macOS, using an internal display, a 4K USB-C screen, and a docked mixed-DPI setup with a portrait display. Include closed lid, mirroring, fullscreen or Space changes, and a user-initiated change during reconnect. Test local MP4/MOV, one WebM, and representative Workshop video, scene, and web samples separately. Use an offline run for bundled playback and an interrupted download run for Workshop. [Upstream testing guide](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/testing/README.md) · [Display caveats and test coverage](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/features/display-layouts.md)

## Launch and business model

Release a free signed DMG with the three bundled looks, a tagged source release, and a compatibility guide. Lead with a 20-second demo showing first apply, two displays, then a dock reconnect that restores the right setup. Recruit from Mac app and desktop-setup communities and ask testers for display, OS, and power configuration. Report real compatibility data beside the download. After retention is visible, test demand for separately licensed art packs at **$5–$9 per pack**. The built-in collection should be sufficient to demonstrate value. Price is a hypothesis for a small test.

## First implementation queue

Use upstream `v1.22.0` as the proposed starting revision. The upstream build guide calls for Apple silicon, Xcode 26 with the Metal toolchain, and the documented renderer dependencies. Once those are installed, run `python3 scripts/build.py --configuration Release` and `python3 scripts/test.py` before making the first product change. [WallpaperMachine v1.22.0](https://github.com/MMFoundation/WallpaperMachine/releases/tag/v1.22.0) · [Build guide](https://github.com/MMFoundation/WallpaperMachine/blob/main/docs/build.md)

| Order | Work item | Acceptance check |
| --- | --- | --- |
| 1 | Fork `MMFoundation/WallpaperMachine`, set `upstream`, and pin the baseline revision. | Clean build and upstream tests run from documented commands. Record the OS, hardware, revision, and any pre-existing failures. |
| 2 | Record the baseline on physical hardware. | Capture first-apply time, docking/wake outcomes, and power draw for the same video and still fixtures. Write down what failed before proposing a fix. |
| 3 | Prototype the library, display preview, power-state preview, and apply/undo flow. | Six target users can tell which screen will change and what will happen on battery without coaching. |
| 4 | Produce the icon silhouette, one original loop, and its matching still. | Verify recognition in a crowded Dock at small sizes. Test whether the look works on a laptop, landscape external screen, and portrait display. |
| 5 | Connect the first-run prototype to the upstream apply path. | The app applies the bundled look offline, survives restart, and restores the previous setup on Undo. |
| 6 | Complete the remaining looks, physical recovery matrix, and release packaging. | Resolve any failures of the launch gates. Verify clean install, side-by-side operation with upstream, update, and source linkage from a tagged release. |

If people like the art but abandon the app once motion or battery behavior intrudes, polish the still-to-motion transitions and defaults before producing more content. If the physical baseline already passes the recovery targets, keep upstream behavior and invest in clearer controls and coverage for verified gaps. If beta testers keep it installed but rarely choose or save setups, simplify the switcher before extending it.
