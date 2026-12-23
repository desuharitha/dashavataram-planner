import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'style.dart';
import 'sync.dart';
import 'voice.dart';

void open(BuildContext context, Widget page) {
  Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (context) => page));
}

/// Text box that saves itself on every change.
class SavedField extends StatefulWidget {
  const SavedField(
      {super.key,
      required this.initial,
      required this.onChanged,
      this.hint,
      this.minLines = 1,
      this.maxLines,
      this.size = 18,
      this.dictate = false});
  final String initial;
  final ValueChanged<String> onChanged;
  final String? hint;
  final int minLines;
  final int? maxLines;
  final double size;
  final bool dictate;

  @override
  State<SavedField> createState() => _SavedFieldState();
}

class _SavedFieldState extends State<SavedField> {
  late final TextEditingController _c =
      TextEditingController(text: widget.initial);

  @override
  void didUpdateWidget(SavedField old) {
    super.didUpdateWidget(old);
    // Text changed by sync rather than by typing here.
    if (widget.initial != _c.text) {
      _c.value = TextEditingValue(
          text: widget.initial,
          selection: TextSelection.collapsed(offset: widget.initial.length));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _append(String words) {
    final old = _c.text.trimRight();
    final all = old.isEmpty ? words : '$old $words';
    _c.value = TextEditingValue(
        text: all, selection: TextSelection.collapsed(offset: all.length));
    widget.onChanged(all);
  }

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: _c,
      onChanged: widget.onChanged,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      textCapitalization: TextCapitalization.sentences,
      style: body(widget.size, ink),
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: verse(widget.size - 3, ink.withAlpha(150)),
        border: InputBorder.none,
        isDense: true,
      ),
    );
    if (!widget.dictate) return field;
    return Column(
        children: <Widget>[field, DictateBar(onText: _append)]);
  }
}

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final planner = Planner.instance;
    return Scaffold(
      backgroundColor: maroon,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Store.instance,
          builder: (context, _) {
            final today = Planner.todayIndex;
            final date = Planner.dateAt(today);
            final lamps = Store.instance.lamps();
            final lit = lamps.where((l) => l).length;
            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: <Widget>[
                Text('दशावतारम्',
                    textAlign: TextAlign.center,
                    style: body(32, gold)),
                Text('DASHAVATARAM 2027',
                    textAlign: TextAlign.center, style: title(17, gold)),
                const SizedBox(height: 14),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Gopuram(
                      lamps: lamps,
                      today: today,
                      onMonth: (m) =>
                          open(context, MonthPage(planner.months[m - 1])),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                    lit == 0
                        ? 'Write or speak in your diary to light the first lamp'
                        : '$lit of 365 lamps lit',
                    textAlign: TextAlign.center,
                    style: verse(15, cream)),
                const SizedBox(height: 18),
                Material(
                  color: cream,
                  shape: RoundedRectangleBorder(
                      side: const BorderSide(color: gold, width: 1.5),
                      borderRadius: BorderRadius.circular(14)),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => open(context, DayPager(today)),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(children: <Widget>[
                        Text(
                            '${weekdays[date.weekday - 1]}, ${date.day} ${planner.monthOf(date).name}',
                            style: title(15, maroon)),
                        const SizedBox(height: 8),
                        Text(planner.day(date).moral,
                            textAlign: TextAlign.center,
                            style: verse(20, maroon)),
                        const SizedBox(height: 10),
                        Text('Open diary',
                            style: title(13, planner.monthOf(date).accent)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(children: <Widget>[
                  _nav(context, Icons.calendar_month, 'Year',
                      const YearPage()),
                  _nav(context, Icons.flag_outlined, 'Goals',
                      const GoalsPage()),
                  _nav(
                      context,
                      Icons.local_fire_department_outlined,
                      'Sankalpa',
                      const LetterPage(
                          id: 'sankalpa',
                          heading: 'My sankalpa for 2027',
                          hint:
                              'What do I want this year to bring into being, in me and around me?',
                          color: maroon)),
                  _nav(
                      context,
                      Icons.mail_outline,
                      'Letter',
                      const LetterPage(
                          id: 'letter.start',
                          heading: 'Dear 2027,',
                          hint:
                              'What I hope you bring, who I want to become, and what I promise myself this year.',
                          color: maroon)),
                  _nav(context, Icons.sync, 'Sync', const AccountPage()),
                ]),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _nav(BuildContext context, IconData icon, String label, Widget page) =>
      Expanded(
        child: InkWell(
          onTap: () => open(context, page),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(children: <Widget>[
              Icon(icon, color: gold),
              const SizedBox(height: 4),
              Text(label, style: body(14, cream)),
            ]),
          ),
        ),
      );
}

class DayPager extends StatefulWidget {
  const DayPager(this.index, {super.key});
  final int index;

  @override
  State<DayPager> createState() => _DayPagerState();
}

class _DayPagerState extends State<DayPager> {
  late final PageController _c = PageController(initialPage: widget.index);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: PageView.builder(
          controller: _c,
          itemCount: Planner.length,
          itemBuilder: (context, i) =>
              DayView(Planner.dateAt(i),
                  key: ValueKey<int>(i),
                  onMove: (step) => _c.animateToPage(
                      (i + step).clamp(0, Planner.length - 1).toInt(),
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeInOut)),
        ),
      );
}

class DayView extends StatefulWidget {
  const DayView(this.date, {super.key, required this.onMove});
  final DateTime date;
  final ValueChanged<int> onMove;

  @override
  State<DayView> createState() => _DayViewState();
}

class _DayViewState extends State<DayView> {
  Store get store => Store.instance;

  Future<void> _rename(int i) async {
    final c = TextEditingController(text: store.text('habit.$i'));
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Name habit ${i + 1}'),
        content: TextField(
            controller: c,
            autofocus: true,
            decoration:
                const InputDecoration(hintText: 'For example, morning walk')),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, c.text.trim()),
              child: const Text('Save')),
        ],
      ),
    );
    if (name != null && mounted) {
      setState(() => store.setText('habit.$i', name));
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final date = widget.date;
    final month = Planner.instance.monthOf(date);
    final info = Planner.instance.day(date);
    final entry = store.entry(date);
    return MugguPage(
      color: month.accent,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 32),
        children: <Widget>[
          Row(children: <Widget>[
            IconButton(
                tooltip: 'Previous day',
                color: month.deep,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => widget.onMove(-1)),
            Expanded(
              child: Text(
                  '${weekdays[date.weekday - 1]} · ${date.day} ${month.name}'
                      .toUpperCase(),
                  textAlign: TextAlign.center,
                  style: title(14, month.deep)),
            ),
            IconButton(
                tooltip: 'Next day',
                color: month.deep,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => widget.onMove(1)),
          ]),
          if (info.festival != null)
            Text(info.festival!,
                textAlign: TextAlign.center,
                style: title(13, month.accent)),
          const SizedBox(height: 12),
          Text(info.moral,
              textAlign: TextAlign.center, style: verse(22, month.deep)),
          const SizedBox(height: 18),
          Text('Dear diary,', style: verse(20, month.deep)),
          SavedField(
            initial: entry.diary,
            hint: info.prompt,
            minLines: 6,
            dictate: true,
            onChanged: (v) {
              entry.diary = v;
              store.saveEntry(date);
            },
          ),
          VoiceNotes(date: date, color: month.deep),
          const Divider(height: 32),
          Center(child: HabitMuggu(done: entry.habits, color: month.deep)),
          const SizedBox(height: 6),
          for (var i = 0; i < 8; i++)
            Row(children: <Widget>[
              Checkbox(
                value: entry.habits[i],
                activeColor: month.deep,
                shape: const CircleBorder(),
                onChanged: (v) => setState(() {
                  entry.habits[i] = v ?? false;
                  store.saveEntry(date);
                }),
              ),
              Expanded(
                child: InkWell(
                  onTap: () => _rename(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                        store.text('habit.$i').isEmpty
                            ? 'Tap to name habit ${i + 1}'
                            : store.text('habit.$i'),
                        style: body(
                            17,
                            store.text('habit.$i').isEmpty
                                ? ink.withAlpha(150)
                                : ink)),
                  ),
                ),
              ),
            ]),
          const Divider(height: 32),
          Text('श्लोकः  Shloka', style: title(14, month.deep)),
          SavedField(
            initial: entry.shloka,
            hint: 'What I learnt',
            minLines: 2,
            dictate: true,
            onChanged: (v) {
              entry.shloka = v;
              store.saveEntry(date);
            },
          ),
          const Divider(height: 32),
          Text('चित्रम्  Chitra', style: title(14, month.deep)),
          const SizedBox(height: 8),
          AspectRatio(
            aspectRatio: 1,
            child: InkWell(
              onTap: () async {
                await Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (context) => SketchPage(date)));
                if (mounted) setState(() {});
              },
              child: Container(
                decoration: BoxDecoration(
                    border: Border.all(color: month.accent.withAlpha(120)),
                    borderRadius: BorderRadius.circular(10)),
                child: CustomPaint(
                  painter: SketchPainter(entry.sketch, month.deep),
                  child: entry.sketch.isEmpty
                      ? Center(
                          child: Text('Tap to sketch',
                              style: verse(16, ink.withAlpha(150))))
                      : null,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SketchPainter extends CustomPainter {
  SketchPainter(this.strokes, this.color);
  final List<List<double>> strokes;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = color.withAlpha(45);
    for (var x = 1; x < 12; x++) {
      for (var y = 1; y < 12; y++) {
        canvas.drawCircle(
            Offset(size.width * x / 12, size.height * y / 12), 1.2, dot);
      }
    }
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width / 110
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final s in strokes) {
      if (s.length < 2) continue;
      final path = Path()..moveTo(s[0] * size.width, s[1] * size.height);
      if (s.length == 2) {
        path.lineTo(s[0] * size.width + .1, s[1] * size.height);
      }
      for (var i = 2; i + 1 < s.length; i += 2) {
        path.lineTo(s[i] * size.width, s[i + 1] * size.height);
      }
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(SketchPainter old) => true;
}

class SketchPage extends StatefulWidget {
  const SketchPage(this.date, {super.key});
  final DateTime date;

  @override
  State<SketchPage> createState() => _SketchPageState();
}

class _SketchPageState extends State<SketchPage> {
  void _add(Offset p, double side, {bool start = false}) {
    final strokes = Store.instance.entry(widget.date).sketch;
    double unit(double v) =>
        double.parse((v / side).clamp(0.0, 1.0).toStringAsFixed(3));
    setState(() {
      if (start || strokes.isEmpty) strokes.add(<double>[]);
      strokes.last.addAll(<double>[unit(p.dx), unit(p.dy)]);
    });
  }

  @override
  Widget build(BuildContext context) {
    final month = Planner.instance.monthOf(widget.date);
    final strokes = Store.instance.entry(widget.date).sketch;
    void save() => Store.instance.saveEntry(widget.date);
    return Scaffold(
      backgroundColor: cream,
      appBar: AppBar(
        title: Text('Chitra', style: title(18, cream)),
        backgroundColor: month.deep,
        foregroundColor: cream,
        actions: <Widget>[
          IconButton(
            tooltip: 'Undo last stroke',
            icon: const Icon(Icons.undo),
            onPressed: strokes.isEmpty
                ? null
                : () => setState(() {
                      strokes.removeLast();
                      save();
                    }),
          ),
        ],
      ),
      body: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(builder: (context, box) {
            final side = box.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanStart: (d) => _add(d.localPosition, side, start: true),
              onPanUpdate: (d) => _add(d.localPosition, side),
              onPanEnd: (_) => save(),
              onPanCancel: save,
              child: CustomPaint(
                  size: Size.infinite,
                  painter: SketchPainter(strokes, month.deep)),
            );
          }),
        ),
      ),
    );
  }
}

class MonthPage extends StatelessWidget {
  const MonthPage(this.month, {super.key});
  final MonthInfo month;

  @override
  Widget build(BuildContext context) {
    final next = month.number == 12
        ? '2028'
        : Planner.instance.months[month.number].name;
    return Scaffold(
      backgroundColor: month.deep,
      appBar: AppBar(
          backgroundColor: month.deep,
          foregroundColor: gold,
          title: Text(month.name, style: title(20, gold))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
        children: <Widget>[
          Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 340),
              decoration:
                  BoxDecoration(border: Border.all(color: gold, width: 2)),
              child: Image.asset(month.art,
                  semanticLabel: '${month.avatar} artwork'),
            ),
          ),
          const SizedBox(height: 16),
          Text('${month.sanskrit}  ·  ${month.telugu}',
              textAlign: TextAlign.center, style: body(25, gold)),
          Text('${month.avatar} · ${month.epithet}',
              textAlign: TextAlign.center, style: title(14, cream)),
          const SizedBox(height: 10),
          Text(month.blurb,
              textAlign: TextAlign.center, style: body(17, cream)),
          const SizedBox(height: 10),
          Text(month.practice,
              textAlign: TextAlign.center, style: verse(18, gold)),
          const SizedBox(height: 20),
          _button(
              context, 'Read the story', Icons.menu_book, StoryPage(month)),
          _button(
              context,
              'Letter to myself',
              Icons.mail_outline,
              LetterPage(
                  id: 'letter.${month.id}',
                  heading: 'Dear ${month.name},',
                  hint:
                      "What ${month.avatar}'s month taught me, what I'm proud of, and what I'll carry into $next.",
                  color: month.accent)),
          const SizedBox(height: 16),
          MonthGrid(month),
        ],
      ),
    );
  }

  Widget _button(
          BuildContext context, String label, IconData icon, Widget page) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
              foregroundColor: gold,
              side: const BorderSide(color: gold),
              padding: const EdgeInsets.all(14)),
          onPressed: () => open(context, page),
          icon: Icon(icon),
          label: Text(label, style: body(17, gold)),
        ),
      );
}

/// Calendar for one month. Days with a lit lamp are filled gold.
class MonthGrid extends StatelessWidget {
  const MonthGrid(this.month, {super.key});
  final MonthInfo month;

  @override
  Widget build(BuildContext context) {
    final first = DateTime.utc(Planner.year, month.number, 1);
    final lead = first.weekday % 7; // weeks start on Sunday
    return Container(
      decoration: BoxDecoration(
          color: cream,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: gold)),
      padding: const EdgeInsets.all(8),
      child: ListenableBuilder(
        listenable: Store.instance,
        builder: (context, _) => GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          children: <Widget>[
            for (final d in 'SMTWTFS'.split(''))
              Center(child: Text(d, style: title(12, month.accent))),
            for (var i = 0; i < lead; i++) const SizedBox.shrink(),
            for (var d = 1; d <= Planner.daysIn(month.number); d++)
              _cell(context, DateTime.utc(Planner.year, month.number, d)),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, DateTime date) {
    final lit = Store.instance.entry(date).lit;
    final festival = Planner.instance.day(date).festival != null;
    return InkWell(
      customBorder: const CircleBorder(),
      onTap: () => open(context, DayPager(Planner.indexOf(date))),
      child: Container(
        margin: const EdgeInsets.all(3),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: lit ? gold : null,
          border: festival ? Border.all(color: month.accent, width: 2) : null,
        ),
        child: Text('${date.day}', style: body(16, ink)),
      ),
    );
  }
}

class StoryPage extends StatefulWidget {
  const StoryPage(this.month, {super.key});
  final MonthInfo month;

  @override
  State<StoryPage> createState() => _StoryPageState();
}

class _StoryPageState extends State<StoryPage> {
  final Voice _voice = Voice.instance;

  @override
  void initState() {
    super.initState();
    _voice.sentence = 0;
  }

  @override
  void dispose() {
    _voice.pauseNarration().ignore();
    super.dispose();
  }

  Future<void> _listen(int from) async {
    try {
      await _voice.narrate(widget.month.number, from);
      if (!mounted) await _voice.pauseNarration();
    } on PlatformException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(seconds: 8),
        content: Text(e.code == 'noTelugu'
            ? 'This device needs a Telugu voice to read the story.'
            : 'The story could not be read aloud. Please try again.'),
        action: e.code == 'noTelugu' && !kIsWeb
            ? SnackBarAction(
                label: 'Get voice',
                onPressed: () => _voice.installTeluguVoice().ignore())
            : null,
      ));
    } on MissingPluginException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Voice is not included in this build.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final month = widget.month;
    final lines = Planner.instance.stories[month.number - 1];
    return Scaffold(
      body: MugguPage(
        color: month.accent,
        child: ListenableBuilder(
          listenable: _voice,
          builder: (context, _) {
            final reading = _voice.narrating == month.number;
            final started = reading || _voice.sentence > 0;
            final size = 20.0 + 2 * Store.instance.count('story.size');
            return ListView(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 32),
              children: <Widget>[
                Text(month.telugu,
                    textAlign: TextAlign.center, style: body(28, month.deep)),
                Text('The story of ${month.avatar}',
                    textAlign: TextAlign.center,
                    style: title(14, month.deep)),
                const SizedBox(height: 14),
                Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                          backgroundColor: month.deep,
                          foregroundColor: cream),
                      icon: Icon(reading ? Icons.pause : Icons.volume_up),
                      label: Text(
                          reading
                              ? 'Pause'
                              : started
                                  ? 'Continue'
                                  : 'కథ వినండి',
                          style: body(17, cream)),
                      onPressed: () => reading
                          ? _voice.pauseNarration()
                          : _listen(_voice.sentence),
                    ),
                    if (started)
                      IconButton(
                          tooltip: 'Start again',
                          color: month.deep,
                          icon: const Icon(Icons.replay),
                          onPressed: () => _listen(0)),
                    IconButton(
                      tooltip: 'Change text size',
                      color: month.deep,
                      icon: const Icon(Icons.format_size),
                      onPressed: () => setState(() => Store.instance.setCount(
                          'story.size',
                          (Store.instance.count('story.size') + 1) % 5)),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text.rich(
                  TextSpan(children: <InlineSpan>[
                    for (var i = 0; i < lines.length; i++)
                      TextSpan(
                        text: '${lines[i]} ',
                        style: started && i == _voice.sentence
                            ? TextStyle(
                                backgroundColor: gold.withAlpha(150))
                            : null,
                      ),
                  ]),
                  style: body(size, ink).copyWith(height: 1.7),
                ),
                const SizedBox(height: 20),
                Text(month.practice,
                    textAlign: TextAlign.center,
                    style: verse(18, month.deep)),
                TextButton(
                  onPressed: () => open(context, _StoryZoom(month)),
                  child: Text('See the original page',
                      style: body(15, month.deep)),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The story exactly as printed, for checking the typed text against.
class _StoryZoom extends StatelessWidget {
  const _StoryZoom(this.month);
  final MonthInfo month;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: cream,
        appBar: AppBar(
            backgroundColor: month.deep,
            foregroundColor: cream,
            title: Text(month.telugu, style: body(22, cream))),
        body: SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(16),
            child: Image.asset(month.story, color: ink, width: 760),
          ),
        ),
      );
}

class LetterPage extends StatelessWidget {
  const LetterPage(
      {super.key,
      required this.id,
      required this.heading,
      required this.hint,
      required this.color});
  final String id, heading, hint;
  final Color color;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: MugguPage(
          color: color,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 32),
            children: <Widget>[
              Text(heading, style: verse(28, maroon)),
              const SizedBox(height: 12),
              ListenableBuilder(
                listenable: Store.instance,
                builder: (context, _) => SavedField(
                  initial: Store.instance.text(id),
                  hint: hint,
                  minLines: 14,
                  dictate: true,
                  onChanged: (v) => Store.instance.setText(id, v),
                ),
              ),
            ],
          ),
        ),
      );
}

class GoalsPage extends StatefulWidget {
  const GoalsPage({super.key});

  @override
  State<GoalsPage> createState() => _GoalsPageState();
}

class _GoalsPageState extends State<GoalsPage> {
  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: Store.instance, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final store = Store.instance;
    return Scaffold(
      body: MugguPage(
        color: maroon,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 32),
          children: <Widget>[
            Text('2027 goal trackers',
                textAlign: TextAlign.center, style: title(20, maroon)),
            Text('Colour one in every time you show up.',
                textAlign: TextAlign.center, style: verse(15, ink)),
            const SizedBox(height: 16),
            for (var g = 0; g < 12; g++) ...<Widget>[
              SavedField(
                initial: store.text('goal.$g'),
                hint: 'Goal ${g + 1}',
                maxLines: 2,
                onChanged: (v) => store.setText('goal.$g', v),
              ),
              const SizedBox(height: 6),
              GridView.count(
                crossAxisCount: 12,
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                children: <Widget>[
                  for (var i = 0; i < 36; i++)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      // Tapping the last filled circle clears it again.
                      onTap: () => setState(() => store.setCount('goal.$g',
                          store.count('goal.$g') == i + 1 ? i : i + 1)),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i < store.count('goal.$g') ? gold : null,
                          border: Border.all(color: maroon.withAlpha(160)),
                        ),
                      ),
                    ),
                ],
              ),
              const Divider(height: 28),
            ],
          ],
        ),
      ),
    );
  }
}

class YearPage extends StatelessWidget {
  const YearPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: maroon,
        appBar: AppBar(
            backgroundColor: maroon,
            foregroundColor: gold,
            title: Text('2027', style: title(20, gold))),
        body: GridView.extent(
          maxCrossAxisExtent: 220,
          childAspectRatio: .72,
          padding: const EdgeInsets.all(16),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          children: <Widget>[
            for (final m in Planner.instance.months)
              Material(
                color: m.deep,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    side: const BorderSide(color: gold),
                    borderRadius: BorderRadius.circular(10)),
                child: InkWell(
                  onTap: () => open(context, MonthPage(m)),
                  child: Column(children: <Widget>[
                    Expanded(
                        child: Image.asset(m.art,
                            fit: BoxFit.cover, width: double.infinity)),
                    const SizedBox(height: 8),
                    Text(m.name, style: title(15, gold)),
                    Text(m.telugu, style: body(15, cream)),
                    const SizedBox(height: 8),
                  ]),
                ),
              ),
          ],
        ),
      );
}

class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  Future<void> _signOut(BuildContext context) async {
    final sync = Sync.instance;
    final clear = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Sign out'),
        content: const Text(
            'Keep your entries on this device, or remove them? Removing also '
            'deletes voice notes recorded here, which are not saved online. '
            'On a shared computer, choose Remove.'),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Remove')),
          FilledButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
        ],
      ),
    );
    if (clear != null) await sync.signOut(clear: clear);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: MugguPage(
          color: maroon,
          child: ListenableBuilder(
            listenable: Sync.instance,
            builder: (context, _) {
              final sync = Sync.instance;
              final email = sync.email;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 26, 20, 32),
                children: <Widget>[
                  Text('Sync',
                      textAlign: TextAlign.center, style: title(22, maroon)),
                  const SizedBox(height: 14),
                  Text(
                      !sync.available
                          ? sync.message ??
                              'Sync is not set up in this build. Your entries '
                                  'are saved on this device only.'
                          : email == null
                              ? 'Sign in to see the same diary on your phone '
                                  'and in a browser. Without signing in, '
                                  'entries stay on this device.'
                              : 'Signed in as $email',
                      style: body(18, ink)),
                  const SizedBox(height: 8),
                  if (sync.available && email == null)
                    Text(
                        'Synced entries are stored in Google Firebase. Voice '
                        'notes always stay on the device that recorded them.',
                        style: body(15, ink.withAlpha(190))),
                  if (sync.available && email != null)
                    Text(
                        sync.waiting > 0
                            ? '${sync.waiting} changes waiting to upload'
                            : sync.online
                                ? 'Everything is up to date'
                                : 'Offline. Changes will upload later.',
                        style: verse(16, maroon)),
                  if (sync.available && sync.message != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(sync.message!,
                          style: body(16, const Color(0xFFB3261E))),
                    ),
                  const SizedBox(height: 20),
                  if (sync.available)
                    FilledButton(
                      style: FilledButton.styleFrom(
                          backgroundColor: maroon,
                          foregroundColor: cream,
                          padding: const EdgeInsets.all(14)),
                      onPressed: sync.busy
                          ? null
                          : email == null
                              ? sync.signIn
                              : () => _signOut(context),
                      child: Text(
                          sync.busy
                              ? 'Please wait'
                              : email == null
                                  ? 'Sign in with Google'
                                  : 'Sign out',
                          style: body(18, cream)),
                    ),
                ],
              );
            },
          ),
        ),
      );
}
