import 'package:flutter/services.dart';

/// Android: forwards to native/MainActivity.kt.
class VoiceBackend {
  VoiceBackend(void Function(String event, Object? value) onEvent) {
    _channel.setMethodCallHandler(
        (call) async => onEvent(call.method, call.arguments));
  }

  static const MethodChannel _channel = MethodChannel('planner/voice');

  Future<T?> invokeMethod<T>(String method, [Object? args]) =>
      _channel.invokeMethod<T>(method, args);
}
