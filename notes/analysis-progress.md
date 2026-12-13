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

## 潮流計算・最適潮流計算・連続潮流計算の段階と測る量(2026-12-13、`feature/progress-meter-pf`)

- 方針(ユーザーと決定): 各解析が段階を宣言し、段階の中では測った量だけでバーを進める。詳細の文には測った量を出す。バーは戻らない(ProgressGUILDA/DrawerProgressDialog が最大値を保つ)。
- 潮流計算(`calculate_powerflow`、`SolverPF.solve`): Preparing(測らない)→ Iteration → Building the result、重み [0.1, 0.8, 0.1]。Iteration の割合は max( log(r_ref/r)/log(r_ref/Tol), k/MaxIteration ) を [0,1] に丸めたもの。r は収束判定の残差(最大 |F|)、r_ref = max(r0, r)(r0 は開始時の残差。開始時より大きい残差は 0 になり、バーは留まる)。r ≤ Tol で 1。詳細は `<Solver>: iteration k, residual r (tolerance Tol)`。
  - 残差は Method クラスの `f_iter` には渡らないので、`SolverPF.solve` の f_iter(private `iteration_meter`)が反復点 x から `power_equation` の残差で計算する(Method クラスと f_iter の形は変えない)。gradient と dynamic の収束判定(最大 |dP|・|dQ|)は、固定する角度・電圧が設定値のままなので同じ値になる。
  - 計算は "init"・"done" と、"iter" では 0.05 秒に 1 回まで(gradient のように反復が多く安いときに遅くしないため。"disp" の行もそれだけになる)。
  - dynamic(MethodDynamic、仮想時間)は同じ残差を使い、ステップ側は仮想時間 / 上限 1e4。
  - WarmStart の解が収束せず平坦な初期値から解き直すときは Iteration を始め直す(バーは戻らない)。
- 入力固定の潮流計算(`calculate_fixed_input_powerflow`): 同じ 3 段階、重み [0.2, 0.7, 0.1]、題名を "Fixed-input power flow" にした。割合は同じ式(残差は f_F の最大 |F|、local 関数 `show_iteration`)。反復が少ないので間引かない。
- 最適潮流計算(`calculate_optimal_powerflow`、`SolverOPF.solve`): Building the problem → Solving → Building the result、重み [0.15, 0.75, 0.1]。
  - fmincon: OutputFcn(`record`)で、停止判定と同じ相対量を測る。相対 1 次最適性 = firstorderopt / max(1, ‖∇f(x)‖∞)(その反復点の勾配)、相対制約違反 = constrviolation / max(1, 開始時の制約違反)。実測(IEEE14bus): fmincon の停止メッセージの値と一致(4.425e-07、1.8465e-13)。絶対値の firstorderopt は停止時でも 1.8e-3 で、絶対値では許容誤差に届かない。割合は 2 つの対数距離の遅い方と k/MaxIterations の大きい方。詳細は 2 行(反復とコスト、2 つの相対量と許容誤差)。
  - linprog/quadprog: 反復の情報がないので Solving は開始位置のまま(詳細 "... with quadprog (no iteration information until it ends)")。
  - 安定度制約付き OPF: 第 2 段階を "Stability iterations" にし、外側の反復 it/StabilityMaxIteration で測る(各反復の開始で (it−1)/N、固有値の確認後に it/N、詳細に最小減衰比・最大実部と設定した上限だけ)。内側の OPF は "none" のまま。Building the result の詳細はメッセージの 1 行目と最後の外側反復の行。
- 連続潮流計算(`calculate_continuation_powerflow`、`SolverCPF.solve`): Searching the nose → Searching the low-voltage solution → Building the result、重み [0.45, 0.45, 0.1]。段階名に "Step 1/2:" は付けない(ダイアログが "Stage k/n:" を付けるため)。
  - 鼻まで: 1 − σmin/σmin0(`stability_index` が毎ステップ計算する `rv_sigma`)。詳細 `step k, load factor 1+λ = …` と σmin(開始時の値と、鼻で 0)。
  - λ が初めて減ったら鼻を越えたとして第 2 段階: 1 − λ/λmax(λ が 0 に戻ると 1)。詳細 `step k, load factor 1+λ = … (nose 1+λ = …)`。
  - 限界・MaxIteration・PlotFcn で止まったときは、そのまま Building the result に進み、詳細に output.message(理由)を出す。終わりに update(1)。
  - 注意(実測、IEEE14bus、LoadBus B009・B014): σmin は初めゆっくり、鼻の近くで速く減る(185 ステップ中 90 ステップで 0.546→0.467、割合 14%。150 ステップで 37%、鼻の直前で約 79%)。測った量どおりだが、第 1 段階の後半でバーが速くなる。
- `ProgressGUILDA.update` の古い形 `update(s_text, r_fraction)` を削除した。`r_fraction` は `{mustBeNumeric}` で、文字を渡すとエラーになる(以前の形の呼び出しが黙って別の意味にならない)。
- 終わりの扱い: 各解析は Building the result の最後で `update(1)` を呼び、バーは 100% で閉じる。
- テスト(guilda-verification): `test_F145_progress_meter`(分類 powerflow・opf・cpf)。記録用の `DebugScript.helper.ProgressRecorder`(ProgressGUILDA の派生、DrawerProgressDialog の `r_value` を毎回記録)をソルバーに渡し、値が減らず段階の終わりまで進むことを確かめる。解析全体の段階の順序は `Progress="disp"` の表示で確かめる。F144 は新しい形に合わせ、古い形がエラーになることを確かめる。
- 目視: `-nodesktop` で CPF(鼻の手前・鼻の後)と OPF(fmincon の 2 行の詳細)のダイアログを `exportapp` で確認した。長い詳細は折り返して収まる。
- 残り・未確認: 解析関数の `Progress` オプションはモードだけを受け付ける(ソルバーは ProgressGUILDA も受け付ける)。解析全体での値の記録はテストできないため、ソルバー単位の記録と "disp" の表示で確かめている。アプリの中のパネル表示は未確認。

## 書き出しと GUI の進捗表示(2026-12-13、`feature/progress-export`)

- 各書き出しに `Progress`(none|disp|dialog、true/false は dialog/none)を加えた。既定は `GUILDA.config("Export", "<Key>Progress")`、呼び出しの値が優先。段階を宣言した `ProgressGUILDA` を作り、`onCleanup` で消す(エラーでも閉じる)。更新は新しい形 `prog.update(r_fraction, detail)` だけを使う。測れない部分は段階の開始位置に留まる。
- `net.export_report`(`ReportProgress`): Checking the network(validate など、測らない)→ Network diagram(2 枚 × 30 フレーム、`image 1 of 2: frame 12 of 30`)→ Model cards(`card 3 of 12: <key>`)→ Signal connections(測らない)→ Inputs and outputs(`table 5 of 40: <tag>`)→ Writing the page(測らない)。重みは単位数 × 1 単位の時間 [s] の目安: Checking 4 + 0.15 × 要素数、フレーム 0.2、カード 0.5 + 0.25 × キー数、接続図 1 + 0.04 × 要素数、表 0.4、ページ 0.1。実測(他の MATLAB の負荷が高い状態、ダイアログの百分率をタイマーで読んだ): IEEE68bus 全体 92 秒(Checking 19 秒、図 16 秒、カード 2 秒、接続図 6 秒、入出力 44 秒)、Tutorial10bus 31 秒(8.5 / 7 / 3.4 / 2.1 / 9.7 秒)。どちらもバーは単調に増えた。フォルダの検査で止まるときはダイアログを開かない。
- `export_video`(`VideoProgress`): Preparing → Frames(`frame 230 of 400`)→ Closing the file(`close(vw)` を明示的に実行してから閉じる)。重み [0.05, 0.9, 0.05]。
- `net.export`(`NetworkProgress`): Preparing(古いフォルダの削除、制御器の収集)→ Writing files。単位は network/bus/branch の表、部品のキー、ローカル制御器のキー、グローバル制御器のキー、シナリオ、クラスファイル(`file 3 of 9: component/<key>`)。`write_controllers` と `write_scenarios` は書いた数を返す。
- 結果の書き出し(`ResultProgress`): ResultPF の表・ResultOPF・ResultCPF は 1 段階 Writing the file(writetable は測れないので、終わりに `file 1 of 1: <name>`)。ResultPF の JSON は Building the history(`bus k of n`)→ Writing the file。ResultODE は Building the table(CSV: `bus k of n`)→ Writing the file(MAT は第 2 段階だけ)。ResultBase.export の help に Progress を書いた。
- GUI: `DrawerGUILDA.run_code` の不定の `uiprogressdlg` を `DrawerProgressDialog`(アプリの窓の中のパネル)に替えた。段階は Running the code(メッセージとコード、測らない)→ Updating the app。履歴の `run` の最後の `Changed` で `on_history_changed` が main layout を作るので、その前に第 2 段階を始めるため、private プロパティ `progress` に実行中のダイアログを置き、`on_history_changed` が `set_stage(2)` を呼ぶ。重み [0.7, 0.3]。
- Result の書き出しと `export_video` は `mustBeProgress`(`@PowerNetwork/private`)を使えないので、arguments では検証せず `ProgressGUILDA` のコンストラクターが検証する(不正な値は書き出しの前に MATLAB:validators:mustBeMember で止まる)。
- テスト: guilda-verification の `test_F146_export_progress`(分類 io・graph・gui)。"disp" の出力で段階の順と `k of n` が n of n まで減らずに進むこと、none/dialog/true/false を受け付けること、ウィンドウのある MATLAB ではダイアログの百分率をタイマーで読み、戻らずに進むことと GUI の読み込みの 2 段階を確かめる(-batch では SKIP)。
- 目視(`-nodesktop`、`exportapp`): export_video(IEEE68bus、201 フレーム、`frame 59 of 201`、31 %)、GUI の読み込み(段階 1 `Loading the network...` とコード、0 %。段階 2 `Building the tabs and drawing the network diagram`、70 %、main layout を作る間。読み込み後はダイアログなし)、export_report の段階 3 の文(`card 4 of 6: gov-static`、43 %)。export_report は途中に呼べる場所がないため、`disp` の実行で得た文と同じ段階・重みのダイアログに表示して確かめた。どの文も 1 行に収まった。
- 注意: タイマーの中から `exportapp` を呼ぶと、export_report の実行中に MATLAB が止まった(画像は 1 枚もできなかった)。画面の写しは主スレッドの中(UpdateFcn、リスナー)で撮る。
- 未対応・注意:
  - `calculate_continuation_powerflow(Export=...)` は `result.export(filename)` を既定の Progress で呼ぶので、CPF のダイアログの後に書き出しのダイアログが開く(CPF の関数はセッション B の担当)。
  - `export_video` を GUILDA アプリの窓の中のグラフに Capture="figure" で使うと、ダイアログ(アプリの窓の中のパネル)がフレームに写りうる。アプリからは `export_video` を呼んでいないので、今は対処していない。
