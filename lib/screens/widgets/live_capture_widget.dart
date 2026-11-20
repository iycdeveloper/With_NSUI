import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

/// Captures a live selfie photo and a short front-camera video clip in one
/// continuous flow, from a single [CameraController] session, and returns
/// both files via [callback].
///
/// Replaces the previous two-step experience (a system-camera photo picker,
/// then a separate in-app video recorder) with one seamless screen: take the
/// photo first, then immediately record the clip, without leaving the page.
class LiveCaptureWidget extends StatefulWidget {
  final void Function(File photo, File video) callback;

  /// Maximum clip length before it auto-stops. The user may also stop early
  /// by tapping the record button. Defaults to 10 seconds.
  final int recordSeconds;

  /// Prefer the selfie/front camera (falls back to any camera if absent).
  final bool forceFrontCamera;

  const LiveCaptureWidget({
    Key? key,
    required this.callback,
    this.recordSeconds = 10,
    this.forceFrontCamera = true,
  }) : super(key: key);

  @override
  State<LiveCaptureWidget> createState() => _LiveCaptureWidgetState();
}

enum _CaptureStatus {
  initializing,
  readyForPhoto,
  takingPhoto,
  readyForVideo,
  recording,
  saving,
  permissionDenied,
  error,
}

class _LiveCaptureWidgetState extends State<LiveCaptureWidget>
    with WidgetsBindingObserver {
  CameraController? _controller;
  List<CameraDescription> _cameras = [];
  CameraDescription? _selectedCamera;

  _CaptureStatus _status = _CaptureStatus.initializing;
  String? _errorMessage;
  int _remaining = 0;
  Timer? _countdownTimer;
  bool _isReturning = false;
  File? _capturedPhoto;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep the top status bar; hide the rest for a focused capture screen.
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual,
        overlays: [SystemUiOverlay.top]);
    _bootstrap();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _countdownTimer?.cancel();
    _controller?.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;

    if (state == AppLifecycleState.inactive) {
      // Release the camera when backgrounded so it can be re-acquired cleanly.
      _countdownTimer?.cancel();
      controller.dispose();
      _set(() => _status = _CaptureStatus.initializing);
    } else if (state == AppLifecycleState.resumed) {
      _initController();
    }
  }

  Future<void> _bootstrap() async {
    // Camera + microphone are both required for the video half of this flow.
    final statuses =
        await [Permission.camera, Permission.microphone].request();
    final granted = (statuses[Permission.camera]?.isGranted ?? false) &&
        (statuses[Permission.microphone]?.isGranted ?? false);
    if (!granted) {
      _set(() => _status = _CaptureStatus.permissionDenied);
      return;
    }
    await _initController();
  }

  Future<void> _initController() async {
    _set(() {
      _status = _CaptureStatus.initializing;
      _errorMessage = null;
    });

    try {
      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        _set(() {
          _status = _CaptureStatus.error;
          _errorMessage = 'No camera found on this device.';
        });
        return;
      }

      // Prefer the front camera; gracefully fall back to whatever exists so a
      // missing/oddly-ordered camera can never throw a RangeError.
      _selectedCamera = widget.forceFrontCamera
          ? _cameras.firstWhere(
              (c) => c.lensDirection == CameraLensDirection.front,
              orElse: () => _cameras.first)
          : _cameras.first;

      // Not every device/driver combination supports every resolution --
      // some front cameras (older Android models in particular) reject
      // `medium` outright. Cascade down through presets instead of failing
      // the whole flow on the first rejected one.
      const presets = [
        ResolutionPreset.medium,
        ResolutionPreset.low,
        ResolutionPreset.high,
      ];
      CameraController? initialized;
      Object? lastError;
      for (final preset in presets) {
        final controller = CameraController(
          _selectedCamera!,
          preset,
          enableAudio: true,
        );
        try {
          await controller.initialize();
          initialized = controller;
          break;
        } catch (e) {
          lastError = e;
          await controller.dispose();
        }
      }

      if (initialized == null) {
        if (lastError is CameraException) {
          _set(() {
            _status = _CaptureStatus.error;
            _errorMessage =
                (lastError as CameraException).description ??
                    'Could not start the camera.';
          });
        } else {
          _set(() {
            _status = _CaptureStatus.error;
            _errorMessage = 'Could not start the camera.';
          });
        }
        return;
      }

      if (!mounted) {
        initialized.dispose();
        return;
      }
      _controller = initialized;

      // Keep capture orientation consistent across devices/platforms so a
      // clip never comes back sideways; harmless if unsupported.
      try {
        await initialized.lockCaptureOrientation(DeviceOrientation.portraitUp);
      } catch (_) {}

      _set(() => _status = _CaptureStatus.readyForPhoto);
    } on CameraException catch (e) {
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = e.description ?? 'Could not start the camera.';
      });
    } catch (_) {
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = 'Could not start the camera.';
      });
    }
  }

  Future<void> _takePhoto({bool isRetry = false}) async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    _set(() => _status = _CaptureStatus.takingPhoto);
    try {
      final XFile raw = await controller.takePicture();
      if (!mounted) return;
      setState(() {
        _capturedPhoto = File(raw.path);
        _status = _CaptureStatus.readyForVideo;
      });
    } on CameraException catch (e) {
      // Transient "camera busy"/session errors can surface right after
      // controller init on some devices -- one quiet retry clears most of
      // them without bothering the user with an error screen.
      if (!isRetry) {
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) return _takePhoto(isRetry: true);
      }
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = e.description ?? 'Could not capture the photo.';
      });
    } catch (_) {
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = 'Could not capture the photo.';
      });
    }
  }

  Future<void> _startRecording({bool isRetry = false}) async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isRecordingVideo) {
      return;
    }

    try {
      await controller.prepareForVideoRecording();
      await controller.startVideoRecording();
      if (!mounted) return;
      setState(() {
        _status = _CaptureStatus.recording;
        _remaining = widget.recordSeconds;
      });

      _countdownTimer?.cancel();
      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (_remaining <= 1) {
          timer.cancel();
          _stopAndReturn();
        } else {
          setState(() => _remaining--);
        }
      });
    } on CameraException catch (e) {
      // The still-photo capture just before this can briefly leave the
      // camera session busy on some Android devices -- one quiet retry
      // clears that instead of surfacing a false "recording failed".
      if (!isRetry) {
        await Future.delayed(const Duration(milliseconds: 400));
        if (mounted) return _startRecording(isRetry: true);
      }
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = e.description ?? 'Recording failed. Please retry.';
      });
    }
  }

  Future<void> _stopAndReturn() async {
    final controller = _controller;
    final photo = _capturedPhoto;
    if (_isReturning ||
        controller == null ||
        !controller.value.isRecordingVideo ||
        photo == null) {
      return;
    }
    _isReturning = true;
    _countdownTimer?.cancel();
    if (mounted) setState(() => _status = _CaptureStatus.saving);

    try {
      final XFile raw = await controller.stopVideoRecording();

      // Return the freshly captured files as-is. The consumer copies each
      // into app-documents storage, matching the previous photo/video flows.
      widget.callback(photo, File(raw.path));
      if (mounted) Navigator.of(context).pop();
    } on CameraException catch (e) {
      _isReturning = false;
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage =
            e.description ?? 'Could not save the video. Please retry.';
      });
    } catch (_) {
      _isReturning = false;
      _set(() {
        _status = _CaptureStatus.error;
        _errorMessage = 'Could not save the video. Please retry.';
      });
    }
  }

  void _set(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  bool get _isPhotoStep =>
      _status == _CaptureStatus.readyForPhoto ||
      _status == _CaptureStatus.takingPhoto;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0B0F),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _buildBody()),
            Positioned(
              top: 8,
              left: 8,
              child: _CircleIconButton(
                icon: Icons.close_rounded,
                onTap: () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_status) {
      case _CaptureStatus.permissionDenied:
        return _messageView(
          icon: Icons.videocam_off_rounded,
          message:
              'Camera and microphone permission are required to capture your photo and video.',
          actionLabel: 'Open settings',
          onAction: openAppSettings,
        );
      case _CaptureStatus.error:
        return _messageView(
          icon: Icons.error_outline_rounded,
          message: _errorMessage ?? 'Something went wrong. Please retry.',
          actionLabel: 'Retry',
          onAction: _initController,
        );
      case _CaptureStatus.initializing:
        return const Center(
          child: CircularProgressIndicator(color: Colors.white),
        );
      default:
        return _cameraView();
    }
  }

  Widget _cameraView() {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    return Column(
      children: [
        _stepPill(),
        const SizedBox(height: 14),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: Stack(
                fit: StackFit.expand,
                alignment: Alignment.center,
                children: [
                  Container(color: Colors.black),
                  Center(
                    child: AspectRatio(
                      aspectRatio: 1 / controller.value.aspectRatio,
                      child: CameraPreview(controller),
                    ),
                  ),
                  // Soft scrims top/bottom so the instruction text and
                  // controls stay legible over any background.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 90,
                    child: _scrim(Alignment.topCenter),
                  ),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    height: 120,
                    child: _scrim(Alignment.bottomCenter),
                  ),
                  Positioned(
                    top: 16,
                    left: 16,
                    right: 16,
                    child: _instructionBadge(),
                  ),
                  if (_status == _CaptureStatus.recording)
                    const Positioned(
                      top: 16,
                      right: 16,
                      child: _RecordingDot(),
                    ),
                  if (_capturedPhoto != null && !_isPhotoStep)
                    Positioned(
                      bottom: 16,
                      left: 16,
                      child: _PhotoThumbnail(file: _capturedPhoto!),
                    ),
                  Positioned(
                    bottom: 18,
                    left: 0,
                    right: 0,
                    child: Center(child: _controls()),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  LinearGradient _scrimGradient(Alignment begin) => LinearGradient(
        begin: begin,
        end: begin == Alignment.topCenter
            ? Alignment.bottomCenter
            : Alignment.topCenter,
        colors: [Colors.black.withOpacity(0.55), Colors.transparent],
      );

  Widget _scrim(Alignment begin) =>
      DecoratedBox(decoration: BoxDecoration(gradient: _scrimGradient(begin)));

  Widget _stepPill() {
    final isPhoto = _isPhotoStep;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          _StepChip(label: 'Photo', active: isPhoto, done: !isPhoto),
          _StepConnector(done: !isPhoto),
          _StepChip(
            label: 'Video',
            active: !isPhoto,
            done: _status == _CaptureStatus.saving,
          ),
        ],
      ),
    );
  }

  Widget _instructionBadge() {
    return Align(
      alignment: Alignment.topCenter,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.45),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          _instructionText(),
          textAlign: TextAlign.center,
          style: const TextStyle(
              color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  String _instructionText() {
    switch (_status) {
      case _CaptureStatus.readyForPhoto:
        return 'Look at the camera and take your photo';
      case _CaptureStatus.takingPhoto:
        return 'Capturing…';
      case _CaptureStatus.recording:
        return 'Recording… clearly say your NAME';
      case _CaptureStatus.saving:
        return 'Saving your video…';
      default:
        return 'Photo captured. Now clearly say your NAME in the video';
    }
  }

  Widget _controls() {
    switch (_status) {
      case _CaptureStatus.readyForPhoto:
        return _ShutterButton(onTap: _takePhoto);
      case _CaptureStatus.takingPhoto:
        return const _ShutterButton(busy: true);
      case _CaptureStatus.recording:
        // Tap to stop early; otherwise it auto-stops at [recordSeconds].
        return _RecordButton(
          recording: true,
          progress: widget.recordSeconds == 0
              ? 0
              : 1 - (_remaining / widget.recordSeconds),
          remainingSeconds: _remaining,
          onTap: _stopAndReturn,
        );
      case _CaptureStatus.saving:
        return const _SavingIndicator();
      case _CaptureStatus.readyForVideo:
      default:
        return _RecordButton(recording: false, onTap: _startRecording);
    }
  }

  Widget _messageView({
    required IconData icon,
    required String message,
    required String actionLabel,
    required Future<void> Function() onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: Colors.white, size: 56),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => onAction(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(actionLabel, style: const TextStyle(fontSize: 16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CircleIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withOpacity(0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _StepChip extends StatelessWidget {
  final String label;
  final bool active;
  final bool done;

  const _StepChip(
      {required this.label, required this.active, required this.done});

  @override
  Widget build(BuildContext context) {
    final color = done
        ? const Color(0xFF32D74B)
        : active
            ? Colors.white
            : Colors.white38;
    return Expanded(
      child: Row(
        children: [
          Icon(
            done
                ? Icons.check_circle_rounded
                : active
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
            color: color,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _StepConnector extends StatelessWidget {
  final bool done;
  const _StepConnector({required this.done});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: done ? const Color(0xFF32D74B) : Colors.white24,
    );
  }
}

/// A classic camera shutter button: a white ring with a filled center.
class _ShutterButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool busy;

  const _ShutterButton({this.onTap, this.busy = false});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        width: 74,
        height: 74,
        padding: const EdgeInsets.all(4),
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white24,
        ),
        child: Container(
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
          ),
          child: busy
              ? const Padding(
                  padding: EdgeInsets.all(18),
                  child: CircularProgressIndicator(
                      strokeWidth: 3, color: Colors.black54),
                )
              : null,
        ),
      ),
    );
  }
}

/// Record/stop button for the video step, with a countdown ring drawn around
/// it while recording is in progress.
class _RecordButton extends StatelessWidget {
  final bool recording;
  final double progress;
  final int remainingSeconds;
  final VoidCallback onTap;

  const _RecordButton({
    required this.recording,
    required this.onTap,
    this.progress = 0,
    this.remainingSeconds = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onTap,
          child: SizedBox(
            width: 78,
            height: 78,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (recording)
                  SizedBox(
                    width: 78,
                    height: 78,
                    child: CircularProgressIndicator(
                      value: progress.clamp(0, 1),
                      strokeWidth: 3,
                      backgroundColor: Colors.white24,
                      valueColor:
                          const AlwaysStoppedAnimation(Color(0xFFFF453A)),
                    ),
                  )
                else
                  Container(
                    width: 74,
                    height: 74,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white24,
                    ),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: recording ? 30 : 62,
                  height: recording ? 30 : 62,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF453A),
                    borderRadius:
                        BorderRadius.circular(recording ? 8 : 31),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (recording) ...[
          const SizedBox(height: 10),
          Text(
            '$remainingSeconds s',
            style: const TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ],
    );
  }
}

class _SavingIndicator extends StatelessWidget {
  const _SavingIndicator();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: const [
        SizedBox(
          width: 36,
          height: 36,
          child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
        ),
        SizedBox(height: 10),
        Text('Saving…',
            style: TextStyle(
                color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _RecordingDot extends StatefulWidget {
  const _RecordingDot();

  @override
  State<_RecordingDot> createState() => _RecordingDotState();
}

class _RecordingDotState extends State<_RecordingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: _controller,
            child: const CircleAvatar(
                radius: 5, backgroundColor: Color(0xFFFF453A)),
          ),
          const SizedBox(width: 6),
          const Text('REC',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

/// A small persistent thumbnail of the already-captured photo, shown during
/// the video step so the user can see their photo was saved.
class _PhotoThumbnail extends StatelessWidget {
  final File file;
  const _PhotoThumbnail({required this.file});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 2),
        image: DecorationImage(image: FileImage(file), fit: BoxFit.cover),
      ),
      alignment: Alignment.bottomRight,
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.all(1),
        decoration: const BoxDecoration(
            shape: BoxShape.circle, color: Color(0xFF32D74B)),
        child: const Icon(Icons.check, color: Colors.white, size: 10),
      ),
    );
  }
}
