import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'browser_signals_stub.dart'
    if (dart.library.js_interop) 'browser_signals_web.dart';

/// What the app can learn about the device before anything animates: the
/// browser's own signals, and how long the GPU takes to blur one screen.
///
/// The question it is collected for: can a page tell a device that will
/// drop frames under glass from one that will not, before it does? Each run
/// records both, so runs on old and new phones can be set side by side.
class DeviceProbe {
  const DeviceProbe({
    required this.signals,
    required this.plainMs,
    required this.blurMs,
  });

  /// From the browser (user agent, cores, memory, GPU name); empty off the
  /// web.
  final Map<String, Object?> signals;

  /// One screen of content drawn and read back, median milliseconds.
  final double plainMs;

  /// The same with a full-screen backdrop blur over it.
  final double blurMs;

  /// What the blur alone cost.
  double get blurCostMs => math.max(0, blurMs - plainMs);

  Map<String, Object?> toJson() => {
    ...signals,
    'probePlainMs': _round(plainMs),
    'probeBlurMs': _round(blurMs),
    'probeBlurCostMs': _round(blurCostMs),
  };

  /// What [fromStore] reads back, unrounded.
  Map<String, Object?> toStore() => {
    'signals': signals,
    'plainMs': plainMs,
    'blurMs': blurMs,
  };

  factory DeviceProbe.fromStore(Map<String, Object?> json) => DeviceProbe(
    signals: Map<String, Object?>.from(json['signals']! as Map),
    plainMs: (json['plainMs']! as num).toDouble(),
    blurMs: (json['blurMs']! as num).toDouble(),
  );

  static double _round(double v) => (v * 100).roundToDouble() / 100;

  /// Blur sigma of the probe, in logical pixels: the default look's glass.
  static const sigma = 20.0;

  static Future<DeviceProbe> run() async {
    final view = PlatformDispatcher.instance.views.first;
    final dpr = view.devicePixelRatio;
    final width = view.physicalSize.width.round();
    final height = view.physicalSize.height.round();
    final logical = Size(width / dpr, height / dpr);
    final content = _content(logical);
    final tint = _tint(logical);

    Future<double> time({required bool blur}) async {
      final samples = <double>[];
      // The first of each is a warm-up (programs compiled, surfaces made).
      for (var i = 0; i < 6; i++) {
        final watch = Stopwatch()..start();
        final builder = SceneBuilder()
          ..pushTransform(
            Float64List.fromList([
              dpr, 0, 0, 0, //
              0, dpr, 0, 0,
              0, 0, 1, 0,
              0, 0, 0, 1,
            ]),
          )
          ..addPicture(Offset.zero, content);
        if (blur) {
          builder
            ..pushBackdropFilter(ImageFilter.blur(sigmaX: sigma, sigmaY: sigma))
            ..addPicture(Offset.zero, tint)
            ..pop();
        }
        builder.pop();
        final scene = builder.build();
        final image = await scene.toImage(width, height);
        // On the web the image is read back as it is made, which waits for
        // the GPU. Elsewhere reading one pixel of a copy waits for it.
        if (!kIsWeb) await _onePixel(image);
        watch.stop();
        image.dispose();
        scene.dispose();
        if (i > 0) samples.add(watch.elapsedMicroseconds / 1000);
        // A frame's room between samples, so the probe is not one long
        // block of the main thread.
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
      samples.sort();
      return samples[samples.length ~/ 2];
    }

    final plain = await time(blur: false);
    final blurred = await time(blur: true);
    content.dispose();
    tint.dispose();
    return DeviceProbe(
      signals: browserSignals(),
      plainMs: plain,
      blurMs: blurred,
    );
  }

  static Future<void> _onePixel(Image image) async {
    final recorder = PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      const Rect.fromLTWH(0, 0, 1, 1),
      Paint(),
    );
    final picture = recorder.endRecording();
    final pixel = await picture.toImage(1, 1);
    await pixel.toByteData();
    pixel.dispose();
    picture.dispose();
  }

  /// Something with detail for the blur to work on: a gradient and a grid
  /// of discs, a screen of a feed in spirit.
  static Picture _content(Size size) {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = Gradient.linear(rect.topLeft, rect.bottomRight, const [
          Color(0xFF1D4ED8),
          Color(0xFFF59E0B),
        ]),
    );
    final random = math.Random(7);
    for (var y = 0.0; y < size.height; y += 24) {
      for (var x = 0.0; x < size.width; x += 24) {
        canvas.drawCircle(
          Offset(x + 12, y + 12),
          4 + random.nextDouble() * 8,
          Paint()..color = Color(0xFF000000 | random.nextInt(0xFFFFFF)),
        );
      }
    }
    return recorder.endRecording();
  }

  static Picture _tint(Size size) {
    final recorder = PictureRecorder();
    Canvas(
      recorder,
    ).drawRect(Offset.zero & size, Paint()..color = const Color(0x1A000000));
    return recorder.endRecording();
  }
}
