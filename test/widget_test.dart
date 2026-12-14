import 'dart:ui';
import 'package:flutter_test/flutter_test.dart';
import 'package:hitokoma/main.dart';
import 'package:hitokoma/session.dart';
import 'package:hitokoma/alerts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('小さい画面でも期限後に休憩を手動で始められる', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = Session()..start(0);
    await tester.pumpWidget(
      Hitokoma(s, Alerts(), await SharedPreferences.getInstance()),
    );
    await tester.pumpAndSettle();
    expect(find.text('集中が終わりました'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);
    expect(s.running, isFalse);
    final button = find.text('短い休憩を始める');
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(s.running, isTrue);
    expect(s.phase, Phase.shortBreak);
  });
  testWidgets('1タップで開始し、停止・設定・再開・リセットができる', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final s = Session();
    await tester.pumpWidget(Hitokoma(s, Alerts(), prefs));
    expect(find.text('30:00'), findsOneWidget);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('集中を始める');
    expect(s.running, isTrue);
    await tap('一時停止');
    expect(s.paused, isTrue);
    await tester.tap(find.byTooltip('設定'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('集中を1分短く'));
    await tester.pumpAndSettle();
    await tap('保存する');
    expect(s.total, 1800000);
    await tap('再開');
    await tap('リセット');
    expect(find.text('29:00'), findsOneWidget);
    expect(Session.restore(prefs.getString('session.v1')).minutes.first, 29);
  });
}
