import 'dart:convert';

enum Phase {
  focus('集中'),
  shortBreak('短い休憩'),
  longBreak('長い休憩');

  const Phase(this.label);
  final String label;
}

class Session {
  List<int> minutes = [30, 5, 15];
  bool sound = true;
  Phase phase = Phase.focus;
  Phase? finished;
  int round = 1;
  int? deadline, pausedMs;
  int? durationMs;

  bool get running => deadline != null;
  bool get paused => pausedMs != null;
  int get total => durationMs ?? minutes[phase.index] * 60000;
  int left(int now) =>
      deadline == null ? pausedMs ?? total : (deadline! - now).clamp(0, total);

  void start(int now) {
    if (running) return;
    finished = null;
    durationMs = total;
    deadline = now + (pausedMs ?? total);
    pausedMs = null;
  }

  void pause(int now) {
    if (!running || advance(now)) return;
    pausedMs = left(now);
    deadline = null;
  }

  void reset() {
    deadline = pausedMs = durationMs = null;
    finished = null;
  }

  // Consume each deadline once. The next phase waits for an explicit start.
  bool advance(int now) {
    if (!running || now < deadline!) return false;
    reset();
    finished = phase;
    if (phase == Phase.focus) {
      phase = round == 4 ? Phase.longBreak : Phase.shortBreak;
    } else {
      round = round % 4 + 1;
      phase = Phase.focus;
    }
    return true;
  }

  String save() => jsonEncode({
    'minutes': minutes,
    'sound': sound,
    'phase': phase.index,
    'round': round,
    'finished': finished?.index,
    'deadline': deadline,
    'paused': pausedMs,
    'duration': durationMs,
  });

  Session();
  factory Session.restore(String? raw) {
    if (raw == null) return Session();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final s = Session()
        ..minutes = List<int>.from(map['minutes'])
        ..sound = map['sound']
        ..round = map['round']
        ..phase = Phase.values[map['phase']]
        ..finished = map['finished'] == null
            ? null
            : Phase.values[map['finished']]
        ..deadline = map['deadline']
        ..pausedMs = map['paused']
        ..durationMs = map['duration'];
      if (s.minutes.length != 3 ||
          s.minutes.any((m) => m < 1 || m > 180) ||
          s.round < 1 ||
          s.round > 4 ||
          s.running && s.paused ||
          (s.running || s.paused) != (s.durationMs != null) ||
          s.total < 60000 ||
          s.total > 10800000 ||
          s.paused && (s.pausedMs! <= 0 || s.pausedMs! > s.total)) {
        return Session();
      }
      return s;
    } catch (_) {
      return Session();
    }
  }
}
