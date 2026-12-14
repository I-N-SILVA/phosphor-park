import CoreImage
import Foundation
import IOSurface
import QuartzCore

/// Wallpaper Engine's per-wallpaper options as a renderer the app drives itself takes them: the
/// colour adjustments, the image filter (a colour lookup table), the horizontal flip, the
/// mouse-parallax switch and the playback rate. Values are as saved: the colour sliders 0...100
/// around 50, the filter strength 0...100 and the playback rate 10...200 percent
/// (`wallpaper64.exe` `sub_140104B60`). `identity` changes nothing.
struct WallpaperEngineOptions: Codable, Equatable, Sendable {
  var colorEnabled = false
  var brightness: Double = 50
  var contrast: Double = 50
  var saturation: Double = 50
  var hueShift: Double = 50
  /// A file stem under the shared assets' `materials/lut`; empty for none.
  var imageFilter = ""
  var filterStrength: Double = 100
  var flipHorizontal = false
  var mouseParallax = true
  var playbackRate: Double = 100

  static let identity = WallpaperEngineOptions()

  /// The colour adjustments leave the picture as it is: switched off, or every slider at 50.
  var isColorIdentity: Bool {
    !colorEnabled || [brightness, contrast, saturation, hueShift].allSatisfy { $0 == 50 }
  }

  /// No image filter is drawn: none chosen, or its strength is 0.
  var isFilterIdentity: Bool { imageFilter.isEmpty || filterStrength <= 0 }
}

/// WebKit and its held pictures share the compositor's colour controls. Both the desktop
/// window and the screen saver's remote layer tree need filters that run out of process.
struct WebWallpaperColors: Equatable, Sendable {
  static let identity = WebWallpaperColors(nil)
  private var params = SIMD4<Float>(1, 1, 1, 0)

  init(_ options: WallpaperEngineOptions?) {
    guard let options, !options.isColorIdentity, Self.supported else { return }
    params = VideoColorPipeline.colorParams(options)
  }

  /// The compositor adds brightness after applying contrast about mid-grey. These two
  /// coefficients give `brightness² * ((rgb - 0.5) * √contrast + 0.5)` instead.
  private var contrast: Float { params.x * params.y }
  private var brightness: Float { (params.x - 1) / 2 }
  private var angle: Float { params.w * 2 * .pi }

  @MainActor
  func apply(to layer: CALayer?) {
    guard let layer else { return }
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    defer { CATransaction.commit() }
    guard self != .identity else { layer.filters = nil; return }
    layer.filters = [
      contrast == 1 ? nil : Self.filter("colorContrast", contrast),
      brightness == 0 ? nil : Self.filter("colorBrightness", brightness),
      params.z == 1 ? nil : Self.filter("colorSaturate", params.z),
      params.w == 0 ? nil : Self.filter("colorHueRotate", angle, key: "inputAngle"),
    ].compactMap { $0 }
  }

  /// Never install just one half of the gain/offset pair or colour a poster but not the page.
  /// Core Image filters require an in-process tree, so are not a fallback for a remote context.
  private static let supported: Bool = {
    let available = filter("colorContrast", 1) != nil && filter("colorBrightness", 0) != nil
      && filter("colorSaturate", 1) != nil && filter("colorHueRotate", 0, key: "inputAngle") != nil
    if !available { NSLog("Web wallpaper colour filters are unavailable on this macOS version.") }
    return available
  }()

  private static func filter(_ type: String, _ value: Float, key: String = "inputAmount") -> NSObject? {
    let selector = NSSelectorFromString("filterWithType:")
    guard let factory = NSClassFromString("CAFilter") as? NSObject.Type, factory.responds(to: selector),
      let filter = factory.perform(selector, with: type)?.takeUnretainedValue() as? NSObject,
      filter.responds(to: NSSelectorFromString("inputKeys")),
      let keys = filter.value(forKey: "inputKeys") as? [String], keys.contains(key)
    else { return nil }
    filter.setValue(value, forKey: key)
    if keys.contains("inputHSVSpace") { filter.setValue(true, forKey: "inputHSVSpace") }
    return filter
  }

  /// WebKit snapshots omit the layer filters. Apply the same controls to the unmodified
  /// pixels only when a poster is requested, never on the page's frame clock.
  private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
  private static let context = CIContext(options: [.workingColorSpace: sRGB, .cacheIntermediates: false])

  private func adjusted(_ input: CIImage) -> CIImage {
    let image = input.applyingFilter("CIColorControls", parameters: [
      kCIInputContrastKey: contrast, kCIInputBrightnessKey: brightness, kCIInputSaturationKey: params.z,
    ])
    guard params.w != 0 else { return image }
    let hue = CIVector(x: 1, y: 1, z: 1, w: CGFloat(params.w))
    return VideoColorPipeline.colorKernel?.apply(extent: image.extent, arguments: [image, hue])
      ?? image.applyingFilter("CIHueAdjust", parameters: [kCIInputAngleKey: angle])
  }

  func rendered(_ image: CGImage) -> CGImage {
    guard self != .identity else { return image }
    let output = adjusted(CIImage(cgImage: image))
    return Self.context.createCGImage(output, from: output.extent, format: .RGBA8, colorSpace: Self.sRGB) ?? image
  }

  func rendered(_ frame: IOSurface) -> IOSurface {
    guard self != .identity, let output = IOSurface(properties: [
      .width: frame.width, .height: frame.height, .bytesPerElement: frame.bytesPerElement,
      .pixelFormat: frame.pixelFormat,
    ]) else { return frame }
    let image = adjusted(CIImage(ioSurface: frame, options: [.colorSpace: Self.sRGB]))
    Self.context.render(image, to: output, bounds: image.extent, colorSpace: Self.sRGB)
    return output
  }
}

/// The scene quality settings as the renderer takes them (`owe_scene_quality`): an MSAA sample
/// count of 0, 2, 4 or 8, shadow and volumetric levels 0 (off) to 4 (ultra), reflections, and the
/// post-processing level (0 disabled, 2 enabled, 4 ultra, 5 Display HDR).
struct SceneQualitySettings: Codable, Equatable, Sendable {
  var msaa: Int32 = 0
  var shadows: Int32 = 2
  var volumetrics: Int32 = 2
  var reflection = true
  var postProcessing: Int32 = 2

  /// Wallpaper Engine's first-run "medium" preset.
  static let wallpaperEngineDefault = SceneQualitySettings()
}
