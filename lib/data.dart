import 'dart:convert';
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

  DayEntry entry(DateTime d) => _cache.putIfAbsent(_key(d), () {
        final raw = _prefs.getString(_key(d));
        if (raw == null) return DayEntry();
        return DayEntry.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      });

  void saveEntry(DateTime d) {
    _prefs.setString(_key(d), jsonEncode(entry(d).toJson()));
    notifyListeners();
  }

  /// Free text: letters, sankalpa, goal names, habit names.
  String text(String key) => _prefs.getString('text.$key') ?? '';
  void setText(String key, String value) {
    _prefs.setString('text.$key', value);
    notifyListeners();
  }

  int count(String key) => _prefs.getInt('count.$key') ?? 0;
  void setCount(String key, int value) {
    _prefs.setInt('count.$key', value);
    notifyListeners();
  }

  List<bool> lamps() => List<bool>.generate(
      Planner.length, (i) => entry(Planner.dateAt(i)).lit);
}
