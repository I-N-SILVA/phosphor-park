# Phosphor Park alpha

The fork starts from WallpaperMachine `v1.22.0` at `6ef2135edd2e1ce457819d794b5d1bc2817488d3`. Phosphor Park uses the upstream renderer and the same project format for its three bundled looks. Apple silicon and macOS 15 are the deployment targets. The dylibs in a packaged build can raise its actual minimum OS, so use the signed build’s verified minimum when publishing compatibility.

## Local build and artwork

Install full Xcode with the Metal toolchain and the packages in the [upstream build guide](build.md). Use Python 3.11 or newer. Run `./script/build_and_run.sh --verify` or choose **Run** in Codex. If `python3` resolves to Apple’s older Python, set `PHOSPHOR_PARK_PYTHON` to another executable. The alpha has a separate bundle identifier, support directory, URL scheme, and sign-in storage. It ships without an active updater or telemetry service.

Regenerate the original collection with `python3 Artwork/render_after_hours.py` using Pillow and FFmpeg. Regenerate the PNGs from the editable `App/Resources/PhosphorPark.icon` layers with `python3 scripts/render_phosphor_icons.py` and ImageMagick. The [artwork reel](media/after-hours-preview.mp4) shows the three looks.

## Smoke test

1. Start with an empty Phosphor Park library. Preview each After Hours look in motion and as a still. Apply a look and undo it, first with an empty display and then with a display that has another wallpaper. Change the wallpaper again and verify a stale Undo leaves the newer assignment alone.
2. Apply a different look to each connected screen, then choose **Save display setup**. Enable automatic apply for that layout in Display settings. Undock, reconnect, and verify both assignments. Repeat with lid closed, mirroring enabled, a portrait display, and a display removed while Undo is available.
3. Choose **Pause motion on battery**. Disconnect and reconnect power, then exercise sleep, wake, Low Power Mode, and a fullscreen app. The shelf still is the poster preview. The desktop uses the upstream pause policy.
4. Import a local MP4 and MOV. Confirm bundled playback still works without networking. Exercise Workshop with a Steam account that owns Wallpaper Engine and verify recovery from an interrupted download.

## Validation before public release

| Gate | Evidence |
| --- | --- |
| First wallpaper | At least 8 of 10 unaided testers apply a look within 60 seconds. Record where the others stop. |
| Display recovery | Report 100 sleep, wake, and docking cycles across the hardware matrix in the product plan, with assigned display, recovery time, and any visible blank state. |
| Data recovery | Check missing files, disk full, a quit during apply, coexistence with upstream, and a signed upgrade. |
| Power | Compare the same wallpaper, duration, refresh rate, and power policy on the same Mac. Record elapsed time and median power for each build. |
| Beta | Record whether consenting testers keep the app enabled after 14 days and why. |

The local reference Mac is an M4 MacBook Air with macOS 27.2 and an internal 2560 × 1664 display. External-display reliability and comparative battery performance require the physical tests above.

## Packaging and source

The [hosted alpha workflow](https://github.com/I-N-SILVA/phosphor-park/actions/workflows/phosphor-park-alpha.yml) builds the app, checks the collection and display transfer, and packages an ad hoc artifact. For distribution, build Release and run `python3 scripts/package.py --configuration Release --require-deployment-target --require-notices --sign-identity "$PHOSPHOR_PARK_DEVELOPER_ID" --notarize "$PHOSPHOR_PARK_NOTARY_PROFILE"` with the fork’s credentials. Validate the package on a clean supported Mac before releasing. Distribute the matching tagged source with the DMG and preserve the bundled notices. [Source and licensing](../LICENSING.md)
