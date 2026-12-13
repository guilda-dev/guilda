# `simulate` の停止条件（脱調・電圧崩壊・回転速度）

基準: ブランチ `feature/simulate-stop-thresholds`（`develop` 2ed4bc9 から、c674f2c までをマージ）、2026-12-13。数値は MATLAB R2026b で計測しました。前提: [voltage-collapse-detection.md](voltage-collapse-detection.md)。

## 1. 仕様（利用者の決定）

停止条件は「切り替え / 閾値」の組で読めるように並べます。

| 切り替え | 閾値 | flag | 警告 `SimulationIncomplete` |
|---|---|---|---|
| `StopOnOutOfStep`（既定 **true**、2026-12-14 に false から変更） | `StopAngle` [deg]（既定 **180**、0 < A ≤ 180） | 2 | 出さない |
| `StopOnVoltageCollapse`（既定 **true**、新規） | `StopVoltage` [pu]（既定 0.02、`CollapseVoltage` を改名、別名なし） | 3 | 出す |
| `StopOnFrequency`（既定 false、新規） | `StopFrequency` [pu]（既定 0.04、> 0、新規） | **4**（新規） | 出す |

- flag の一覧: 1 完了、2 脱調、3 電圧崩壊、4 回転速度、0 `TimeLimit`、−1 ソルバーの停止。正の flag は `l_success` が true です。
- `RegularizationTime` の既定は 1e-3 → **1e-4 s**（範囲 1e-6〜0.1 は変えていません。§4）。
- `StopOnVoltageCollapse=false`: 電圧の判定をしません。`Regularization="auto"` は正則化に切り替えず、`false` と同じくソルバーのエラーで止まります（flag −1、軌道もメッセージも false と同じ）。`Regularization=true` では正則化した式を電圧の判定なしに積分し、最後まで、またはソルバーが止まるまで進みます（F141 の再現例では崩壊の後にソルバーが止まり flag −1）。
- `"auto"` が正則化した式に切り替えると警告 `GUILDA:SolverODE:Regularized` を出します。文面は「t = … s で回路方程式が解けなかったので、その点から RegularizationTime = … s で正則化した回路方程式で積分を続けて電圧崩壊（StopVoltage = … pu、flag 3）を判定する。ソルバーのエラーで止めたいときは呼び出しで `Regularization=false`、または `GUILDA.setting("TimeSimulation", Regularization=false)`」です。flag 3 / −1 のメッセージはこれまでどおりです。警告は正則化した積分が終わったあとに出し、`lastwarn` はソルバーの警告に戻します（flag −1 の `output.message` がソルバーの文面を使うため）。
- 設定ファイル `DefaultTimeSimulation.json` の version を 3 → 4 にしました。既定値の変更と改名のため、利用者の TimeSimulation の設定は一度既定に戻ります（INFO `ConfigReset`）。

## 2. 脱調の判定（局所的な角）

基準の発電機（以前はスラック母線の発電機）と重心（COI）は使いません。次の角のどれかが ±`StopAngle` に達したら flag 2 で止めます。

- (a) 状態 `delta` を持つ機器（同期発電機、GFM インバータ `VSG_classical`・`Droop`）: 内部角 δ − 端子母線の電圧の角。位相子 e^{jδ}·conj(V)。
- (b) 枝: from 側の電圧の角 − to 側の電圧の角 − 変圧器の位相 φ（`tab_parameter.dynamics.phase`、線路の NaN は 0）。位相子 V_from·conj(V_to)·e^{−jφ}。位相の向きは変圧器の `get_admittance_matrix`（from 側の理想変圧器 r = tap·e^{jφ}）と OPF の `branch_flow` に合わせました。
- 区間ごとに、解列した機器、両端を結んでいない枝（`c_Ybranch` の非対角が 0: 全回線の開放や全回線の地絡）、地絡中の母線に付く機器と枝は見ません。
- `output.outOfStep` の欄は変えていません: Time、Unit（機器か枝のタグ）、Reference（端子母線、または枝の to 側の母線）、Angle（+StopAngle か −StopAngle。Unit − Reference の向き）。メッセージは「the internal angle of B002SG1 from its terminal bus B002 reached +180 deg」「the angle across EL009 (B008 minus B009) reached +180 deg」。
- 状態 `theta` の GFL インバータ（PLL）と誘導電動機（すべり `s`）は対象にしていません（PLL の角の追従誤差やすべりは脱調の角ではないため）。

### 2.1 事象関数（180 deg ちょうどでも連続な形）

折り返した角 wrap(Δ) は ±180 deg で跳ぶので、|wrap(Δ)| − A は使えません。cos Δ − cos A は A < 180 では正しく符号が変わりますが、A = 180 では −1 に接するだけで符号が変わらず、A が 180 に近いと禁止区間 (A, 360 − A) が狭く、1 ステップで飛び越えると見逃します。

位相子 u = z/|z| = e^{jΔ}、A = StopAngle として、各組に 2 つの事象を置きます。

- 上向き: g₊ = Im(u e^{−jA}) + Re(u e^{−jA}) − 1 = √2 sin(Δ − A + 45°) − 1。Δ が A を上へ通るとき負から正へ横切ります（`Direction` "ascending"）。
- 下向き: g₋ = Im(u e^{jA}) − Re(u e^{jA}) + 1 = √2 sin(Δ + A − 45°) + 1。Δ が −A を下へ通るとき正から負へ横切ります（"descending"）。

どちらも Δ の連続関数（周期関数）なので、A = 180 でも Δ が 180 を通る点で横断的に 0 を横切ります（+180 を上へは g₊、−180 を下へは g₋）。周期関数は円の上で符号の変わる点を 2 つ持つため、もう 1 つの零点（g₊ は Δ = A + 90、g₋ は Δ = −A − 90）があります。そこで事象は `Response` "callback" にし、コールバックが

- Re(u e^{∓jA}) > 0.5（目標の点では cos 0 = 1、もう 1 つの零点では cos 90° = 0）、または
- |wrap(Δ)| > A（もう 1 つの零点がすでに A を超えた所にある。1 ステップで目標を飛び越えた場合）

のときだけ止め、ほかは積分を続けます。もう 1 つの零点を Δ = A + 90 に置いたのは、Im の形だけ（sin(Δ − A)）だと A = 180 で Δ = 0（運転点の近く）を通るたびにコールバックが呼ばれるためです。この形では |Δ| ≥ 90 deg の大きな動揺のときだけ呼ばれます。g₊ の正の帯は (A, A + 90) なので、1 ステップで角が 90 deg 以上動かない限り見逃しません（それ以上でも 2 つ目の条件で止まります）。

コールバックは 3 引数 `@(t,y,ie)` にしています。4 引数にすると ode が `Parameters` を ODE 関数へ渡す形に切り替わり、`ODEFcn(t,x)` が「入力引数が多すぎます」で止まります。

### 2.2 区間の始まりの跳び

外乱の時刻では代数変数（母線電圧）が跳ぶので、角が連続に通らずに StopAngle を越えることがあります（IEEE9 の B007 の 0.5 s の地絡では、除去の時刻に EL009 の角が −2° から 129° に跳びます）。区間の始まり（最初の区間を除く）で、前の区間の終わりの角から小さい方の回転で角をつなぎ、前の区間の終わりで A 以内だった角が A 以上になっていたら、その区間の始まりの時刻で flag 2 にします（その区間は始まりの点だけを持ちます）。

- 潮流計算の初期点では止めません（最初の区間は確かめない）。
- 初期点ですでに A を超えている角（例: IEEE9 の B002SG1 の内部角は 66° で、StopAngle = 30 を超えています）は、区間の始まりでも止めません。事象関数は負から正への横断しか見ないので、そのまま A + 90 を越えたときに 2 つ目の条件で止まることはあります。
- 地絡の区間で見なかった角（地絡した母線の機器・枝）は、前の区間の値が無いので折り返した角で判定します。

## 3. 回転速度（flag 4）

`StopOnFrequency=true` で、状態 `omega`（定格周波数からの回転速度の偏差 [pu]: 同期発電機 classical / 1axis / 2axis / park、`VSG_classical`）を持ち、解列していない機器の |ω| が `StopFrequency` に達したら止めます。事象関数は StopFrequency − max|ω|（下向き）。`output.message` は機器、時刻、ω（符号付き）を示し、警告 `SimulationIncomplete` を出します。`omega` を持たない GFM `Droop`（周波数は P の垂下で決まる）と誘導電動機は対象外です。

## 4. ε（RegularizationTime）の計測

F141 の再現例（IEEE39Bus、発電機はすべて gen-classical、定電力負荷、負荷と Pmech を 1 %/s で増加）。`Regularization=false` は t = 17.163742 s に flag −1（505 ステップ、実行 2.2 s）。遅れ = 判定の時刻 − false の失敗の時刻。ステップ（正則化）は r_tRegularized 以後の点の数。

| ε [s] | auto の遅れ | auto のステップ（正則化） | auto の実行 | 5000 ステップの上限 | true の遅れ | true のステップ | true の実行 |
|---|---|---|---|---|---|---|---|
| 1e-3 | 17.50 ms | 320 | 2.1 s | 届かない | 29.41 ms | 732 | 1.2 s |
| 1e-4（新しい既定） | 3.88 ms | 314 | 1.7 s | 届かない | 5.47 ms | 742 | 1.2 s |
| 1e-5 | 0.85 ms | 338 | 1.5 s | 届かない | 1.09 ms | 759 | 1.2 s |
| 1e-6（下限） | 0.18 ms | 334 | 1.5 s | 届かない | 0.22 ms | 765 | 1.2 s |

- すべて flag 3。遅れはおよそ ε^{2/3} に比例します（1e-4 → 1e-6 で 3.88 → 0.18 ms、比 21.6、(100)^{2/3} = 21.5）。
- 正則化した区間のステップ数は ε によらず約 320〜340 で、上限 5000 の 1/15 です。実行時間も ε を小さくしても増えません（ode15s が硬い系として扱うため）。
- 1e-6 でも失敗しないので、範囲（1e-6〜0.1）は変えていません。

## 5. 既存の動作の変化

- `StopAngle` の既定 360 → 180、範囲は (0, 180]（181 や 360 はエラー）。設定に 360 を保存していた利用者は version 4 で既定に戻ります。
- 脱調の停止は基準の発電機からの角ではなくなりました。IEEE9 の B007 の地絡 [1, 1.5]（F40）は、以前は StopAngle = 180 でスラックの発電機からの角が 180 に達した時刻で止まっていましたが、いまは t = 1.565 s に枝 EL009（B008−B009）の角が +180 deg で止まります（Unit = "EL009"、Reference = "B009"）。
- 基準が無いので `GUILDA:PowerNetwork:StopNoRotorAngle` を削除しました（発電機 1 台と枝 1 本の系統でも止める条件を持ちます）。基準の解列中は止まらない、という規則も無くなりました。
- `ResultODE.judge_out_of_step` から、flag 2 の結果の `output.outOfStep` を使う特例（基準と StopAngle ≥ Threshold が同じなら止まった機器を脱調とする）を削除しました。`Reference` が母線や枝の端になり一致しなくなったためで、判定は軌道だけで決まります。
- `RegularizationTime` の既定 1e-4 により、auto の電圧崩壊の判定は失敗の約 4 ms 後（1e-3 では約 18 ms）、true の遅れは約 5 ms（約 29 ms）になります。
- `"auto"` が正則化に切り替えると警告 `SolverODE:Regularized` が出ます（flag 3 ではこれと `SimulationIncomplete` の 2 つ）。
- flag 4 は新しい値です。flag を 1, 2, 3, 0, −1 のどれかと決めつけるコードは直す必要があります。

## 6. テスト（guilda-verification）

- F141: 改名、`StopOnVoltageCollapse=false` の節、切り替えの警告（文面と識別子）、既定 1e-4、1e-6 の遅れと 5000 ステップ未満。
- F40: 新しい停止位置（EL009）、既定 180 と範囲、解列した発電機を見ない節、`StopNoRotorAngle` の節を「発電機 1 台の系統も基準なしに見る」に置き換え。
- F34: simulate のオプションの並び。F38: コメントのみ。
- F143（新規）: 2 母線の系統で、発電機の滑り（内部角）、発電機群の分離（枝の角）、±180 の両向きと StopAngle = 120、外乱で角が跳んだ区間の始まりでの停止（IEEE9、StopAngle = 90 で t = 1.5 s）、外乱のない IEEE9・IEEE39 で止まらない、地絡中の母線を見ない、回転速度の停止（flag 4）と設定。
- 角が 90 deg を越えると事象のもう 1 つの零点でコールバックが呼ばれ（続行）、そこからソルバーの刻みが止めない計算と変わります。F143 の滑りの例では止めない計算との差を許容誤差（1e-2 rad）で比べています（IEEE9 の F40 の例は完全に一致）。
- F40 の `SampleTimeEndsARunTheSolverStopsAtTheTimeItStopped`（large）は約 230 s かかります。`Regularization=false` でも約 116 s で、この変更の前からの重さです（Pmech を 1e3 pu まで増やす例。auto の正則化は 5000 ステップの上限で打ち切られます）。

## 7. 未対応・判断が必要なもの

- flag 4 で `SimulationIncomplete` の警告を出しています（ブリーフの「flag 2/3 と同じ警告」の解釈。flag 2 と同じく利用者が頼んだ停止なので出さない、という選択もあります）。
- 回転速度の停止の詳細（機器、ω）は `output.message` だけにあります（新しい出力の欄は加えない決定のため）。
- ~~正則化した区間（auto の数 ms）の途中で角や速度の停止が起きたときは、電圧崩壊でないので flag −1 になります（まれ）。~~ 実際には flag 2 と失敗の時刻を返す不具合でした。§8 で直し、その区間では角と速度を見なくなりました。
- auto の正則化した積分は同じ区間の中のやり直しなので、進捗表示の `phase` と `timeoffset` はその区間の値のまま（明示して設定）です。

## 6. `StopOnOutOfStep` の既定を true に（2026-12-14、`fix/stop-on-out-of-step-default`）

- 利用者の決定で `DefaultTimeSimulation.json` の `StopOnOutOfStep` を true にしました。version 4 は未リリースなので version は上げていません。同期を外す計算は、既定で flag 2（警告なし）で止まります。終わりの時刻まで計算するには `StopOnOutOfStep=false`。
- 停止のオプション 8 つ（`StopOnOutOfStep`、`StopAngle`、`StopOnFrequency`、`StopFrequency`、`StopOnVoltageCollapse`、`StopVoltage`、`Regularization`、`RegularizationTime`）は `GUILDA.setting("TimeSimulation", 名前=値)` で変えられ、次の `net.simulate` の既定になることを F143 で確かめました。JSON の `Valid` は `simulate` の `arguments` と同じ範囲です（変更なし）。
- 全区間を要る呼び出しに `StopOnOutOfStep=false` を付けました: ハンズオン「過渡安定度」段階 1（除去時間 0.10/0.20 s の比較の図）と段階 2（`resFull`、止めない計算）、検証リポジトリの `time_response.m`（文献の波形と判定の再現）、F143 の止めない計算との比較。
- **未解決（要判断）:** `judge_out_of_step` は軌道だけで判定する（基準の発電機から 360°）ので、局所的な角 180° で止まった結果（flag 2）はふつう `"incomplete"` になります。ハンズオン「過渡安定度」段階 3・4 の `is_stable`（`StopOnOutOfStep=true` を明示）は `"incomplete"` でエラーにし、`find_cct` が止まります。これは局所的な角の判定（§2）を入れた時点からで、既定の変更とは別です。段階 2 の「止めた結果も judge_out_of_step で "out-of-step"」の文も今は成り立ちません。

## 7. flag 2 の結果を `judge_out_of_step` で脱調とする（2026-12-14、`fix/judge-out-of-step-flag2`）

- 利用者の決定で、§6 の未解決を次のように直しました。`ResultODE.judge_out_of_step` は `flag = 2`（StopOnOutOfStep で止まった結果）を、`Reference` と `Threshold` によらず `"out-of-step"` とします。新しい公開メンバーは加えていません（結果が持つ `flag` と `output.outOfStep` を読むだけ）。
  - `Time`: 止まった時刻 `output.outOfStep.Time`。基準からの角が `Threshold` をそれより前に超えていれば、その時刻（早い方）。
  - `Units`: 軌道で `Threshold` を超えた機器に、止まった機器か枝 `output.outOfStep.Unit` を加えたもの（枝のタグも入ります）。
  - `output.outOfStep` のない `flag = 2`（利用者がデータから作った結果など）は、結果の終わりの時刻で `"out-of-step"`。
  - `MaxAngle`、`Reference`、`Threshold` は従来どおり軌道から。`flag` が 1、2 以外（0、3、4、−1）は従来どおり軌道だけで判定し、超えていなければ `"incomplete"`。
- ハンズオン「過渡安定度」段階 3・4 の `find_cct` / `is_stable` は最後まで動き、臨界除去時間は以前の保存出力と同じ（元の系統 0.1559〜0.1565 s など）。変わった値は段階 4 の PSS なしの対策 D（0.2046 → 0.2029 s、本文の「約 0.205 秒」を「約 0.203 秒」に）と、段階 3 の脱調した場合の `MaxAngle`（360 → 約 215〜233°、止める角が局所的な 180° になったため。本文を直しました）。段階 3 の臨界の両側を重ねる図は `StopOnOutOfStep=false` にしました（脱調する側を終わりの時刻まで描くため）。
- 段階 1 の判定の基準、段階 2・Step 6 の `judge_out_of_step` の説明に「StopOnOutOfStep で止めた結果も脱調」を加えました。
- テスト（guilda-verification）: F38 の flag 2 の節を新しい判定に（flag 0 は "incomplete"、outOfStep のない flag 2、Threshold を先に超えた時刻）、新しい節 `ARunStoppedByStopOnOutOfStepIsOutOfStepAtTheTimeOfTheStop`（medium、既定の停止で EL007）、F40 の判定の 2 行。

## 8. auto の正則化した区間では電圧崩壊だけを判定する（2026-12-14、`fix/regularized-voltage-only`）

### 8.1 見つかったこと

`network.Tutorial6bus` の B004 を定電力負荷（P = −0.8、Q = −0.2）にした 6 母線系統（発電機は gen-classical）で、B003 の Pmech と B004 の Pload を t = 1〜20 s で −0.3 pu ずつ変える（負荷は増える）と、既定のオプションで t = 8.60655 s に flag 2（「the angle across EL005 (B004 minus B006) reached −180 deg」）で止まっていました。

- 原因: 正則化した式 ε dV/dt = j(ΣI − YV) では、崩壊する母線の位相子が回ります（定電力の電流は ~1/|V|）。|V4| が 0.75 → 0.02 に下がる間に角が 500 deg 以上回り、|V4| ≈ 0.09 で枝の角が 180 deg を越えます。発電機の内部角と端子の角の差は 6〜10 deg のままで、脱調ではありません。
- 不具合: auto の正則化した区間で角の事象が止めると、正則化した解（`sol_r`）を捨てるのに角の停止（`m_hit("k")`）は残り、flag 2 と `output.outOfStep.Time` / `tEnd` = 代数方程式が失敗した時刻、そこまでの軌道（報告した角に届いていない）を返していました。警告は `Regularized` だけでした。

### 8.2 仕様（利用者の決定）

- `Regularization="auto"` の正則化した区間（代数方程式が解けなかったあと）では、電圧崩壊（`StopOnVoltageCollapse` / `StopVoltage`）だけを判定します。`StopOnOutOfStep` の角と `StopOnFrequency` の速度は見ません（`solve` の `stop_event` に `l_watch` を加え、やり直しでは false）。
- `Regularization=true`（最初から正則化）は従来どおり角と速度も判定します。
- 正則化したやり直しがどの理由で止まっても（電圧崩壊 flag 3、閾値を下回らずに r_window の終わり・ソルバーの停止・5000 ステップの上限で flag −1、`TimeLimit` で flag 0）、結果は正則化した区間を止まった時刻まで持ち、`r_tRegularized` はその開始（失敗の時刻）、`output.tEnd` は結果の最後の時刻です。flag −1 の `output.message` は「The simulation stopped at t = （正則化した区間の終わり） s … The algebraic network equations failed: （失敗の理由）」に続けて、これまでどおり電圧崩壊でない理由（「… so this is a numerical failure, not a voltage collapse.」）を書きます。正則化した式がまったく積分できないとき（初期条件の失敗、積分のエラー）は、これまでどおり結果は失敗の時刻で終わり、`r_tRegularized` は NaN です。
- `output.nPhasesDone` は止まった相より前の相の数（`tp − 1`）で、値は変わりません（止まった相が結果に入るようになったため式だけ直しました）。
- 新しい公開メンバーはありません。help（`simulate`、`SolverODE.solve`、`ResultODE`）と `DefaultTimeSimulation.json` の `Regularization` の説明を直しました（version は上げていません）。

### 8.3 結果（MATLAB R2026b）

| 計算 | flag | 停止の時刻 | 内容 |
|---|---|---|---|
| 6 母線、`Regularization=false` | −1 | 8.60655 s | 代数方程式の失敗 |
| 6 母線、既定（auto, StopOnOutOfStep=true） | **3** | 8.61671 s | B004 < 0.02 pu。r_tRegularized = 8.60655 s。正則化した区間で EL005 の角は 180 deg を越えるが止めない |
| 6 母線、`Regularization=true` | 2 | 8.63616 s | EL005 が −180 deg（従来どおり） |
| 6 母線、`Regularization=true, StopOnOutOfStep=false` | 3 | 8.63616 s（2 の約 1 µs 後） | B004 |
| IEEE39 の負荷ランプ（F141）、`Regularization=false` | −1 | 17.163742 s | |
| IEEE39、既定（auto, StopOnOutOfStep=true） | **3** | 17.167622 s | B020（最低 B020 0.02、B034 0.18、B019 0.309）。StopOnOutOfStep=false と同じ |
| IEEE39、`Regularization=true` | 2 | 17.169212 s | ET040（B020 minus B034）が −180 deg |
| IEEE39、`Regularization=true, StopOnOutOfStep=false` | 3 | 17.169212 s | B020 |

- `Regularization=true` では崩壊する母線の位相子が回るので、既定の StopOnOutOfStep=true だと電圧が 0.02 pu を下回る直前に枝の角で flag 2 になります（6 母線・IEEE39・I111 の 3 母線系統の地絡のどれも）。true で電圧崩壊を判定したいときは `StopOnOutOfStep=false` を付けます（決定どおり true の判定は変えていません）。

### 8.4 テスト（guilda-verification）

- F141: 共通設定の `StopOnOutOfStep=false` を外し既定（true）に戻しました（IEEE39 の auto はそのままで flag 3）。`Regularization=true` の 3 か所（ランプ、3 母線の地絡、`StopOnVoltageCollapse=false`）には `StopOnOutOfStep=false` を付け、ランプの節に「既定の true は ET040 で flag 2」を加えました。load-ZIP の flag −1 の節は、正則化した区間（失敗 + 0.05 s まで）を持つ、`r_tRegularized` = 失敗の時刻、新しいメッセージ、に直しました。
- F141 の新しい節 `AutoJudgesOnlyTheVoltageCollapseInItsRegularizedPart`: 上の 6 母線の例（既定で flag 3・B004・8.6167 s、正則化した区間を持ち r_tRegularized = 失敗の時刻、その区間で EL005 の角が 180 deg を越える、true は EL005 で flag 2、true で止めなければ直後に flag 3）。
- I61・I62: 相の始まりの初期条件が解けない巨大な入力（Pload = 1e6 pu）は、auto では正則化した式で積分し直して 5000 ステップの上限で止まり（flag −1）、その区間（1 s をわずかに越える所まで）を結果に残すようになったので、`tEnd == 1`（I61 は 0.4）を「失敗の時刻以上、+0.05 s 未満、`nPhasesDone` = 1、`r_tRegularized` = 失敗の時刻」に直しました。I62 には `Regularization=false` で完了した相までで終わることも加えました。
- `TimeLimit` で正則化した区間が止まる経路は、壁時計に依存するのでテストにしていません（コードでは flag 0 で区間を残します）。
