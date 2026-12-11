# フェーザ解析での GFM/GFL インバータのダイナミクスの調査

> 当時の調査記録です。基準は `refactor/design-alignment` の `8a8d03f7`、日付は 2026-11-24 です。§1〜§7 は以後の変更を反映しません。§8 はドループ型 GFM の実装の記録です(2026-12-10)。

利用者から「フェーザ解析の GUILDA で GFM(グリッドフォーミング)/GFL(グリッドフォローイング)インバータのダイナミクスを実装できるか、どんなダイナミクスか」と問われ、調べた結果のメモです。

## 読み方

- **[確認済み]** リポジトリのファイルを読んで確かめたこと(パスを添えます)。
- **[推測・未確認]** 一般的な知識や記憶に基づくことで、文献やコードの実行では確かめていないこと。
- **[未決]** 方針として決まっていないこと。
- パスは、ことわりがなければリポジトリの根からの相対パスです。

## 1. 結論

フェーザ(RMS)解析の GUILDA でも、GFM/GFL インバータの制御のダイナミクスは実装できます。GUILDA は送電網を代数方程式 I = Y V で表すので、扱えるのは数 Hz〜十数 Hz 程度までの時間スケールの動特性に限ります。PSS/E や PowerFactory の RMS モデル、WECC の汎用モデルと同じ考え方です。[推測・未確認: 商用ツールと WECC モデルの粒度は一般的な知識によります]

## 2. 時間スケールとフェーザで表せる範囲

| 動特性 | 帯域の目安 | フェーザで表せるか |
|---|---|---|
| PWM・スイッチング・高調波 | kHz 以上 | 不可(平均化で無視) |
| LCL フィルタの共振 | 数百 Hz〜kHz | 不可 |
| 電流制御ループ | 数百 Hz〜1 kHz | 代数式か 1 次遅れで近似 |
| 電圧制御ループ(GFM) | 数十〜数百 Hz | 近似すれば可(境界) |
| PLL(GFL) | 数〜数十 Hz | 可(弱系統では境界) |
| P/Q 制御・ドループ・仮想慣性・直流リンク | 0.1〜数 Hz | 可(主な対象) |

[推測・未確認: 帯域は一般的な目安で、機器と文献で異なります]

- 送電線のインダクタンスの動特性を無視しているので、それと同じくらい速いインバータのループを詳しく書いても精度は上がりません。
- GUILDA は正相のみの平衡モデルなので、不平衡と負相電流の制御は扱えません。[推測・未確認: 送電網が正相の単相等価で表されていることからの判断で、コードでは確かめていません]

## 3. GFL で実装できるダイナミクス

[推測・未確認: 一般的なモデル化の知識によります]

- **PLL**: 端子電圧の q 軸成分 V_q を 0 にする PI 制御で、状態は 2 個程度です。弱系統での不安定化はある程度まで再現できます(数十 Hz を超える現象は再現できません。§6 を見てください)。
- **外側の制御**: P/Q、または直流電圧 Vdc と Q の PI 制御と、測定のフィルタ。
- **電流制御**: 代数式(I = I_ref)か、1 次遅れ T·İ = I_ref − I で近似します。
- **電流制限と FRT**: 有効電流と無効電流のどちらを優先するか、電圧低下時の無効電流の注入。式は滑らかではありません(非平滑)。
- **直流コンデンサと電源**。

WECC の REGC/REEC/REPC 系のモデルがこの粒度です。

## 4. GFM で実装できるダイナミクス

[推測・未確認: 一般的なモデル化の知識によります]

- **ドループ**: ω = ω0 − m_p (P_f − P_ref)。電力の測定の低域通過フィルタ(LPF)が実質の慣性になります。Q-V のドループも同じ形です。
- **VSM/VSG**: M ω̇ = P_ref − P − D ω。
- **dVOC、マッチング制御**。
- **内部の電圧源と仮想インピーダンス、電圧振幅の PI 制御**。
- **電流制限**: 仮想インピーダンスを大きくする方式と電流を飽和させる方式で、過渡安定性が大きく変わります。GFM のモデル化で最も難しいところです。

WECC に GFM の汎用モデル(ドループ型と VSM 型)があるというのは記憶に基づくもので、確かめていません。[推測・未確認]

## 5. GUILDA の現状

[確認済み] 基準 `8a8d03f7` でファイルを読みました。

### 5.1 `_GUILDAobject/+component/+GFMInverter/@VSG_classical`(キー `gfm-vsg-classical`)

- 状態は `delta`, `omega` の 2 個、入力は `Pref`, `Vref`、パラメータは `M`, `D`, `Xd`, `Xq`, `alpha` です(`VSG_classical.m`)。
- 古典モデルの発電機と同じ動揺方程式で、電流を `alpha` だけ回して母線へ入れます。動揺方程式の電力は回す前の仮想電力 P̃ です(`fcn_dx.m`、経緯は [vsg-virtual-power.md](vsg-virtual-power.md))。
- クラスの説明に「The inverter internals and the inner control loops are not modeled.」とあり、インバータの内部と内側のループはモデル化していません。

### 5.2 `_GUILDAobject/+component/+GFLInverter/@Static`(キー `gfl-static`)

- 状態は 0 個、入力は `Pref`, `Qref` で、電圧によらず一定の電力を注入します(I = conj((Pref + jQref)/V)、`Static.m`)。
- 内部と内側のループはモデル化していません(クラスの説明による)。

### 5.3 `_GUILDAobject/+component/未+GFM/`(未完成)

- フォルダ名の `未` のため MATLAB のパッケージとしては使えず、中のクラスは古い名前 `component.GFM.*` を継承しています。インタフェースも古い形(`get_nx`, `get_dx_constraint`, `naming_state`)で、現行の `fcn_dx` / `fcn_I` / `Jacobi_*` の形ではありません。
- `Inverter.m`(`Component` を継承): LC フィルタの dq の状態 6 個(`is_dq`, `v_dq`, `i_dq`)に、制御器・基準モデル・直流電源の状態を足します(`get_nx`)。フィルタの式は `d_isdq`, `d_vdq`, `d_idq` で、パラメータは `Inverter.csv`(R, L, C, L_g, R_g, n)です。Sbase・Vbase から基準量を計算する仕組み(`calc_base`)があります。
- `+controller/low_level_cascade.m`: 電圧と電流の 2 段の PI 制御で、状態 4 個です。パラメータは `low_level_cascade.csv`(Kv_p, Kv_i, Ki_p, Ki_i, iac_max)。
- `+ReferenceModel/`: `droop.m`(状態 2)、`vsm.m`(状態 3)、`vsm1axis.m`(状態 4)。`dVOC.csv` と `matching.csv` はパラメータだけで、`.m` はありません。
- `+DCsource/`: `Vconstant.m`(一定電圧)と `Delay1order_model.m`(1 次遅れ、状態 2)。
- 組み合わせのクラス: `droop.m`, `droop_DC1order.m`, `droop_DCconst.m`, `vsm_DC1order.m`, `vsm_DCconst.m`, `vsm1axis_DCconst.m`。

[推測・未確認] 送電網は代数式なのに、フィルタを EMT の粒度(インダクタとコンデンサの微分方程式)で書いているので、時間スケールが合わず、方程式が stiff になるおそれがあります。実行して確かめてはいません。

## 6. 方針の案

[未決] 以下は案で、ユーザーの決定はまだです。

- **推奨**: 内側のループを代数式か 1 次遅れで近似し、ブロックを段階的に足します。
  - GFL: PLL + P/Q 制御 + 電流の 1 次遅れ + 電流制限で、状態 4〜6 個程度。
  - GFM: ドループ/VSM + 電力のフィルタ + 電圧制御 + 仮想インピーダンス + 電流制限で、状態 3〜6 個程度。
  - 既存の線形化・縮約・寄与度の抽出がそのまま使えます。
- `未+GFM` の方式(フィルタを EMT の粒度で書く)は、送電網の動特性も入れる拡張を前提にしない限り勧めません。
- 電流制限を滑らかな関数で近似するか、イベントで切り替えるか(線形化とヘッセ行列に影響します)。[未決]
- PLL の不安定は数十 Hz を超えると EMT が必要なので、ドキュメントに再現できる範囲を明記します。

## 7. 今後の進め方

ユーザーが決めました(2026-11-24)。

1. ユーザーが、モデルの定義、妥当性の確認、そのモデルによるシミュレーション結果を含む文献を用意します。
2. その後、GUILDA に実装してシミュレーションし、文献のシミュレーション結果をテストの参照値として比較します。

文献はコーディネータが選び、ドループ型 GFM を実装しました(§8)。

## 8. ドループ型 GFM の実装(`feature/gfm-droop`、2026-12-10)

ブランチ `feature/gfm-droop`(`refactor/design-alignment` の `5d53238` から分岐、未 push)。テストは guilda-verification の
detached コミット(`+DebugScript/test_F136_gfm_droop.m` と `GFMDroop_InfiniteBus/+TimeResponse`)。

### 8.1 選んだ文献

- [A] W. Du et al., "Positive-Sequence Modeling of Droop-Controlled Grid-Forming Inverters for Transient Stability
  Simulation of Transmission Systems," IEEE Trans. Power Del. 39(3), 2024, doi:10.1109/TPWRD.2024.3376245
  (受理原稿 <https://www.osti.gov/servlets/purl/2477606>)。テストの参照。
- [B] PNNL-35110, "Model Specification of Droop-Controlled, Grid-Forming Inverters (REGFM_A1)," 2023
  (<https://www.osti.gov/servlets/purl/2229442>)。パラメータの名前・範囲と制御ブロック(Fig. 3)。
- 理由: 正相(フェーザ)モデルを PSCAD の EMT と比べて検証済みで、一機無限大母線系の条件と数値が本文と Table II・III にある。

### 8.2 実装したもの [確認済み]

`component.GFMInverter.Droop`(キー `gfm-droop`、`_GUILDAobject/+component/+GFMInverter/@Droop/`)。

- 状態 7 個: `delta`(δdroop、系統の基準座標)、`Pf`、`Qf`(時定数 T の 1 次遅れ)、`xPmax`、`xPmin`、`xQmax`、`xQmin`
  (電力制限の積分器)。入力 `Pset`、`Vset`。出力 `Pf`、`Qf`。
- パラメータ 17 個([A] の記号): `XL, mp, mq, T, Pmax, Pmin, kpP, kiP, wLLim, wHLim, Qmax, Qmin, kpQ, kiQ, VLLim, VHLim, Imax`。
  `parameter.csv` の `DuTPWRD2024` は Table II と Table III(XL = 0.15)の値。
- 式: dδ/dt = 2π f0 (mp (Pset − Pf) + Δω)、E = Vset − mq Qf + ΔV、I0 = (E e^{jδ} − V)/(jXL)。Δω、ΔV は [A] Fig. 3 の
  上下 2 経路の PI(出力の飽和つき)。[B] の VFlag = 0(内部電圧のドループ)に当たる。
- 電流制限: |I0| > Imax のとき [A] Fig. 9 の仮想抵抗 Re を XL に直列に入れ、|I| = Imax にする(`fcn_I` の中の条件分岐。代数式)。
- 平衡点: E = V + jXL I から δ と |E|、Pset = P、Vset = |E| + mq Q(Qset = 0、[B] の QVFlag = 1 の初期化)、積分器 0。
  P、Q が上下限の外側のときは、その制限の積分器を区間の端(例: Q > Qmax なら xQmax = VLLim)に置き、
  出力を設定値に吸収する(Pset = P − Δω/mp、Vset = |E| + mq Q − ΔV)。|I| > Imax のときは平衡点になりません。
- メソッドは VSG_classical と同じ組(`fcn_dx`、`fcn_I`、`fcn_Y`、`fcn_Mass`、`Jacobi_dx/I/Y`、`get_equilibrium`、`getCompPQ`、
  `get_spring_node`)。`get_hessian` はエネルギー関数の形にならないため作っていない(Component の既定のまま)。
  `fcn_*` と `Jacobi_*` は Static(`Jacobi_I` が制限中に `fcn_I` の差分を使うため)。
- `fcn_I` は 2 つ目の出力 `l_limited`(制限中か)を返す。新しいクラス・ほかのクラスの公開メソッドは追加していない。
- `functionSignatures.json` は `GUILDA.update_keymap(Signature=true)` で変化なし(キーの選択肢は実行時に keymap から作るため)。

### 8.3 近似・文献との違い

- **出力に周波数がない**: 周波数偏差 mp (Pset − Pf) + Δω は入力 Pset を含み、GUILDA の規則(出力は入力によらない)に反するため、
  出力は `Pf`、`Qf` にした。依頼(VSG_classical と同じく周波数偏差を出力)と違う。[未決]
- **VFlag = 1(端子電圧の PI 制御)は実装していない**: [A] の Table II にその定数がなく、状態が 2 個増えるため。
- **ωLLim・ωHLim の符号**: Table II は ωLLim = 0.1、ωHLim = −0.1 だが、Fig. 3(a) の配置と Q 側の VLLim = −1、VHLim = 1 に合わせて
  `wLLim = −0.1`(上側の経路の下限)、`wHLim = 0.1`(下側の経路の上限)とした。表の符号の誤記と判断 [推測]。
- **電流制限の角**: [A](仮想抵抗、電流の角が変わる)と [B] §3.3(角はそのまま、大きさだけ Imax)は違う。[A] を採用した。
  [計測] 一時的に [B] の形にすると 0.45 s の地絡でも脱調せず、[A] の結果(脱調)を再現できなかった。
- **電流制限の丸め**: Re = sqrt(g)(g = |E e^{jδ} − V|²/Imax² − XL²)は g = 0 で微分が無限大で、0.45 s の地絡の再同期の時点
  (約 2.08 s)で制限の内外の動きが切り替えの面へ向かう滑り運動になり、ode15s・ode23t とも止まった [計測]。
  Re を g^1.5/(g + 1e-5)(C1)に丸めた。|I| の超過は最大 4.3e-4(相対)、ボルト地絡で 2.00008 pu。
  ほかに試した形(Re = sqrt(g + ε²) − ε、角だけを丸める形、g/sqrt(g + ε²))は、超過が大きいか、同じ所で止まった。
- **制限の積分器**: 平衡点で積分器は区間の端 0 にある。AVR_ST1 と同じ「端で外向きなら 0」の non-windup では端で右辺が
  不連続になり、`validate` の差分のヤコビアンが FAIL(差 1e6 程度)、線形化に 0 固有値が 4 個出た。そこで変化率を
  [K (下限 − x), K (上限 − x)](K = 1000 1/s)に切り詰める形にした(Lipschitz 連続)。平衡点の線形化ではこの 4 個が固有値 −1000 になる。
- **線形化**: 制限していない点でだけ意味がある。制限中の `Jacobi_I` は `fcn_I` の中心差分(シミュレーション用)。
- **無限大母線**: クラスがないので `gen-classical`(M = 1e6 s、D = 0、Xd = Xq = 1e-4)で近似し、系統電圧の段階変化は入力 `Vfield` に
  −0.2 倍を加えて与えた(段階後 0.80005 pu)。

### 8.4 テスト結果 [計測](MATLAB R2026a)

単体テスト `test_F136_gfm_droop`(6 件、すべて合格): 構築とパラメータ、40 点(制限の経路と電流制限の点を含む)の解析的ヤコビアンと
差分の一致、電流制限(|I| = Imax、角は Fig. 9、切り替えで連続)、平衡点(dx 残差 < 1e-10)と `validate`、外乱なしで留まる、
線形化(固有値 −1000 が 4 個、不安定なしで ODE と DAE が一致)、GFM 2 台の独立系統での Pset の段階変化(定常で両台の周波数が一致し、
Δω = −mp ΔP2 = mp (ΔPset − ΔP1) が 1e-6 以内)、端子の地絡からの回復。

[A] §V の再現(`GFMDroop_InfiniteBus/+TimeResponse`):

| ケース | 本文の記述 | GUILDA | 判定 |
|---|---|---|---|
| A: Vg 1 → 0.8 | Vt が 0.86 に下がる | 0.8831(線路の式で P、Q、Vg から求まる値と一致) | 差あり |
| A | Q は Qmax = 0.44 に保持 | 0.4400 | 一致 |
| A | 約 0.1 s で定常 | Q が ±0.01 に入るまで 0.050 s | 一致 |
| A | 周波数は 60 Hz に戻る | 3 s で −1.3e-6 Hz | 一致 |
| B: 0.1 s 地絡 | P、Q ≈ 0 | 0 | 一致 |
| B | \|I\| は 2 に制限 | 2.00008 | 一致 |
| B | δdroop は増えて事故前に戻る | +0.204 rad、3 s で −8.3e-5 rad | 一致 |
| C: 0.45 s 地絡 | δdroop は事故前に戻らない | 6.4630 rad = δ0 + 2π − 0.0008(1 回の極すべりの後に再同期) | 一致 |

図との比較(目で読んだ値、参考): ケース C の P の最小 −1.92(図 約 −2)、f の最大 64.5 Hz(約 64)、δ の最終値 6.46(約 6.4)。
事故前の δdroop 0.181(図 約 0.15)と Q −0.039(図 約 −0.1)は差がある。ケース A の Vt の差とともに、文献の系統に本文にない要素
(無限大母線の内部インピーダンスなど)があると考えられる [推測]。

### 8.5 しなかったこと

- [A] §VI の修正 IEEE 39 母線系: PSS/E の動特性データで、GUILDA の IEEE39 とは一致しないため置いていない。
- VSM 型(REGFM_B1)と GFL は後続。

## 9. PLL と電流制御を持つ GFL の実装(`feature/gfl-pll`、2026-12-11)

ブランチ `feature/gfl-pll`(`refactor/design-alignment` の `2bd1c6d` から分岐、未 push)。テストは guilda-verification の
コミット `b979e113`(detached の `1a50f8e1` を verification の main に cherry-pick したもの。`+DebugScript/test_F138_gfl_pll.m` と `GFLPLL_SMIB/+Linear`、`GFLPLL_SMIB/+TimeResponse`)。
F137 は別の worktree(誘導機)が使っていたため F138 にした。

### 9.1 選んだ文献

- [A] EPRI 3002027129, "Model User Guide for Generic Renewable Energy System Models," 2023(Technical Update)、§4.1、
  Fig. 4-3(REGC_C)と Table 4-2。モデルの構造とパラメータ名。
- [B] T. Xue et al., "A complete internal voltage-based RMS model of grid-connected VSC for weak grid instability
  studies," ICoPESA 2024, doi:10.1109/ICOPESA61191.2024.10743601。定量テスト ①(SCR を下げたときの固有値)と既定値。
- [C] M. G. Taul et al., "An overview of assessment methods for synchronization stability of grid-connected converters
  under severe symmetrical grid faults," IEEE Trans. Power Electron., 2019, doi:10.1109/TPEL.2019.2892142。定量テスト ②。
- 定性比較のみ: D. Ramasubramanian et al., "Parameterization of generic positive sequence models ...," EPSR 213, 2022。
  REGC_C の電流ゲインに EMT モデルと同じ値(0.5、20)を使い、PLL ゲインだけ下げた例(§3.1)。弱い系統(SCR 5 → 3)で
  減衰の悪い振動から持続振動になる傾向は、GUILDA の SCR を下げたときの傾向(9.4)と同じ向き。数値の比較はしていない。

### 9.2 実装したもの [確認済み]

`component.GFLInverter.PLL`(キー `gfl-pll`、`_GUILDAobject/+component/+GFLInverter/@PLL/`)。

- 状態 6 個: `theta`(PLL の d 軸の角、系統の基準座標)、`xPLL`(PLL の PI の積分器、rad/s)、`xIp`、`xIq`(電流 PI の積分器)、
  `Ed`、`Eq`(PLL 座標の電源電圧、時定数 Te の遅れ)。入力 `Ipcmd`、`Iqcmd`。出力 `P`、`Q`、`Vt`、`Ip`、`Iq`、`dwPLL`
  (いずれも入力によらない)。
- パラメータ 11 個([A] Fig. 4-3・Table 4-2 の名前): `re, xe, Te, Kip, Kii, Kppll, Kipll, wmax, wmin, Imax, dqflag`。
- 式([A] Fig. 4-3): Vtd + jVtq = V e^{−jθ}、Ip + jIq = I e^{−jθ}(網の解から測った電流)。
  dθ/dt = sat(Kppll Vtq + xPLL, [wmin, wmax])、dxPLL/dt = Kipll Vtq。i = sat(Kip (Icmd − Ip) + xI)(電流 PI の出力)、
  dxI/dt = Kii (Icmd − Ip)。Te dE/dt = Vtd + jVtq + (re + jxe) i − E(PLL 座標)。I = (E e^{jθ} − V)/(re + jxe)。
  Iq は q 成分そのもの(PLL がそろうと Q = −|V| Iq。[A] の Eq = Vtq + Iq re + Id Xe と [B] の Igq と同じ符号)。
- 電流制限: 電流 PI の出力を、dqflag = 0(Q 優先)なら Iq を ±Imax、Ip を ±sqrt(Imax² − Iq²) に、dqflag = 1 なら逆の順に制限。
  PLL の出力は [wmin, wmax]。積分器は gfm-droop と同じ形の non-windup(変化率を K·(制限 − PI 出力) に切り詰め、K = 1000 1/s)。
- 平衡点: θ = ∠V、xPLL = 0、Icmd = xI = I e^{−jθ}、E = (V + (re + jxe) I) e^{−jθ}。|I| > Imax のときは平衡点にならない。
- `parameter.csv` は 1 行(`XueICoPESA2024`): re = 0.004、xe = 0.08、Kip = 0.22、Kii = 95、Kppll = 65、Kipll = 2097([B] Table 1)、
  Te = 0.0083([A] の典型値)、wmax = 999、wmin = −999、Imax = 1.5、dqflag = 0(仮定、9.3)。
- メソッドは gfm-droop と同じ組(`fcn_dx`、`fcn_I`、`fcn_Y`、`fcn_Mass`、`Jacobi_dx/I/Y`、`get_equilibrium`、`getCompPQ`、
  `get_spring_node`)。`Jacobi_*` は制限なしでは解析的、制限中は `fcn_dx` の中心差分。`fcn_dx` は 2 つ目の出力 `l_limited` を返す。
- パラメータの読み込み(表・struct・parameter.csv の名前・既定の行)は GFM の抽象クラスにあるが GFL の抽象クラスにはないため、
  PLL のコンストラクタに同じ処理を書いた(既存クラスは変えていない)。`functionSignatures.json` は `GUILDA.update_keymap(Signature=true)`
  で変化なし(キーは実行時に keymap から作る)。

### 9.3 仮定と、REGC_C から省いたもの

- **既定値の仮定**: Te は [B] のモデルにないため [A] の典型値 8.3 ms。Imax は [A] の範囲 1〜1.5 の上端 1.5([B] の運転点 P = 1、
  SCR 2 で |I| ≈ 1.1 になり、平衡点で制限に当たらない余裕をとるため)。wmax・wmin は [A] が「OEM」とする値で、制限しない大きさ ±999 rad/s。
- **Te の座標**: [A] の図は Ed、Eq の計算の後に 1/(1 + sTe) を置くので、PLL 座標で遅らせ、e^{jθ} で網の座標に戻している。
  網の座標で遅らせる実装もありうる [未確認、文献に記述なし]。
- **省いたもの**: 事故後の有効電流の変化率制限 rrpwr、無効電流の変化率制限 iqrmax・iqrmin、電圧の測定フィルタ Tfltr、
  低電圧での PLL の凍結 vdip(凍結すると [C] の脱調が起きないため、PLL は常に追従する)、電流の指令を作る外側ループ(REEC)。
- **Ipmin**: [A] の Imin を −Ip の上限と同じ大きさにした(蓄電池のように吸収もできる)。発電だけに限る設定はない。

### 9.4 文献との比較 [計測](MATLAB R2026a)

**[B] Xue et al.(`GFLPLL_SMIB/+Linear`)**: 線路 R/X = 0.1、|Z| = 1/SCR、P = 1、Q = 0、無限大母線 |V| = 1(運転点は仮定)。
[B] のゲインをそのまま入れ(Ramasubramanian 2022 の例と同じ扱い)、外側ループ(直流電圧・無効電力の PI)と直流側はない。

| 量 | 文献 | GUILDA(Te = 8.3 ms) | Te = 5 ms | Te ≤ 2 ms | 文献の式 (2)〜(14) を独立に実装 |
|---|---|---|---|---|---|
| SCR 6 | 安定 | 安定(−4.9 1/s) | 安定 | 安定 | 安定 |
| SCR 2 | 不安定 | 不安定(+9.7 1/s) | 不安定(+4.8) | 安定 | 安定(−10.9、外側ループあり) |
| 不安定なモード | 23.3 Hz(dq)= 73.3 Hz | 8.5 Hz | 10.3 Hz | – | –(臨界モードは 5.3 Hz) |
| 安定境界 | SCR 2.2〜2.3 | SCR 4.6 | SCR 2.8 | 2 まで安定 | 2 まで安定 |

- 原因 1: [B] の式と Table 1 の値そのものが [B] の結果を出さない。電流ループのモードは 67〜79 Hz で強く減衰し、23 Hz 付近に
  モードがない。PLL ゲインの単位(rad/s・Hz・V 基準)や電流 PI の時間の基準を変えても SCR 2 で不安定にならなかった
  (スクリプトにない試算)。本文にない要素(測定フィルタ、RMS ソルバの刻み 0.3 ms、運転点など)によると考える [推測]。
- 原因 2: 構造の違い。[B] は L フィルタの電流を状態に持ち、電圧のフィードフォワードが遅れなく効く。REGC_C は E = Vt + Z i を
  Te で遅らせるので、端子電圧のフィードフォワードも遅れ、それが 6〜15 Hz のモードを不安定にする(Te が長いほど境界の SCR が高い)。
  Te → 0 では [B] の式(外側ループなし)に近い固有値(4.5〜5 Hz、実部 −28〜−33)になる。
- 原因 3: 外側ループがない。[B] の式では外側ループが SCR 2 の臨界モードの実部を −26.8 から −10.9 に上げる。
- 合わせ込みはしていない(Te の感度は表のとおり、どの Te でも 23.3 Hz と境界 2.2〜2.3 は同時には出ない)。
- **フェーザ近似の有効範囲**: 73.3 Hz の共振は dq 座標で 23.3 Hz(= 0.47 f0)。GUILDA の網は 50 Hz の代数式 I = YV なので、
  dq で f の振動を、相の量の 50 ± f Hz の成分を 50 Hz のインピーダンスで計算する。23.3 Hz では 73.3 Hz の成分の線路の
  リアクタンスが実際の 1.47 倍、26.7 Hz の成分が 0.53 倍のはずを 1 倍とするので、近似の有効範囲の端。[B] 自身も RMS の境界が
  EMT より早く現れると述べている。GUILDA の臨界モード(6〜15 Hz)は範囲の内側だが、境界の値は EMT と一致しないと考えるべき。

**[C] Taul et al.(`GFLPLL_SMIB/+TimeResponse`)**: 電源の電圧を 0.05 pu に下げ、Iqcmd を −1(1 pu の無効電流)にする。

| ケース | 文献 | GUILDA | 文献の準静的モデル(独立に実装) | 判定 |
|---|---|---|---|---|
| Case 1(Kp 0.4、R 0.04) | 脱調 | 脱調(1 s 後 δ = −88.4 rad、f = 12.8 Hz) | 脱調(δ = −91.9 rad) | 一致 |
| Case 2(Kp 2、R 0.04) | 同期 | δ = −0.9256 rad(平衡点 −0.9257)、50 Hz | δ = −0.927 rad | 一致 |
| Case 3(Kp 0.4、j0.1) | 同期 | δ = 0、周波数の変化なし | δ = 0 | 一致 |

- 仮定: Table II の PLL ゲインは V 単位(正規化なし)なので、1 pu = 相電圧の波高値 326.6 V(dq は振幅不変)として
  Kppll = 326.6 Kp、Kipll = 326.6 Ki。換算しないと PLL が遅すぎ、どのケースも 1 s の間に脱調しない(準静的モデルの試算)。
  電流ループは PR 制御器を dq の PI とみなし Kip = 20/Zb = 0.919、Kii = (Kr/2)/Zb = 229.7、Te = 0.15 ms(1.5 サンプル)、
  xe = 0.11(Lcf + Lgf)、re = 0。事故前の電流は 0(δi = 0)。
- 文献の実験(Fig. 15)の Case 3 は周波数が 46〜54 Hz で振れるが、GUILDA の網はリアクタンスが周波数によらない代数式なので、
  誘導性の線路で無効電流を流しても Vtq = 0 のままで、周波数は動かない(準静的モデルも同じ)。

### 9.5 テスト

単体テスト `test_F138_gfl_pll`(5 件): 構築とパラメータ(表・struct・名前、知らない名前でエラー)、60 点(制限なし・電流制限・
PLL の制限、Q 優先と P 優先)の解析的ヤコビアンと差分の一致と getCompPQ・出力の P、Q、電流制限の Q 優先・P 優先の値、
平衡点(残差 < 1e-10)と `validate`、出力の値、SCR 4 の固有値が GUILDA を使わない REGC_C の一機無限大母線モデルと 1e-4 以内で一致
(Te = 8.3 ms で 10.8 Hz の不安定なモード、Te = 1 ms で安定)、記述子形式も同じ固有値、外乱なしで留まる、
[C] の Case 1 の脱調と Case 2 の平衡点。

model・powerflow・simulate・linearize の small と medium 全体(R2026a)はすべて成功した(medium: 合計 995 件、PASS 992、SKIP 3、FAIL 0)。

### 9.6 未解決

- [B] の 23.3 Hz と境界 2.2〜2.3 は再現できない(9.4)。[B] の RMS モデルの実装の詳細(フィルタ、ソルバ)が分からない限り、
  これ以上は調べられない。
- [決定済み] 既定の Te は 8.3 ms のままにする(ユーザーの決定、2026-12-11)。[B] のゲインと組み合わせると SCR 4.6 未満で不安定になる。
- GFL の抽象クラスにパラメータの読み込みを移すかどうか(GFM と同じ形にする)[未決、既存クラスの変更なので今回はしていない]。
- 外側ループ(REEC、[B] の直流電圧・無効電力の PI)はローカル制御器として別に作る必要がある [未着手]。
