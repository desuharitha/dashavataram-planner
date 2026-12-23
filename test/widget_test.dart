import 'dart:convert';
import 'package:dashavataram_planner/data.dart';
import 'package:dashavataram_planner/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('dates and storage round-trip', () {
    expect(Planner.monthDay(Planner.dateAt(0)), '01-01');
    expect(Planner.monthDay(Planner.dateAt(364)), '12-31');
    expect(Planner.indexOf(DateTime.utc(2027, 12, 31)), 364);
    final e = DayEntry()
      ..diary = 'నమస్తే'
      ..habits[3] = true
      ..sketch = <List<double>>[
        <double>[.1, .2]
      ];
    e.notes.add(VoiceNote('2027-01-01-5', 42));
    final back = DayEntry.fromJson(e.toJson());
    expect(back.diary, 'నమస్తే');
    expect(back.habits[3], isTrue);
    expect(back.notes.single.seconds, 42);
    // Entries saved before voice notes existed must still open.
    expect(DayEntry.fromJson(<String, dynamic>{'diary': 'a'}).notes, isEmpty);
    expect(back.sketch.first, <double>[.1, .2]);
  });

  test('sync versions and merging never lose writing', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await Store.load();
    final store = Store.instance;
    final day = DateTime.utc(2027, 1, 5);
    const key = 'day.2027-01-05';
    store.entry(day)
      ..diary = 'phone'
      ..notes.add(VoiceNote('2027-01-05-1', 3));
    store.saveEntry(day);
    expect(store.unsynced(), <String>[key]);
    expect(store.payload(key).contains('notes'), isFalse);

    final other = DayEntry()
      ..diary = 'web'
      ..habits[2] = true;
    final remote = jsonEncode(other.toJson()..remove('notes'));
    final merged = Store.merge(key, store.payload(key), remote);
    store.write(key, merged, at: 9, synced: 9);
    expect(store.entry(day).diary, 'phone\n\nweb');
    expect(store.entry(day).habits[2], isTrue);
    expect(store.entry(day).notes.length, 1);
    expect(store.unsynced(), isEmpty);

    store.setText('voice.language', 'en-IN');
    expect(store.unsynced(), isEmpty);
    await store.wipe();
    expect(store.entry(day).lit, isFalse);
  });

  testWidgets('content covers all 365 days', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(Planner.load);
    expect(Planner.instance.months.length, 12);
    expect(Planner.instance.stories.length, 12);
    for (final story in Planner.instance.stories) {
      expect(story.length, greaterThan(9));
    }
    for (var i = 0; i < Planner.length; i++) {
      expect(Planner.instance.day(Planner.dateAt(i)).moral, isNotEmpty);
    }
    expect(const PlannerApp(), isNotNull);
  });
}
