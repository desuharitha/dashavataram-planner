import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Planner content (read-only, bundled) for one month.
class MonthInfo {
  MonthInfo(this.number, Map<String, dynamic> j)
      : name = j['month'] as String,
        avatar = j['avatar'] as String,
        epithet = j['epithet'] as String,
        sanskrit = j['sanskrit'] as String,
        telugu = j['telugu'] as String,
        blurb = j['blurb'] as String,
        practice = j['practice'] as String,
        deep = _hex(j['deep'] as String),
        accent = _hex(j['accent'] as String);

  final int number;
  final String name, avatar, epithet, sanskrit, telugu, blurb, practice;
  final Color deep, accent;

  String get id => number.toString().padLeft(2, '0');
  String get art => 'assets/art/$id.jpg';
  String get story => 'assets/stories/$id.png';

  static Color _hex(String s) => Color(int.parse('ff$s', radix: 16));
}

class DayInfo {
  DayInfo(Map<String, dynamic> j)
      : moral = j['moral'] as String,
        prompt = j['prompt'] as String,
        festival = j['festival'] as String?;
  final String moral, prompt;
  final String? festival;
}

class Planner {
  Planner._(this.months, this.days, this.stories);
  final List<MonthInfo> months;
  final Map<String, DayInfo> days;

  /// Telugu story for each month, split into sentences for narration.
  final List<List<String>> stories;

  static late Planner instance;
  static const int year = 2027;
  static const int length = 365;

  static Future<void> load() async {
    final raw = await rootBundle.loadString('assets/data/planner.json');
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final months = <MonthInfo>[];
    final list = j['months'] as List<dynamic>;
    for (var i = 0; i < list.length; i++) {
      months.add(MonthInfo(i + 1, list[i] as Map<String, dynamic>));
    }
    final days = (j['days'] as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, DayInfo(v as Map<String, dynamic>)));
    final told = jsonDecode(
        await rootBundle.loadString('assets/data/stories.json')) as List<dynamic>;
    final stories = told
        .map((s) => (s as String).split(RegExp(r'(?<=[.!?])\s+')))
        .toList();
    instance = Planner._(months, days, stories);
  }

  MonthInfo monthOf(DateTime d) => months[d.month - 1];
  DayInfo day(DateTime d) => days[monthDay(d)]!;

  static DateTime dateAt(int index) =>
      DateTime.utc(year, 1, 1).add(Duration(days: index));

  static int indexOf(DateTime d) => DateTime.utc(d.year, d.month, d.day)
      .difference(DateTime.utc(year, 1, 1))
      .inDays;

  /// Today, held to 1 January before the year begins and 31 December after it.
  static int get todayIndex =>
      indexOf(DateTime.now()).clamp(0, length - 1).toInt();

  static int daysIn(int month) => DateTime.utc(year, month + 1, 0).day;

  static String monthDay(DateTime d) =>
      '${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

/// A recording. The audio file itself is kept by native/MainActivity.kt.
class VoiceNote {
  VoiceNote(this.id, this.seconds);
  final String id;
  final int seconds;
}

/// Everything the user writes. Stored only on this device.
class DayEntry {
  DayEntry();
  String diary = '', shloka = '';
  List<bool> habits = List<bool>.filled(8, false);

  /// Sketch strokes, each a flat list x0,y0,x1,y1... in the range 0..1.
  List<List<double>> sketch = <List<double>>[];

  List<VoiceNote> notes = <VoiceNote>[];

  /// Writing or speaking both light the day's lamp.
  bool get lit => diary.trim().isNotEmpty || notes.isNotEmpty;

  factory DayEntry.fromJson(Map<String, dynamic> j) {
    final e = DayEntry();
    e.diary = j['diary'] as String? ?? '';
    e.shloka = j['shloka'] as String? ?? '';
    final h = j['habits'] as List<dynamic>? ?? <dynamic>[];
    for (var i = 0; i < 8 && i < h.length; i++) {
      e.habits[i] = h[i] == true;
    }
    e.sketch = (j['sketch'] as List<dynamic>? ?? <dynamic>[])
        .map((s) => (s as List<dynamic>)
            .map((v) => (v as num).toDouble())
            .toList())
        .toList();
    e.notes = (j['notes'] as List<dynamic>? ?? <dynamic>[])
        .map((n) => VoiceNote((n as Map<String, dynamic>)['id'] as String,
            (n['seconds'] as num).toInt()))
        .toList();
    return e;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'diary': diary,
        'shloka': shloka,
        'habits': habits,
        'sketch': sketch,
        'notes': <Map<String, dynamic>>[
          for (final n in notes)
            <String, dynamic>{'id': n.id, 'seconds': n.seconds}
        ],
      };
}

class Store extends ChangeNotifier {
  Store._(this._prefs);
  final SharedPreferences _prefs;
  final Map<String, DayEntry> _cache = <String, DayEntry>{};

  static late Store instance;

  static Future<void> load() async {
    instance = Store._(await SharedPreferences.getInstance());
  }

  String _key(DateTime d) => 'day.${Planner.year}-${Planner.monthDay(d)}';

  DayEntry entry(DateTime d) => _entryFor(_key(d));

  DayEntry _entryFor(String key) => _cache.putIfAbsent(key, () {
        final raw = _prefs.getString(key);
        if (raw == null) return DayEntry();
        return DayEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      });

  void saveEntry(DateTime d) {
    final key = _key(d);
    _prefs.setString(key, jsonEncode(_entryFor(key).toJson()));
    _touch(key);
  }

  /// Free text: letters, sankalpa, goal names, habit names.
  String text(String key) => _prefs.getString('text.$key') ?? '';
  void setText(String key, String value) {
    _prefs.setString('text.$key', value);
    _touch('text.$key');
  }

  int count(String key) => _prefs.getInt('count.$key') ?? 0;
  void setCount(String key, int value) {
    _prefs.setInt('count.$key', value);
    _touch('count.$key');
  }

  List<bool> lamps() => List<bool>.generate(
      Planner.length, (i) => entry(Planner.dateAt(i)).lit);

  // ---- Sync bookkeeping, used by sync.dart ----
  // Each item has a version (at.*) and the last version known to be online
  // (synced.*). An item whose version is ahead still needs uploading.

  void Function(String key)? onLocalChange;

  static const Set<String> _deviceOnly = <String>{
    'text.voice.language',
    'count.story.size',
  };

  static bool isShared(String key) =>
      (key.startsWith('day.') ||
          key.startsWith('text.') ||
          key.startsWith('count.')) &&
      !_deviceOnly.contains(key);

  void _touch(String key) {
    if (isShared(key)) {
      _prefs.setInt(
          'at.$key',
          math.max(DateTime.now().millisecondsSinceEpoch,
              math.max(changedAt(key), syncedAt(key)) + 1));
      onLocalChange?.call(key);
    }
    notifyListeners();
  }

  bool has(String key) => _prefs.containsKey(key);

  /// Entries written before sync existed have no version, so count as 1.
  int changedAt(String key) => _prefs.getInt('at.$key') ?? (has(key) ? 1 : 0);
  int syncedAt(String key) => _prefs.getInt('synced.$key') ?? 0;
  void markSynced(String key, int at) => _prefs.setInt('synced.$key', at);

  List<String> sharedKeys() => _prefs.getKeys().where(isShared).toList();
  List<String> unsynced() =>
      sharedKeys().where((k) => changedAt(k) > syncedAt(k)).toList();

  String? get owner => _prefs.getString('sync.owner');

  Future<void> setOwner(String uid) async {
    for (final k in _prefs.getKeys().toList()) {
      if (k.startsWith('synced.')) await _prefs.remove(k);
    }
    await _prefs.setString('sync.owner', uid);
  }

  /// What goes online. Recordings stay on this device, so they are left out.
  String payload(String key) {
    if (key.startsWith('day.')) {
      return jsonEncode(_entryFor(key).toJson()..remove('notes'));
    }
    return jsonEncode(key.startsWith('count.')
        ? _prefs.getInt(key) ?? 0
        : _prefs.getString(key) ?? '');
  }

  void write(String key, String payload,
      {required int at, required int synced}) {
    final value = jsonDecode(payload);
    if (key.startsWith('day.')) {
      final notes = _entryFor(key).notes;
      final entry = DayEntry.fromJson(value as Map<String, dynamic>)
        ..notes = notes;
      _cache[key] = entry;
      _prefs.setString(key, jsonEncode(entry.toJson()));
    } else if (key.startsWith('count.')) {
      _prefs.setInt(key, (value as num).toInt());
    } else {
      _prefs.setString(key, value as String);
    }
    _prefs.setInt('at.$key', at);
    markSynced(key, synced);
    notifyListeners();
  }

  /// Combines two versions that changed separately, without losing writing.
  /// Both devices reach the same answer because the order is always the same.
  static String merge(String key, String older, String newer) {
    if (older == newer) return newer;
    String join(String a, String b) {
      if (a.trim().isEmpty || b.contains(a)) return b;
      if (b.trim().isEmpty || a.contains(b)) return a;
      return '$a\n\n$b';
    }

    if (key.startsWith('day.')) {
      final a = DayEntry.fromJson(jsonDecode(older) as Map<String, dynamic>);
      final b = DayEntry.fromJson(jsonDecode(newer) as Map<String, dynamic>);
      b.diary = join(a.diary, b.diary);
      b.shloka = join(a.shloka, b.shloka);
      for (var i = 0; i < 8; i++) {
        b.habits[i] = a.habits[i] || b.habits[i];
      }
      final seen = b.sketch.map(jsonEncode).toSet();
      b.sketch = <List<double>>[
        ...a.sketch.where((s) => !seen.contains(jsonEncode(s))),
        ...b.sketch,
      ];
      return jsonEncode(b.toJson()..remove('notes'));
    }
    if (key.startsWith('count.')) {
      return jsonEncode(math.max((jsonDecode(older) as num).toInt(),
          (jsonDecode(newer) as num).toInt()));
    }
    if (key.startsWith('text.letter') || key == 'text.sankalpa') {
      return jsonEncode(
          join(jsonDecode(older) as String, jsonDecode(newer) as String));
    }
    return newer;
  }

  /// Ids of every recording on this device.
  List<String> recordings() => <String>[
        for (final k in _prefs.getKeys())
          if (k.startsWith('day.'))
            for (final n in _entryFor(k).notes) n.id
      ];

  /// Clears all entries from this device. Online copies are not touched.
  Future<void> wipe() async {
    for (final k in _prefs.getKeys().toList()) {
      if (isShared(k) ||
          k.startsWith('at.') ||
          k.startsWith('synced.') ||
          k == 'sync.owner') {
        await _prefs.remove(k);
      }
    }
    _cache.clear();
    notifyListeners();
  }
}
