# ハンズオンを短くする GUILDA のメソッドの候補

基準: `refactor/design-alignment` の `063b49f`（2026-12-08）。対象は `_GUILDAtutorial/HandsOn-TransientStability`（以下 TS）、`HandsOn-RenewableFrequency`（RF）、`HandsOn-RetrofitStability`（RS）の Stage1〜4 と Step1〜12 です。

**どれも未実装です。** ユーザーが選ぶための提案の一覧で、決定事項ではありません。3 つのコースを書いたときに挙がった候補をまとめ、重複を 1 つにし、使う場所の多い順に並べました。

**ラベル**: [事実] = 基準コミットのソース（`arguments` ブロックと help）を読んで確かめました。[未確認] = 確かめていません。行数は mlx から取り出したコードの行数で、目安です。

名前は命名規則（`naming-conventions.html`）に合わせています。系統のメソッドは `net.verb_noun`、結果のクラスは `get_` / `plot_` / `disp_` です。

## 一覧（効果の大きい順）

| # | 提案 | 使う場所 |
|---|---|---|
| 1 | `plot_trajectory` の表示オプション（`Owner`、`Legend`、`Title`、`TimeRange`、`Event`） | TS・RF・RS、Step6 |
| 2 | 複数の結果を重ねる図（`plot_trajectory(Compare=...)`） | TS・RF・RS、Step6 |
| 3 | `get_trajectory` / `plot_trajectory` の `Reference` と `Unit` の拡張 | TS・RF、Step6 |
| 4 | `Scenario.add_input` に複数の機器を渡す | RF・RS |
| 5 | `get_trajectory` の時間の範囲（`Time=[t0 t1]`、`Time="end"`） | TS・RF・RS |
| 6 | ローカル制御器を系統からまとめて付ける・外す・付け替える | TS・RS、Step2 |
| 7 | `ResultODE.get_norm`（時間応答のノルム） | RS の全 Stage |
| 8 | 零固有値を除いた安定余裕（`get_eigenvalue(ExcludeZero=true)` など） | RS の全 Stage |
| 9 | `ResultODE.get_frequency_index`（最下点、RoCoF など） | RF の Stage2〜4 |
| 10 | `net.calculate_critical_clearing_time` | TS の Stage3・4 |
| 11 | 地絡と除去（開放）を 1 つのイベントで扱う | TS の Stage1〜4 |
| 12 | `net.replace_component` で複数の母線の機器を置き換える | RF の全 Stage |
| 13 | `net.set_parameter` で一致する要素へ同じ値を書く | TS・RF |
| 14 | `plot_eigenvalue` の表示オプションと比較（`XLim`、`YLim`、`Title`、`Compare`） | RS、Step8 |
| 15 | 系統の慣性・予備力・電源別の発電の集計 | RF の Stage3 |
| 16 | 制御器の設計モデルの閉ループ固有値（`get_design_eigenvalue`） | RS の Stage2・4 |
| 17 | `net.scale_demand` | TS の Stage3 |
| 18 | `Branch.set_circuit`（1 回線の値を保って回線数を変える） | TS の Stage4 |
| 19 | `judge_out_of_step` の結果を表の 1 行で返す | TS（低） |
| 20 | パラメータを振る計算の補助（sweep） | 全コース（低） |

## 1. `plot_trajectory` の表示オプション

- **提案**: `ResultODE.plot_trajectory` に `Owner`（描く機器のタグ）、`Legend`（`"on"` / `"off"`、既定は線が多いとき `"off"` も候補）、`Title`、`TimeRange`（横軸の範囲）、`Event=true`（地絡の区間などを網掛けする）を加えます。
- **いま**: [事実] `plot_trajectory` の引数は `Quantity`、`Bus`、`Parent` だけです。機器の量でも `Bus` で選び、`Owner` は `get_trajectory` にしかありません。凡例は `GraphChart.SeriesLabel` で 1 本ずつ消せますが、凡例全体を消すオプションはありません（`SeriesLabel` をすべて `""` にしたとき凡例が消えるかは [未確認]）。
  - RS: 16 台の凡例が図を覆うので、`G = res.plot_trajectory(...); legend(G.ax(1), "off");` を Stage1 で 3 回、Stage3 で 1 回、Stage4 で 2 回書き、`title(G.ax(1), ...)` と `ylim(G.ax(1), ...)` も続けます（各 1〜2 行）。
  - TS: Stage2 の `xregion(1, 1.15, ...)`（地絡の間の網掛け）、Stage1・3・4 の `xlim([0 5])` などで、図ごとに 3〜5 行を足しています（図 6 枚）。
  - RF: Stage2 の `title(...)`。
- **使う場所**: 3 コースのほぼすべての時間応答の図、Step6・7。
- **注意点**: `TimeRange` と 5 の `get_trajectory(Time=...)` の名前をそろえます。`Event` は `ResultODE` が持つシナリオのイベントの時刻から描くので、`ResultODE` がイベントの表を持っているかを確かめる必要があります [未確認]。

## 2. 複数の結果を重ねる図

- **提案**: `res.plot_trajectory(Quantity=..., Owner=..., Compare={res2, res3}, Label=["A","B","C"])`、または静的メソッド `ResultODE.plot_compare({res1, res2}, Quantity=..., Owner=..., Label=...)`。`Limit=49.8` などの基準線（`yline`）も候補です。
- **いま**: [事実] 重ねるオプションはありません。`get_trajectory` で表を取り、`figure; hold on; for ...; plot(...); end; legend(...)` を書きます（1 枚 6〜10 行）。
  - TS: Stage3 §3（除去時間ごとの角度）、Stage4 §3（2 回線と 3 回線の P）、§5（PSS の有無）。
  - RF: Stage1（同期発電機だけと GFL）、Stage3 で 3 枚、Stage4 で 2 枚。どれも `yline(49.8, ...)` 付きです。
  - RS: Stage3・4 は重ねずに `tiledlayout` で横に並べます（4 枚）。並べる形は `Layout="tile"` で扱えます。
  - Step6: ソルバーのオプションを変えた 5 つの結果を重ねます（10 行）。
- **使う場所**: 3 コースと Step6。
- **注意点**: 1 つの結果に複数の線がある量（16 台の omega）を重ねると読めないので、`Owner` か 3 の `Reference="COI"` と組み合わせる前提です。静的メソッドにするか `Compare` 引数にするかを決める必要があります。

## 3. `Reference` と `Unit` の拡張

- **提案**: `get_trajectory` と `plot_trajectory` の `Reference` に `"slack"`、機器のタグ（`"B001SG1"`）、`"initial"`（t = 0 の値からの差）を加え、`Unit` を加えます（delta は `"rad"` / `"deg"`、omega は `"pu"` / `"Hz"`、Hz は `net.tab_parameter.base.Hz` から）。
- **いま**: [事実] `get_trajectory` の `Reference` は `"none"` と `"COI"` だけで、`Unit` はありません。`judge_out_of_step` の `Reference` は `"slack"`、`"COI"`、機器のタグを受け付けるので、そろっていません。
  - TS: `rad2deg(tab_d{:, ...} - tab_d.B001SG1)` を 7 か所（Stage1〜4）。
  - RF: `50*(1 + tab.COI)` を 6 か所以上（Stage1 で 3、Stage2、Stage3・4 の `run_step`）。`tab_Pm{:, 2:end} - tab_Pm{1, 2:end}`（初めの値からの差）を Stage2・3・4 で 3 か所。
  - Step6: `rad2deg(...)` を 1 か所。
- **使う場所**: TS・RF、Step6。
- **注意点**: `"initial"` は COI と組み合わせたい場合があります（`Reference=["COI","initial"]` にするか別の引数 `Deviation=true` にするか）。Hz は `50*(1+ω)` の形で、ω が pu の偏差であることを help に書く必要があります。

## 4. `Scenario.add_input` に複数の機器を渡す

- **提案**: `unit` を `(:,1) string` にして、`value` を機器ごとの列ベクトルで受け付けます。`sc.add_input(sv_load, "Pload", 0.03*tab_load.P, [1 Inf])`。負荷だけなら `sc.add_load_change(Rate=0.03, Time=1, Key="load-ZIP")` も候補です。
- **いま**: [事実] `unit (1,1) string` で 1 台ずつです。`for ...; sc.add_input(...); end` の 3 行を書きます。
  - RF: Stage1、Stage2、Stage3 と Stage4 の `run_step`（4 か所）。
  - RS: Stage1、Stage2、Stage3 と Stage4 の `make_network`（4 か所、13 台に同じ `Vfield`）。
- **使う場所**: RF・RS。
- **注意点**: 1 つのイベントにまとめると `tab_input` の行の形（1 行 1 機器）が変わります。行を機器ごとに分けたまま、呼び出しだけを 1 回にするのが安全です。`add_load_change` は新しいメソッドなので、`add_input` の拡張で足りるかを先に決めます。

## 5. `get_trajectory` の時間の範囲

- **提案**: `get_trajectory(..., Time=[t0 t1])` で区間を、`Time="end"` で最後の値を、`Time=1.5` で補間した値を返します。
- **いま**: [事実] `get_trajectory` に時間の引数はありません。
  - TS: Stage4 §5 `bounds(rv_diff(tab_d.t >= 15))`。
  - RF: `run_step` の `interp1(tab_f.t(lv_after), tab_f.f(lv_after), 1.5)`（RoCoF）と `tab_f.f(end)`。
  - RS: Stage4 の `mean_end = @(V) mean(V(end, 2:end))`、`tab_Vf.B001SG1(tab_Vf.t > 1.5)`。
- **使う場所**: 3 コース（各 1〜2 か所）。
- **注意点**: 地絡の時刻ちょうどでは値が 2 つある（左右の極限）ので、スカラーの時刻のときの扱いを決める必要があります。

## 6. ローカル制御器をまとめて付ける・外す・付け替える

- **提案**: `net.replace_local_controller(sv_comp, Role="avr", Key="avr-static")`（入れ子の PSS も外す）、`net.add_local_controller(sv_comp, Key, parameter=...)`、`net.remove_local_controller(sv_comp, Role="pss")`、または `Component.remove_local_controller(Role="pss")`。`network.IEEE68bus(LocalController=sv_gen)`（指定した発電機だけに AVR・PSS を付ける）も候補です。
- **いま**: [事実] 系統のメソッドにローカル制御器の追加・削除はありません。`Component.remove_local_controller(s_tag, RemoveNested=)` はタグを取り、役割では選べません。`IEEE68bus` の `LocalController` は `logical` だけです。
  - RS: `for gen = net.get_element(sv_target); gen{1}.remove_local_controller(gen{1}.avr.s_tag, RemoveNested=true); gen{1}.add_local_controller("avr-static"); end` の 4 行を Stage1、Stage2、Stage3（2 か所）、Stage4 の `make_network` に書きます。制御器を付ける `for s_gen = sv_gen; ... add_local_controller(...); end` も `make_network` に 2 か所。
  - TS: Stage4 §5 で PSS を外す 4 行。
  - Step2: PSS と AVR を 1 つずつ外す例。
- **使う場所**: TS・RS、Step2。
- **注意点**: 発電機の `set_avr` / `set_pss` / `set_governor`（`a_LocalController` の役割の枠を包むもの）と役割が重なります。系統のメソッドは機器のメソッドを繰り返すだけにし、`Role` の名前は `avr` / `pss` / `governor` にそろえます。

## 7. `ResultODE.get_norm`

- **提案**: `res.get_norm(Quantity="omega", Norm="L2", Time=[t0 t1])` で、機器ごとの √(∫ x² dt) を 1 行の表で返します。`Norm` は `"L2"`、`"Linf"` が候補です。
- **いま**: [事実] ありません。RS は `calc_L2`（3 行の局所関数）を Stage1・3・4 に置き、Stage2 では同じ計算を本文に書きます。呼び出しは 4 Stage で 15 回ほどです。
- **使う場所**: RS の全 Stage。
- **注意点**: omega は平衡点からの偏差なのでそのまま積分できますが、ほかの量では平衡点の値を引くかどうか（3 の `Reference="initial"`）を決める必要があります。

## 8. 零固有値を除いた安定余裕

- **提案**: `ResultLIN.get_eigenvalue(ExcludeZero=true)`、または `get_margin()`（零固有値を除いた実部の最大値）。あわせて `disp_summary` の「largest real part」を零固有値を除いた値にします（下の問題 (ii)）。
- **いま**: [事実] `get_eigenvalue` の引数は `Type`、`Index`、`Time` だけです。RS は `max_real`（2 行の局所関数、`abs(lambda) > 1e-6` で除く）を全 Stage に置き、呼び出しは 20 回を超えます。
- **使う場所**: RS の全 Stage。
- **注意点**: 零の判定のしきい値は `disp_summary` と同じ `1e-6*max(1, |λ|)` にそろえます。

## 9. `ResultODE.get_frequency_index`

- **提案**: `res.get_frequency_index(Reference="COI", Time=1, Window=0.5)` で、最下点 `nadir`、その時刻 `t_nadir`、変化率 `RoCoF`、最後の値 `f_end` を 1 行の表で返します（Hz）。
- **いま**: [事実] ありません。RF は Stage2 の本文（6 行）と、Stage3・4 の `run_step` の中（5 行）で計算します。
- **使う場所**: RF の Stage2〜4。
- **注意点**: RoCoF の定義（外乱から 0.5 秒の平均、または最大の傾き）は文献で違うので、`Window` で選べるようにします。3 の `Unit="Hz"` があれば、この提案は省いてもコースは十分短くなります。

## 10. `net.calculate_critical_clearing_time`

- **提案**: `net.calculate_critical_clearing_time(scenario, Range=[0.02 0.60], Tolerance=1e-3, Threshold=360, Reference="slack")` で、臨界除去時間をはさむ区間を返します。結果を `ResultCCT`（区間、判定の履歴）にするかは別に決めます。
- **いま**: [事実] ありません。TS は `find_cct`（12 行）と `is_stable`（10 行）を Stage3 と Stage4 に同じものを置き、`find_cct` を 4 か所と 7 か所（計 13 回ほど）で呼びます。
- **使う場所**: TS の Stage3・4。
- **注意点**: 二分法はシナリオの「地絡を何秒で除去するか」を動かすので、11 のように地絡と開放が結びついていないと、どのイベントを動かすかを引数で指定する必要があります。`StopOnOutOfStep=true` と `"incomplete"` の扱いも引数にします。

## 11. 地絡と除去を 1 つのイベントで扱う

- **提案**: `sc.add_fault(Target, [t0 t1], Status="3LG", Point=..., Clear="3open")` で、除去の時刻に回線を開く開放を一緒に作ります。または `sc.set_clearing_time(r)` で、地絡の終わりと開放の時刻を同時に変えます。
- **いま**: [事実] `add_fault` に開放の引数はなく、`EventFault.edit(Time=)` と `EventOpenBranch.edit(Time=)` を別々に呼びます。TS は `evFault.edit(Time=[1, 1 + r]); evOpen.edit(Time=1 + r);` の 2 行を Stage1、Stage3（2 か所）、`is_stable`、Stage4 §5 の 6 か所に書きます。事故点の線路を変えるときも `evFault.edit(Target=...)` と `evOpen.edit(Branch=...)` の 2 行です。
- **使う場所**: TS の Stage1〜4。
- **注意点**: 1 つのイベントにするとシナリオの JSON（version 2）の形が変わります。`Clear` を「2 つのイベントを作り、結びつけを覚える」形にすれば、JSON を変えずにすみます。

## 12. `net.replace_component` で複数の母線の機器を置き換える

- **提案**: `net.replace_component(sv_compTag, Key, parameter)`。機器のタグから母線を探して `Bus.replace_component` を呼びます。
- **いま**: [事実] 系統のメソッドにはありません。RF は `for s_bus = ...; net.get_element(s_bus).replace_component(s_bus + "SG1", "gfl-static"); end` を Stage1、Stage3 と Stage4 の `make_network` に書きます（3〜4 行）。Stage4 は機器ごとに VSG の定数を作るので、`parameter` に行ごとの表を渡せると短くなります。
- **使う場所**: RF の全 Stage。
- **注意点**: 下の問題 (i)（struct の `parameter` が無視される）を先に直す必要があります。

## 13. `net.set_parameter` で一致する要素へ同じ値を書く

- **提案**: `net.set_parameter("dynamics", Key="avr-ST1", Value=struct(kap=20, Vap_max=5, Vap_min=-5))`。`get_parameter` の `Key` / `Class` / `Owner` と同じ選び方です。
- **いま**: [事実] `set_parameter(Group, tab)` は表だけを受け付けます。`get_parameter` で読み、列を書き換え、`set_parameter` で書き戻す 3〜4 行です。TS の Stage4 §5（AVR のゲインと制限、2 か所）、RF の Stage3（PLM）。
- **使う場所**: TS・RF。
- **注意点**: 表の形と `Value=` の形を 1 つのメソッドで受けるか、別の名前にするかを決めます。

## 14. `plot_eigenvalue` の表示オプションと比較

- **提案**: `plot_eigenvalue(XLim=, YLim=, Title=, Compare=lin0)`。`Compare` は比べる結果の固有値を薄く描き、動いた固有値と新しい固有値を色で分けます。
- **いま**: [事実] 引数は `Type`、`Tolerance`、`Parent`、`Index` だけです。RS の Stage4 は `axis(E.ax(1), [-1.5 0.5 -12 12]); title(E.ax(1), ..., "")` を 2 か所に書きます。既定の英語の副題は、タイルに並べると切れるので空にしています。Step8 は AGC の有無を比べるのに `plot(real(...), imag(...), "x", ...)` で描き直します（7 行）。
- **使う場所**: RS の Stage4、Step8。
- **注意点**: `Compare` の「動いた」の判定（近い固有値どうしの対応づけ）は、固有値の数が変わると決まりません。新しい固有値だけを色分けする形から始めるのが安全です。

## 15. 系統の慣性・予備力・電源別の発電の集計

- **提案**: `net.get_inertia()`（同期発電機と VSG の M の合計）、`net.get_reserve()`（ガバナの `Prate·PLM` の合計）、`ResultPF.get_summary` に電源の種類（Key）別の発電を加える（または `get_generation(GroupBy="Key")`）。
- **いま**: [事実] ありません。RF の Stage3 は `sum(net.get_parameter("dynamics", Key="gen-park").M)`、`sum(tab_gov.Prate .* max(tab_gov.PLM, 0)/100)`、`sum(resPF.tab_bus{..., "P"})/resPF.get_summary().r_Pgeneration` を 1 行ずつ書きます。
- **使う場所**: RF の Stage3（ほかのコースは使いません）。
- **注意点**: 「予備力」の定義はガバナのモデルごとに違います（`PLM` は gov-LPT1 の列名）。モデルのクラスに `get_headroom` を持たせ、系統は合計するだけにする形が候補です。

## 16. 制御器の設計モデルの閉ループ固有値

- **提案**: `controller.local_LQR` と `controller.pss.Retrofit` に `get_design_eigenvalue()`（`eig(sys_design.A - sys_design.B*K)`）を加えます。
- **いま**: [事実] ありません。RS の Stage2 で 2 か所、Stage4 で `cellfun` の中に 1 か所書きます。
- **使う場所**: RS の Stage2・4。
- **注意点**: 2 つのクラスに同じメソッドを足すので、共通の親を持たせるかを決めます。

## 17. `net.scale_demand`

- **提案**: `net.scale_demand(Factor, Generator=true)`。すべての負荷の P・Q（と、`Generator=true` なら slack 以外の発電機の P）に倍率を掛けます。
- **いま**: [事実] ありません。TS の Stage3 §5 は `get_parameter("powerflow", Class=[...])` の表に倍率を掛けて `set_parameter` で戻します（4 行）。
- **使う場所**: TS の Stage3。
- **注意点**: 倍率の基準（呼ぶたびに今の値に掛けるか、最初の値に掛けるか）を決めます。今の書き方は最初の表を残して基準にしています。

## 18. `Branch.set_circuit`

- **提案**: `br.set_circuit(n)`。1 回線の R・X・C を保ったまま回線数を n にします（R・X は n_old/n 倍、C は n/n_old 倍）。
- **いま**: [事実] `Branch` の R・X・C はすべての回線をまとめた値で、`circuit` だけを変えると 1 回線の値が変わります。TS の Stage4 §3 は R・X・C・circuit を 1 行で書き換えます（3 行）。
- **使う場所**: TS の Stage4。
- **注意点**: 「回線を増やす」以外の使い方（まとめた値を保ったまま回線数だけを変える）もあるので、名前で意味がわかるようにします。

## 19. `judge_out_of_step` の結果を表の 1 行で返す（低）

- **提案**: `judge_out_of_step(Format="table")`。
- **いま**: [事実] 構造体を返します。TS の Stage3 §1 は構造体の配列に入れ、`.Verdict` を取り出します。
- **注意点**: 効果は小さく、`struct2table` で足ります。

## 20. パラメータを振る計算の補助（低）

- **提案**: 系統を作る関数と評価する関数を渡して、組合せごとの表を返す補助。
- **いま**: 3 コースとも `tab = [tab; row]` の繰り返しを書きます。
- **注意点**: 汎用の補助は GUILDA の範囲を超えます。ほかの提案で各ループが 1〜2 行になれば不要です。

## GUILDA の問題（提案ではありません）

コースを書く途中で見つかったものです。直すかどうかは別に決めます。

- **(i) `gfm-vsg-classical` が struct の `parameter` を無視します。** [事実] `Bus.replace_component` の help は `parameter` を「table, struct or string」としますが、`component.GFMInverter.abstract` のコンストラクタは table と文字列だけを読み、それ以外（struct を含む）は `parameter.csv` の 1 行目を使います。警告もありません。RF は table で渡して避けています。
- **(ii) `ResultLIN.disp_summary` の「largest real part」が零固有値を含みます。** [事実] `disp_summary.m` は `max(real(cv_lam))` を表示し、零固有値を数えるだけで除きません。RS の IEEE 68 母線系統では、零固有値の −2.9e-11 が表示され、安定余裕がわかりません。8 の提案とあわせて直すのが自然です。
- **(iii) IEEJ_EAST10 で `get_sys(Type="ODE")` と `Type="DAE"` の固有値が合いません。** ODE では不安定な固有値が出ます。[未確認] 調べていません。
- **(iv) RF で 4 台を GFL に置き換えると、振動が大きくなり、77 秒でソルバーが止まります。** [未確認] 調べていません。コースは 5 台の場合を使い、150 秒まで計算しています。
