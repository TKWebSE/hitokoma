# ひとコマ

ほしぐがと一緒に、集中を1タップで始めるポモドーロタイマーです。対応OSは Windows・Android・iOS です。

<img src="assets/hoshiguga/idle.png" alt="星を抱くほしぐが" width="144">

## 使い方

「集中を始める」で30分の計測を開始します。集中後は5分、4回目は15分の休憩を案内します。次の工程はボタンを押すまで始まりません。リセットは現在の計測だけを取り消します。

右上の設定から各時間を1〜180分の範囲で調整できます。時間の変更は次の計測から、終了音の変更は現在の計測にも反映されます。設定・コマ数・計測状態は端末内に保存します。日付でリセットしません。

[要件定義書](docs/requirements.md) に沿った初期実装です。Flutterを使用し、ほしぐがは既存の1枚を表示します。追加の画像は準備中です。

## 開発

Flutter 3.50.3 / Dart 3.14.3 で開発。プロジェクト直下で実行します。

```sh
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d windows
```

Android・iOSは最後のコマンドで接続先のデバイスIDを指定します。WindowsはVisual Studio 2022のC++デスクトップ開発環境とプラグイン用のシンボリックリンク作成権限、AndroidはAndroid SDK、iOSはmacOSとXcodeが必要です。アプリIDは開発用の jp.tkwebse.hitokoma です。配布署名は未設定です。

## ビルドと配布

APK・IPA・Windows版ZIPは生成物なのでGit管理から除外します。

- Android は `flutter build apk --release` で `build/app/outputs/flutter-apk/app-release.apk` を作成します。現在はテスト用の署名です。
- Windows と iOS は GitHub Actions の「Windows and iOS builds」で「Run workflow」を選んで作成します。実行結果の Artifacts から7日間ダウンロードできます。
- Windows はダウンロードしたアーカイブ内の `hitokoma-windows.zip` も展開し、DLL と data フォルダを同じ場所に置いたまま `hitokoma.exe` を起動します。通知登録が制限されている環境で起動直後に終了する場合は、同じフォルダの `start-without-notifications.cmd` を使ってください。通知の初期化を省き、画面で終了を確認できます。
- iOS の `hitokoma-ios-unsigned.ipa` は未署名です。iPhone に直接インストールできません。実機で試すには Mac の Xcode で `ios/Runner.xcworkspace` を開き、署名用の Team とプロビジョニングを設定してビルドします。

## 検証状況

タイマーの単体テストと画面操作テストを用意しています。実機での通知は未検証です。

- Windows はプロセスが動いている間に終了を通知します。アプリを終了した場合は次回起動時に終了状態を表示します。
- Android・iOS は開始時に通知許可を求め、計測中の終了通知を予約します。Android は正確な予約が許可されない場合、OSの省電力制御などにより通知が遅れることがあります。
- 通知が使えなくても画面上で終了を確認できます。音の再生は端末設定にも依存します。

各OSで通知許可・拒否、音のオン・オフ、画面ロック、停止と再開、期限をまたいだ復帰、二重通知の有無を確認してから配布してください。
