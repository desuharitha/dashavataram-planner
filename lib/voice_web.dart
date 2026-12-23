import 'dart:convert';
import 'dart:js_interop';
import 'package:flutter/services.dart';

@JS('plannerVoice')
external JSPromise<JSString> _plannerVoice(JSString method, JSString args);

@JS('plannerVoiceEvent')
external set _plannerVoiceEvent(JSFunction handler);

/// Browser: forwards to native/voice.js, with values passed as JSON.
class VoiceBackend {
  VoiceBackend(void Function(String event, Object? value) onEvent) {
    _plannerVoiceEvent = ((JSString event, JSString value) {
      onEvent(event.toDart, jsonDecode(value.toDart));
    }).toJS;
  }

  Future<T?> invokeMethod<T>(String method, [Object? args]) async {
    final raw = await _plannerVoice(method.toJS, jsonEncode(args).toJS).toDart;
    final reply = jsonDecode(raw.toDart) as Map<String, dynamic>;
    final error = reply['error'] as String?;
    if (error != null) throw PlatformException(code: error);
    return reply['value'] as T?;
  }
}
