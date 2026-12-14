import 'dart:async';
import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'alerts.dart';
import 'session.dart';

const ink = Color(0xff173552),
    blue = Color(0xff3856b5),
    mint = Color(0xff08796e);
int now() => DateTime.now().millisecondsSinceEpoch;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final alerts = Alerts();
  await alerts.init();
  SharedPreferences? prefs;
  Session session;
  try {
    prefs = await SharedPreferences.getInstance();
    session = Session.restore(prefs.getString('session.v1'));
  } catch (_) {
    session = Session();
  }
  runApp(Hitokoma(session, alerts, prefs));
}

class Hitokoma extends StatelessWidget {
  const Hitokoma(this.session, this.alerts, this.prefs, {super.key});
  final Session session;
  final Alerts alerts;
  final SharedPreferences? prefs;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'ひとコマ',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: blue),
      useMaterial3: true,
    ),
    home: TimerPage(session, alerts, prefs),
  );
}

class TimerPage extends StatefulWidget {
  const TimerPage(this.session, this.alerts, this.prefs, {super.key});
  final Session session;
  final Alerts alerts;
  final SharedPreferences? prefs;
  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with WidgetsBindingObserver {
  Session get s => widget.session;
  late Timer timer;
  int seconds = 0;
  bool writeFailed = false;
  Future<void> writes = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    writeFailed = widget.prefs == null;
    s.advance(now());
    save();
    timer = Timer.periodic(const Duration(milliseconds: 200), (_) => tick());
  }

  @override
  void dispose() {
    timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) tick();
  }

  int remaining() => (s.left(now()) + 999) ~/ 1000;

  void save({bool notify = true, bool request = false}) {
    seconds = remaining();
    final snapshot = s.save();
    final prefs = widget.prefs;
    if (prefs != null) {
      writes = writes.then((_) async {
        bool ok;
        try {
          ok = await prefs.setString('session.v1', snapshot);
        } catch (_) {
          ok = false;
        }
        if (mounted && writeFailed == ok) setState(() => writeFailed = !ok);
      });
    }
    if (notify) {
      widget.alerts.sync(s.deadline, s.phase.label, s.sound, request: request);
    }
  }

  bool tick() {
    final end = s.deadline;
    if (end == null) return false;
    if (s.advance(now())) {
      widget.alerts.finish(end, s.finished!.label, s.sound);
      setState(() => save(notify: false));
      return true;
    }
    final value = remaining();
    if (seconds != value) setState(() => seconds = value);
    return false;
  }

  void action({bool reset = false}) {
    if (tick()) return;
    setState(() {
      if (reset) {
        s.reset();
      } else if (s.running) {
        s.pause(now());
      } else {
        s.start(now());
      }
      save(request: s.running);
    });
  }

  Future<void> settings() async {
    final values = [...s.minutes];
    bool sound = s.sound;
    final apply = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'タイマー設定',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 8),
                const Text('時間の変更は、次に始めるコマから反映されます。'),
                const SizedBox(height: 12),
                for (final p in Phase.values)
                  Row(
                    children: [
                      Expanded(child: Text(p.label)),
                      IconButton(
                        tooltip: '${p.label}を1分短く',
                        onPressed: values[p.index] <= 1
                            ? null
                            : () => update(() => values[p.index]--),
                        icon: const Icon(Icons.remove_circle_outline),
                      ),
                      SizedBox(
                        width: 68,
                        child: Center(child: Text('${values[p.index]} 分')),
                      ),
                      IconButton(
                        tooltip: '${p.label}を1分長く',
                        onPressed: values[p.index] >= 180
                            ? null
                            : () => update(() => values[p.index]++),
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('終了音'),
                  value: sound,
                  onChanged: (v) => update(() => sound = v),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    child: const Text('保存する'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (apply == true && mounted) {
      tick();
      setState(() {
        s.minutes = values;
        s.sound = sound;
        save();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final focus = s.phase == Phase.focus;
    final accent = focus ? blue : mint;
    final label = s.running
        ? '一時停止'
        : s.paused
        ? '再開'
        : '${s.phase.label}を始める';
    final clock =
        '${(seconds ~/ 60).toString().padLeft(2, "0")}:${(seconds % 60).toString().padLeft(2, "0")}';
    final bg = focus ? const Color(0xfff2f4ff) : const Color(0xffe9f8f2);
    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final size = math
                .min(
                  box.maxWidth - 52,
                  (box.maxHeight - 335).clamp(208.0, 358.0),
                )
                .clamp(148.0, 358.0);
            return SingleChildScrollView(
              child: Center(
                child: Container(
                  constraints: BoxConstraints(
                    maxWidth: 466,
                    minHeight: box.maxHeight,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            color: Color(0xffd5941a),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'ひとコマ',
                              style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: ink,
                              ),
                            ),
                          ),
                          IconButton(
                            tooltip: '設定',
                            onPressed: settings,
                            icon: const Icon(Icons.tune_rounded, color: ink),
                          ),
                        ],
                      ),
                      if (writeFailed) const Text('この端末に保存できません。終了すると記録が消えます。'),
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          s.finished != null
                              ? '${s.finished!.label}が終わりました'
                              : s.paused
                              ? '${s.phase.label}を一時停止中'
                              : s.phase.label,
                          style: TextStyle(
                            fontSize: 21,
                            color: accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox.square(
                        dimension: size,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Positioned.fill(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: accent.withValues(alpha: 0.09),
                                      blurRadius: 30,
                                      offset: const Offset(0, 12),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Positioned.fill(
                              child: CircularProgressIndicator(
                                value: (seconds * 1000 / s.total).clamp(0, 1),
                                strokeCap: StrokeCap.round,
                                color: accent,
                                backgroundColor: accent.withValues(alpha: 0.12),
                                strokeWidth: 8,
                              ),
                            ),
                            Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Image.asset(
                                  'assets/hoshiguga/idle.png',
                                  height: size * .35,
                                  semanticLabel: 'ほしぐが',
                                  errorBuilder: (_, _, _) => Icon(
                                    Icons.star_rounded,
                                    color: Colors.amber,
                                    size: size * .3,
                                  ),
                                ),
                                SizedBox(
                                  width: size * .77,
                                  height: size * .26,
                                  child: FittedBox(
                                    child: Text(
                                      clock,
                                      style: const TextStyle(
                                        fontSize: 72,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: -2,
                                        color: ink,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Text(
                                  s.phase.label,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: accent,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        '${s.round} / 4 コマ',
                        style: const TextStyle(
                          color: ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 9),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(
                          4,
                          (i) => Container(
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            width: 34,
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              color: i < s.round - (focus ? 1 : 0)
                                  ? const Color(0xffffb740)
                                  : i == s.round - 1
                                  ? accent
                                  : accent.withValues(alpha: .16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 62,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                          ),
                          onPressed: () => action(),
                          icon: Icon(
                            s.running
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            size: 30,
                          ),
                          label: Text(
                            label,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: s.paused || s.running
                            ? () => action(reset: true)
                            : null,
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text('リセット'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
