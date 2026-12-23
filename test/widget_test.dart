import 'package:dashavataram_planner/data.dart';
import 'package:dashavataram_planner/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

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
