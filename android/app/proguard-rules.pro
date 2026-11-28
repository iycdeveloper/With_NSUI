# androidx.window's extensions/sidecar classes are optional, reflectively-used
# APIs that don't ship on most devices; androidx.window itself handles their
# absence gracefully at runtime, so R8 only needs to stop warning about them.
-dontwarn androidx.window.extensions.WindowExtensions
-dontwarn androidx.window.extensions.WindowExtensionsProvider
-dontwarn androidx.window.extensions.area.ExtensionWindowAreaPresentation
-dontwarn androidx.window.extensions.layout.DisplayFeature
-dontwarn androidx.window.extensions.layout.FoldingFeature
-dontwarn androidx.window.extensions.layout.WindowLayoutComponent
-dontwarn androidx.window.extensions.layout.WindowLayoutInfo
-dontwarn androidx.window.sidecar.SidecarDeviceState
-dontwarn androidx.window.sidecar.SidecarDisplayFeature
-dontwarn androidx.window.sidecar.SidecarInterface$SidecarCallback
-dontwarn androidx.window.sidecar.SidecarInterface
-dontwarn androidx.window.sidecar.SidecarProvider
-dontwarn androidx.window.sidecar.SidecarWindowLayoutInfo

# camera_android_camerax ships no consumer ProGuard rules of its own and
# bridges CameraX via Pigeon's reflection-based ProxyApi pattern. Without
# these keep rules, R8 strips/renames the classes it looks up by reflection
# in a release build, which breaks the native "ProcessCameraProvider.isBound"
# channel used by the Nomination selfie-video recorder — it works in debug
# (unminified) but is non-functional in the Play Store build.
-keep class io.flutter.plugins.camerax.** { *; }
-dontwarn io.flutter.plugins.camerax.**
-keep class androidx.camera.** { *; }
-dontwarn androidx.camera.**
