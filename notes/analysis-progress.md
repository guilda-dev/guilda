# 解析の進捗表示 (Progress)

基準: ブランチ `feature/analysis-progress-default`(`refactor/design-alignment` の f8c20aaf から分岐)、2026-11-16。

## 背景

既定の設定では、解析を始めてからしばらく何も表示されず、実行中かどうかが分からなかった。既定で進捗を表示し、設定で止められるようにした。

## 決定事項

- 潮流計算・入力固定の潮流計算・最適潮流計算・連続潮流計算に `Progress`(`"none"|"disp"|"dialog"`、既定 `"dialog"`、`true`/`false` は `"dialog"`/`"none"`)を加えた。`simulate` の `TimeSimulation.Progress` と同じ形。設定は `PowerFlowCalculation`・`OptimalPowerFlow`・`ContinuationPowerFlow` の各セクションの `Progress`(`FromLogical` あり)。
- `Verbose` は従来どおりコマンドウィンドウへの詳細表示で、既定 `false` のまま。
- ダイアログは実行が 0.5 秒以上続いたときだけ開く(短い計算でちらつかない)。終了時とエラー時に `onCleanup` で閉じる。
- GUILDA アプリ(`GUILDA.launch_gui`)の画面(Tag `"GUILDA:app"`)が見えていれば、その `uiprogressdlg` に表示する。なければ `waitbar`。
- `matlab -batch` では `"dialog"` は何も表示しない(テストでダイアログが開かない)。
- 内部の呼び出しは `Progress="none"`: `initialize`(呼び出しで `Progress` を渡したときはそれを使う)、入力固定の潮流計算の初期点の潮流計算、安定度制約付き OPF の潮流計算(`stability_point`)。安定度制約付き OPF は外側の反復だけを表示し、内側の OPF は `"none"`。

## 実装

- `ProgressODE` を `ProgressGUILDA` に改名・一般化した(`_auxiliary/@ProgressGUILDA`)。追加: メソッド `update(s_text, r_fraction)`、プロパティ `s_title`・`s_text`・`r_fraction`・`t_draw`・`n_draw`・`h_timer`。コンストラクターは `ProgressGUILDA(mode, s_title, t_simulate, timelimit)`。`"dialog"` では timer(開始 0.5 秒、間隔 0.25 秒)がダイアログを開き、新しい表示がない間もバーを動かす(MATLAB のコードの実行中も timer は割り込める: 実測でループ中 0.59 秒に発火)。
- `simulateFcn_mustBeProgress` を共有の検証関数 `mustBeProgress`(`@PowerNetwork/private`)に改名した。
- 解析の関数(`simulate` と 4 つの関数)は、データを集める前に `ProgressGUILDA` を作り、`sct_options.Progress` にそのオブジェクトを入れてソルバーに渡す。ソルバー(`SolverODE`・`SolverPF`・`SolverCPF`・`SolverOPF`)は、オブジェクトならそれを使い、モード文字列なら自分で作る(フィールドがなければ `"none"`)。
- `simulate` のダイアログは `build_simulation_data` の前から表示する。実測(IEEE68bus、2 秒のシナリオ)では `build_simulation_data` が約 1.1 秒、全体が約 3.7 秒で、以前は積分が始まるまでダイアログが出なかった。
- 潮流計算は Method クラスの `f_iter` に `update` を入れる(`PlotFcn` と併用時は両方を呼ぶ)。`MethodBase.f_iter` のアクセスに `?PowerNetwork` を加えた(`calculate_fixed_input_powerflow` が設定するため)。
- OPF は `fmincon` の反復記録の `OutputFcn`(`record`)から更新する。`linprog`/`quadprog` はソルバー名だけを表示する。

## 未確認・残り

- アプリの中のダイアログは `uiprogressdlg` が作られることをコードで確認した。`exportapp` はダイアログを写さないため、画面の画像は未取得。
- `DrawerGUILDA.run_code` の `Progress` メッセージ(不定の `uiprogressdlg`)と解析のダイアログが同時に出る場合の見え方は未確認。解析タブ(別ブランチ)では解析のコードに `run_code` の `Progress` を付けなくてよい。

## ダイアログが閉じない不具合の修正(2026-12-10、`fix/cpf-progress-close`)

- 症状: MATLAB Online R2026b で `net.calculate_continuation_powerflow(LoadBus="B005")`(IEEE9bus)の後に waitbar「Continuation power flow」が残った。R2026a(macOS、`-nodesktop`)でも再現した(修正前 18 回中 3 回)。
- 原因: 解析の `update` とタイマーの両方がダイアログを開いていた。タイマーは解析のコードのどの文の間にも割り込める(実測: `drawnow` のない 2 秒のループで 0.1 秒間隔のタイマーが 19 回実行)。一方が「まだ開いていない」と判定してから `waitbar` を作り終えるまでにもう一方が開くと、waitbar が 2 つでき、`obj.dialog` にはどちらか 1 つしか残らない。`delete` はそれだけを閉じ、もう 1 つが残った。waitbar の作成が遅い環境(MATLAB Online)ほど起きやすい。デバッグ出力で 2 つ目の waitbar が入れ子に作られることを確認した。
- 修正: ダイアログを開いて描くのはタイマー(private メソッド `draw_dialog`)だけにした。`update` は `"dialog"` では文字と割合を覚えるだけ。タイマーは自分には割り込まない(`fixedSpacing`)ので、開くのは 1 回だけになる。`delete` がタイマーを止めた後に遅れて実行されたコールバックは何も描かない。表示の更新は 0.25 秒ごと(以前は解析からの `update` で最短 0.1 秒ごと)。使わなくなったプロパティ `t_draw` を削除した。
- 最初の案(開いている間 `dialog` に印を置く)では、判定と印の間にもタイマーが割り込めるため、21 回中 1 回残った。
- テスト: `test_F134_progress_dialog_close`(分類 cpf)。ウィンドウを表示できない `-batch` ではダイアログの節が SKIP になる。`-nodesktop` で実行し、修正前のコードでは失敗(waitbar 2 つ)、修正後は成功することを確認した。
- 未確認: MATLAB Online での確認(マージ後にコーディネーターが確認する)。

## 段階つきの進捗ダイアログ(2026-12-13、`feature/progress-dialog`)

- 背景: ユーザーにとって、0.5 秒後に開くダイアログ、割合の分からないときに満ちては戻るバー(`mod(n_draw,20)/20`)、文が切れる `waitbar` がストレスだった。ユーザーと決めた方針: 時間で開くダイアログ(timer、0.5 秒、動き続けるバー、waitbar)を廃止し、解析と書き出しで共通のダイアログクラスを作る。バーは測った量(ステップ数、時刻、閾値までの距離)だけで進み、一定速度や循環の表示はしない。文は必ず収める。
- 新クラス `DrawerProgressDialog`(`_auxiliary/@DrawerProgressDialog`): 作ると同時に開き、`delete` で閉じる。公開 API は `DrawerProgressDialog(s_title, sv_stage, Weights=rv)`、`set_stage(k, s_detail)`、`update(r_fraction, s_detail)`、`delete`。読み取り専用の状態 `s_title`・`sv_stage`・`rv_weight`・`i_stage`・`r_fraction`・`r_value`・`s_detail`。
  - 表示は「Stage k/n: 段階名」、詳細(複数行可)、バーと百分率。バーの値は「前の段階の重みの和 + 今の段階の重み × 割合」で、1 回の実行の中では最大値を保つ(戻らない)。NaN は位置を変えない。測れない段階は次の段階まで開始位置に留まる。
  - 文は折り返し、高さを文に合わせて広げる(実行中は縮めない)。uilabel は文の大きさを測れないので、文字幅を多めに見積もって行数を数える(private `count_lines`。全角は 2 文字分)。
  - アプリ(Tag `"GUILDA:app"` の見える図)の中では、アプリの窓の中央に置く `uipanel`。`uiprogressdlg` は使わない(`exportapp` に写らず長文の確認ができないため、外と同じ部品にした)。外では小さな `uifigure`(Tag `"GUILDA:DrawerProgressDialog"`)。
  - 再描画は、段階の開始とバーが 1 ピクセル動いたときはすぐ、詳細の文だけの変化は 0.05 秒に 1 回まで(`drawnow limitrate`)。毎反復呼んでも軽い(1000 回で約 0.16 秒)。`-batch` やウィンドウなしでは描かず、状態だけ持つ。
- `ProgressGUILDA`: timer・`draw_dialog`・`n_draw`・`h_timer`・`s_text`・waitbar を削除。`"dialog"` は `DrawerProgressDialog` に任せる。コンストラクターに `Stages`・`Weights`(既定は 1 段階 `"Calculation"`)、メソッド `set_stage(k, s_detail)` と `update(r_fraction, s_detail)` を加えた。`update(s_text, r_fraction)`(文字が先)は PF/OPF/CPF のための古い形として残す(割合を省くと NaN = 動かさない)。`"disp"` は段階の行と詳細の行を表示する。`phase` は公開プロパティにし、`SolverODE.solve` が区間ごとに設定する(以前は OutputFcn の `init` で数えていたため、SampleTime では数えられなかった)。`Events` も `"dialog"` で時刻を表示する(SampleTime では OutputFcn が呼ばれないため)。
- `simulate`: 段階は Preparing(測らない)→ Integration(割合 (t − t0)/(tend − t0)、詳細 `t = ... s / ... s (phase p)`)→ Building the result、重み [0.1, 0.8, 0.1]。IEEE68bus 10 秒で表示値が単調に増えることを確かめた(0 → 10 → ... → 90 %、結果の作成中は 90 %)。
- 設定: 4 つの解析の `Progress` の説明から「0.5 秒」を除いた。新しいセクション `Export`(`DefaultExport.json`、`ReportProgress`・`VideoProgress`・`NetworkProgress`・`ResultProgress`、none|disp|dialog、既定 dialog)。書き出しのメソッドへの配線はまだ(別セッション C)。
- 残り: PF/OPF/CPF の段階と測る量(セッション B)、書き出しと GUI(`DrawerGUILDA.run_code` の不定の `uiprogressdlg` を含む、セッション C)。
- 注意: MATLAB を起動してから最初の図を開くときは 5〜6 秒かかる(`waitbar` でも同じ、`-nodesktop` で計測)。以前は 0.5 秒未満の計算ではダイアログを開かなかったので、起動直後の短い潮流計算で初めてこの時間が見えるようになる。
