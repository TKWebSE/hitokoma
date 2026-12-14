#!/usr/bin/env bash
# 要件書と README に Issue #1 の決定事項が反映されているかを確かめるテスト。
# 依存を増やさないため、bash と grep だけで動かす。
# 実行方法: bash tests/docs_test.sh （リポジトリ直下で実行）

set -u

# 失敗した確認の数。最後にこの値で終了コードを決める。
failures=0

# ファイルに指定の文字列が含まれることを確かめる。
# 引数: 1=ファイル, 2=探す文字列, 3=確認内容の説明
expect_contains() {
  if grep -qF -- "$2" "$1"; then
    echo "ok   - $3"
  else
    echo "FAIL - $3（$1 に「$2」がない）"
    failures=$((failures + 1))
  fi
}

# ファイルに指定の文字列が含まれないことを確かめる。
# 引数: 1=ファイル, 2=含まれてはいけない文字列, 3=確認内容の説明
expect_not_contains() {
  if grep -qF -- "$2" "$1"; then
    echo "FAIL - $3（$1 に「$2」が残っている）"
    failures=$((failures + 1))
  else
    echo "ok   - $3"
  fi
}

req=docs/requirements.md
readme=README.md

# 完了条件1: 対応OSを明記し、対応環境未定の記述を更新する
expect_contains     "$req"    "Windows・Android・iOS を対象とする" "要件書に対応OSを明記"
expect_contains     "$readme" "対応OSは Windows・Android・iOS"     "README に対応OSを明記"
expect_not_contains "$req"    "初回の対応環境"                     "要件書から対応環境未定の記述を削除"
expect_not_contains "$readme" "対応環境は未定"                     "README から対応環境未定の記述を削除"

# 完了条件2: 日付変更でリセットしない例を記載する
expect_contains "$req" "日付が変わっても残り時間やコマ数をリセットしない" "要件書に日付変更時の扱いを記載"
expect_contains "$req" "例：23:50"                                         "要件書に日付変更の例を記載"

# 完了条件3: 画像は準備中とし、未決事項を区別する
expect_contains "$req"    "画像は準備中"   "要件書に画像準備中を記載"
expect_contains "$readme" "画像は準備中"   "README に画像準備中を記載"
expect_contains "$req"    "- 演出："       "未決事項に演出を個別に記載"
expect_contains "$req"    "- 配布方法："   "未決事項に配布方法を個別に記載"
expect_contains "$req"    "- 技術構成："   "未決事項に技術構成を個別に記載"

# README から参照している画像が実在すること
expect_contains "$readme" "assets/hoshiguga/idle.png" "README がほしぐがの画像を参照"
if [ -f assets/hoshiguga/idle.png ]; then
  echo "ok   - ほしぐがの画像ファイルが存在"
else
  echo "FAIL - assets/hoshiguga/idle.png がない"
  failures=$((failures + 1))
fi

if [ "$failures" -ne 0 ]; then
  echo "$failures 件失敗"
  exit 1
fi
echo "すべて成功"
