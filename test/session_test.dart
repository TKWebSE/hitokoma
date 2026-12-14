import 'package:flutter_test/flutter_test.dart';
import 'package:hitokoma/session.dart';

void main() {
  test('日付をまたいで期限後に復元しても完了は一度のみ', () {
    final start = DateTime(2026, 12, 14, 23, 50).millisecondsSinceEpoch;
    final s = Session()..start(start);
    expect(s.left(start + 600000), 1200000);
    final restored = Session.restore(s.save());
    expect(restored.advance(start + 1800000), isTrue);
    expect(restored.phase, Phase.shortBreak);
    expect(restored.running, isFalse);
    final again = Session.restore(restored.save());
    expect(again.advance(start + 86400000), isFalse);
    expect(again.finished, Phase.focus);
    expect(again.round, 1);
  });
  test('一時停止中の変更は現在の計測に影響せず、再開後も維持', () {
    final s = Session()
      ..start(0)
      ..pause(10000);
    s.minutes = [1, 2, 3];
    final restored = Session.restore(s.save());
    expect(restored.left(300000), 1790000);
    restored.start(400000);
    expect(restored.deadline, 2190000);
    restored.start(500000);
    expect(restored.deadline, 2190000);
    expect(restored.advance(2190000), isTrue);
    expect(restored.total, 120000);
  });
  test('リセットで完了数は増えず古い期限も無効', () {
    final s = Session()
      ..start(0)
      ..reset();
    expect(Session.restore(s.save()).advance(1800000), isFalse);
    expect(s.phase, Phase.focus);
    expect(s.round, 1);
  });
  test('2周期の短い休憩と長い休憩、次の工程は手動開始', () {
    final s = Session();
    for (int i = 0; i < 8; i++) {
      expect(s.phase, Phase.focus);
      expect(s.round, i % 4 + 1);
      expect(s.running, isFalse);
      s.start(0);
      expect(s.advance(1800000), isTrue);
      expect(s.running, isFalse);
      expect(s.total, i % 4 == 3 ? 900000 : 300000);
      s.start(1800000);
      expect(s.advance(s.deadline!), isTrue);
    }
    expect(s.round, 1);
  });
  test('壊れた保存データは既定値に戻す', () {
    expect(Session.restore('{').total, 1800000);
  });
}
