import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'style.dart';
import 'voice_native.dart' if (dart.library.js_interop) 'voice_web.dart';

/// Recording, playback, dictation and narration. The work is done by
/// native/MainActivity.kt on Android and native/voice.js in a browser.
class Voice extends ChangeNotifier {
  Voice._() {
    _channel = VoiceBackend(_onEvent);
  }

  void _onEvent(String event, Object? value) {
    switch (event) {
      case 'recordingStopped':
        _keep(value == true);
      case 'sentence':
        sentence = (value! as num).toInt();
        notifyListeners();
      case 'narrationDone':
        narrating = null;
        sentence = 0;
        notifyListeners();
      case 'playbackDone':
        playing = null;
        notifyListeners();
    }
  }

  static final Voice instance = Voice._();
  late final VoiceBackend _channel;

  DateTime? recordingFor;
  String? playing;
  int seconds = 0;

  /// Month whose story is being read aloud, and the sentence it has reached.
  int? narrating;
  int sentence = 0;
  String _id = '';
  Timer? _timer;

  /// False when the microphone was refused.
  Future<bool> record(DateTime date) async {
    if (recordingFor != null) await stop();
    final id = '${Planner.year}-${Planner.monthDay(date)}-'
        '${DateTime.now().millisecondsSinceEpoch}';
    final ok = await _channel.invokeMethod<bool>('record', id) ?? false;
    if (!ok) return false;
    _id = id;
    playing = null;
    recordingFor = date;
    seconds = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      seconds++;
      notifyListeners();
    });
    notifyListeners();
    return true;
  }

  Future<void> stop() async {
    final saved =
        await _channel.invokeMethod<bool>('stopRecording') ?? false;
    _keep(saved);
  }

  void _keep(bool saved) {
    final date = recordingFor;
    _timer?.cancel();
    recordingFor = null;
    if (saved && date != null) {
      Store.instance.entry(date).notes.add(VoiceNote(_id, seconds));
      Store.instance.saveEntry(date);
    }
    notifyListeners();
  }

  Future<void> toggle(VoiceNote note) async {
    if (playing == note.id) {
      await _channel.invokeMethod<bool>('stopPlaying');
      playing = null;
    } else {
      await _channel.invokeMethod<bool>('play', note.id);
      playing = note.id;
    }
    notifyListeners();
  }

  Future<void> delete(DateTime date, VoiceNote note) async {
    await _channel.invokeMethod<bool>('delete', note.id);
    playing = null;
    Store.instance.entry(date).notes.remove(note);
    Store.instance.saveEntry(date);
    notifyListeners();
  }

  /// Removes audio files when entries are cleared from this device.
  Future<void> deleteFiles(List<String> ids) async {
    for (final id in ids) {
      try {
        await _channel.invokeMethod<bool>('delete', id);
      } on PlatformException {
        // Already gone.
      } on MissingPluginException {
        return;
      }
    }
  }

  Future<void> narrate(int month, int from) async {
    await _channel.invokeMethod<bool>('narrate', <String, dynamic>{
      'lines': Planner.instance.stories[month - 1],
      'from': from,
    });
    narrating = month;
    sentence = from;
    notifyListeners();
  }

  /// Keeps the current sentence, so listening can carry on from there.
  Future<void> pauseNarration() async {
    if (narrating == null) return;
    narrating = null;
    await _channel.invokeMethod<bool>('stopNarration');
    notifyListeners();
  }

  Future<void> installTeluguVoice() =>
      _channel.invokeMethod<bool>('installVoice');

  /// Spoken words as text, or null if nothing was heard.
  Future<String?> dictate(String language) =>
      _channel.invokeMethod<String>('dictate', language);
}

void _say(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(message)));
}

String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

/// Dictate button with a Telugu / English switch.
class DictateBar extends StatefulWidget {
  const DictateBar({super.key, required this.onText});
  final ValueChanged<String> onText;

  @override
  State<DictateBar> createState() => _DictateBarState();
}

class _DictateBarState extends State<DictateBar> {
  bool get _english => Store.instance.text('voice.language') == 'en-IN';

  Future<void> _go() async {
    try {
      if (Voice.instance.recordingFor != null) await Voice.instance.stop();
      final words =
          await Voice.instance.dictate(_english ? 'en-IN' : 'te-IN');
      if (!mounted || words == null || words.isEmpty) return;
      widget.onText(words);
    } on PlatformException catch (e) {
      if (!mounted) return;
      _say(
          context,
          e.code == 'missing'
              ? (kIsWeb
                  ? 'This browser cannot take dictation. Try Chrome.'
                  : 'Dictation needs the Google app installed on this phone.')
              : 'Dictation did not start. Please try again.');
    } on MissingPluginException {
      if (mounted) _say(context, 'Voice is not included in this build.');
    }
  }

  @override
  Widget build(BuildContext context) => Row(children: <Widget>[
        TextButton.icon(
          onPressed: _go,
          icon: const Icon(Icons.keyboard_voice_outlined, color: maroon),
          label: Text('Dictate', style: body(16, maroon)),
        ),
        const Spacer(),
        TextButton(
          onPressed: () => setState(() => Store.instance
              .setText('voice.language', _english ? 'te-IN' : 'en-IN')),
          child: Text(_english ? 'English ⇄' : 'తెలుగు ⇄',
              style: body(16, maroon)),
        ),
      ]);
}

/// Record, play and delete voice notes for one day.
class VoiceNotes extends StatelessWidget {
  const VoiceNotes({super.key, required this.date, required this.color});
  final DateTime date;
  final Color color;

  Future<void> _try(BuildContext context, Future<void> Function() action,
      String problem) async {
    try {
      await action();
    } on PlatformException {
      if (context.mounted) _say(context, problem);
    } on MissingPluginException {
      if (context.mounted) {
        _say(context, 'Voice is not included in this build.');
      }
    }
  }

  Future<void> _delete(BuildContext context, VoiceNote note) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this voice note?'),
        content: const Text('It cannot be recovered.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (yes == true && context.mounted) {
      await _try(context, () => Voice.instance.delete(date, note),
          'The note could not be deleted.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Voice.instance,
        builder: (context, _) {
          final voice = Voice.instance;
          final recording = voice.recordingFor == date;
          final notes = Store.instance.entry(date).notes;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (var i = 0; i < notes.length; i++)
                Row(children: <Widget>[
                  IconButton(
                    tooltip: voice.playing == notes[i].id ? 'Stop' : 'Play',
                    color: color,
                    icon: Icon(voice.playing == notes[i].id
                        ? Icons.stop_circle_outlined
                        : Icons.play_circle_outline),
                    onPressed: recording
                        ? null
                        : () => _try(context, () => voice.toggle(notes[i]),
                            'This note could not be played.'),
                  ),
                  Expanded(
                    child: Text(
                        'Voice note ${i + 1}  ·  ${_clock(notes[i].seconds)}',
                        style: body(17, ink)),
                  ),
                  IconButton(
                    tooltip: 'Delete',
                    color: ink.withAlpha(170),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, notes[i]),
                  ),
                ]),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: recording ? cream : color,
                  backgroundColor: recording ? color : null,
                  side: BorderSide(color: color),
                  padding: const EdgeInsets.all(12),
                ),
                icon: Icon(recording ? Icons.stop : Icons.mic),
                label: Text(
                    recording
                        ? 'Stop and save  ·  ${_clock(voice.seconds)}'
                        : 'Record a voice note',
                    style: body(17, recording ? cream : color)),
                onPressed: () => _try(context, () async {
                  if (recording) {
                    await voice.stop();
                  } else if (!await voice.record(date) && context.mounted) {
                    _say(context,
                        'Allow the microphone for this app to record.');
                  }
                }, 'Recording did not start. Please try again.'),
              ),
            ],
          );
        },
      );
}
