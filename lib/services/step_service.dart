import 'dart:async';
import 'dart:io';

import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';

enum StepStatus { idle, running, denied, unavailable }

/// Thin wrapper over the `pedometer` plugin. Emits raw cumulative counts;
/// turning them into daily totals is done by `applyStepReading`.
class StepService {
  StreamSubscription<StepCount>? _sub;

  Future<StepStatus> start({
    required void Function(int raw) onRaw,
    required void Function(StepStatus status) onStatus,
  }) async {
    await stop();
    if (Platform.isAndroid) {
      final st = await Permission.activityRecognition.request();
      if (!st.isGranted) return StepStatus.denied;
    }
    // iOS: CMPedometer shows the Motion & Fitness prompt itself
    // (needs NSMotionUsageDescription in Info.plist).
    try {
      _sub = Pedometer.stepCountStream.listen(
        (e) => onRaw(e.steps),
        onError: (Object _) => onStatus(StepStatus.unavailable),
        cancelOnError: false,
      );
      return StepStatus.running;
    } catch (_) {
      return StepStatus.unavailable;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
