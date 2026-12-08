# IEEJ_EAST10 の ODE と DAE の固有値（handson-method-candidates の (iii)）

基準: `refactor/design-alignment` の `9038f8d`（2026-12-09）。MATLAB R2026a。`notes/handson-method-candidates.md` の「GUILDA の問題 (iii)」（「IEEJ_EAST10 で `get_sys(Type="ODE")` と `Type="DAE"` の固有値が合わず、ODE では不安定な固有値が出る」）を調べた記録です。ハンズオンの基準 `063b49f` から `9038f8d` までに `_GUILDAsystem` と `_GUILDAobject` の変更はありません [事実]。

## 結論

- **GUILDA の固有値（`ResultLIN.get_eigenvalue`、`pole`、`eig` に ss を渡したもの）は、ODE と DAE で一致します。** 調べた 6 系統 × 制御器の有無、IEEJ_EAST10 の peak / night、GFL・VSG に置き換えた場合の、すべてで一致しました [事実]。SolverLIN の静的な消去（`SolverLIN.reduce`）にバグは見つかりませんでした。**GUILDA のコードは直していません。**
- **食い違いは、ODE の `A` だけで `eig(A)` を計算すると出ます** [推測: (iii) の観察の原因]。GUILDA の `"ODE"` は `E dx/dt = A x + B u` の記述子形式で、`E` は単位行列ではありません（発電機の `M`、`Td'` など）。IEEJ の系統に制御器を付けると、`E` は**特異**（AVR_DC1 の `Vtr` の行が 0）で、非対角の成分（`Vst` の行の `-Kst`）も持ちます。`eig(res.A)` はこの `E` を無視するので、IEEJ_EAST10（night、`LocalController=true`）では実部 +1.68 の「不安定な固有値」が出ます。正しい値は `eig(res.A, res.E)` の有限な固有値で、実部の最大は −0.061（安定）です。
- `_GUILDAtutorial/Supplement_CheetSheet.mlx` に `sys = net.get_sys(); eig(sys.A)` という例があります [事実]。この例は `E` を無視するので、上の誤りを招きます。`Step8_Linearization.mlx` は「E は単位行列とは限らないので、固有値は eig(res.A, res.E) で求めます」と正しく書いています [事実]。この調査では `_GUILDAtutorial` には触れていません（共通の指示で禁止）。

## 計測 [事実]

`get_eigenvalue` は `(A, E)` の有限な一般化固有値です。「最大の実部」は、絶対値が 1e-4 以下の固有値（角度と周波数の共通モード）を除いた値です。「距離」は、ODE の各固有値から一番近い DAE の固有値までの距離の最大です。

### 既定（`Section="peak"`）と制御器の有無

| 系統 | `LocalController` | 固有値の数 ODE / DAE | 最大の実部 ODE / DAE | 距離 | `eig(res.A)`（E を無視） | ODE の E が 0 の行 / 非対角の数 |
|---|---|---|---|---|---|---|
| IEEE9bus | false | 9 / 9 | −0.0283 / −0.0283 | 3.9e-13 | −0.793 | 0 / 0 |
| IEEE9bus | true | 21 / 21 | −0.0069 / −0.0069 | 2.6e-12 | **+4.89** | 6 / 0 |
| IEEE68bus | false | 48 / 48 | +0.1004 / +0.1004 | 1.2e-12 | +0.529 | 0 / 0 |
| IEEE68bus | true | 112 / 112 | −0.0052 / −0.0052 | 6.8e-11 | **+45.5** | 32 / 0 |
| IEEJ_EAST10 | false | 60 / 60 | +0.0334 / +0.0334 | 9.9e-10 | +0.0132 | 0 / 0 |
| IEEJ_EAST10 | true | 130 / 130 | −0.0086 / −0.0086 | 4.9e-13 | **+1.65** | 10 / 10 |
| IEEJ_EAST30 | false | 180 / 180 | +0.00056 / +0.00056 | 1.6e-5 | +0.0271 | 0 / 0 |
| IEEJ_EAST30 | true | 390 / 390 | −0.0086 / −0.0086 | 1.8e-12 | **+0.99** | 30 / 30 |
| IEEJ_WEST10 | false | 60 / 60 | +0.0688 / +0.0688 | 3.1e-7 | +0.0455 | 0 / 0 |
| IEEJ_WEST10 | true | 130 / 130 | +0.0011 / +0.0011 | 3.7e-13 | +2.15 | 10 / 10 |
| IEEJ_WEST30 | false | 180 / 180 | +0.2043 / +0.2043 | 8.8e-7 | +0.139 | 0 / 0 |
| IEEJ_WEST30 | true | 380 / 380 | +0.0048 / +0.0048 | 1.5e-12 | +1.36 | 30 / 30 |

- `LocalController=false`（今の既定）で最大の実部が正の系統は、`notes/generator-controller-slots.md` §8 の表と同じ値です。ODE と DAE の違いではありません。
- IEEJ_EAST30 の距離 1.6e-5 は、0 に近い条件の悪い固有値（`condeig` ≈ 1e9、generator-controller-slots.md §8）の揺れです。最大の実部の符号は変わりません。
- `eig(res.A)` は制御器がないときも値が違います（E の対角が 1 でないため）。制御器があると E が特異になり、大きく外れます。

### IEEJ_EAST10、ハンズオン RF の系統（`Section="night", LocalController=true`）

| 置き換え | 最大の実部 ODE / DAE | 距離 | `eig(res.A)` |
|---|---|---|---|
| なし | −0.0609 / −0.0609 | 5.6e-13 | **+1.68** |
| B010 を `gfl-static` | −0.0924 / −0.0924 | — | — |
| 4 台を `gfl-static` | −0.1100 / −0.1100 | — | — |
| 5 台を `gfl-static` | −0.1100 / −0.1100 | — | — |
| B010 を `gfm-vsg-classical`（R = 0.05） | −0.1094 / −0.1094 | 7.9e-13 | +0.105 |
| B010 を `gfm-vsg-classical`（D = 0） | −0.0562 / −0.0562 | 4.1e-13 | +1.57 |
| 5 台を `gfm-vsg-classical`（R = 0.05） | −0.1100 / −0.1100 | 5.6e-13 | +0.072 |
| 5 台を `gfm-vsg-classical`（D = 0） | −0.0144 / −0.0144 | 4.6e-13 | +1.16 |

- 同じ系統で、ほかの計算方法も比べました: `res.get_eigenvalue("ODE")`、`res.get_eigenvalue("DAE")`、`pole(net.get_sys(Type="ODE", Format="ss"))`、`eig` に ss を渡したもの、DAE の `eig(A, E)` の有限な値。どれも −0.0609 です。
- `get_ss("ODE", Form="absorbed")` も E が単位行列になりません。`Vtr` の行は E = 0 のまま残ります（help のとおり）。そのため、`eig(sA.A)` も +0.30 になり、合いません。

### E が単位行列でない理由

- [事実] `SolverLIN.reduce` の help は、ODE を `E_dd dx_d/dt = (A_dd - A_da A_aa^-1 A_ad) x_d + ...` と書きます。`ResultLIN.get_ss` の help も `E dx/dt = A x + B u` と書きます。E を残すのは仕様です。
- [事実] `controller.avr.AVR_DC1/fcn_Mass.m` の質量行列は `[ttr 0 0 0; 0 tap 0 0; 0 0 tex 0; 0 0 -kst tst]` です。IEEJ の系統は `ttr = 0` なので `Vtr` の行が 0 で、`Vst` の行に非対角の `-kst` があります（10 機の系統で 10 行ずつ）。
- [事実] 消去する母線電圧の行列 `A_aa` の逆数条件数は、IEEJ_EAST10 で 1.6e-3、ほかの系統でも 3e-4 以上です。消去の数値の誤差は問題になりません。DAE の指数の問題もありません（有限な固有値の数が ODE の次数と同じです）。

## 見送ったこと

- GUILDA のコードは変えていません。バグではないためです。検証リポジトリにもテストを足していません。
- (iii) の文を書いた人の手順は、記録がないので確かめていません [未確認]。上の「`eig(A)` で E を無視した」は、数値が「ODE で不安定な固有値」と合う一番もっともな説明です [推測]。

## ユーザーへの選択肢（仕様に関わるもの、未実装）

1. **何もしない（推奨）。** 文書だけを直します: `Supplement_CheetSheet.mlx` の `eig(sys.A)` を `sys.get_eigenvalue()`（または `eig(sys.A, sys.E)`）にします。`_GUILDAtutorial` を書き直す担当が直します。
2. `ResultLIN.A` を読んだときの注意を help に足します（「E は単位行列とは限らない。固有値は `get_eigenvalue` か `eig(A, E)`」）。`ResultLIN` は別の担当のファイルです。
3. ODE の `E` を単位行列にします（時定数 0 の状態もさらに消去する）。`Type="ODE"` の状態の数と名前が変わる仕様の変更で、`get_contribution` などの全部に影響します。推奨しません。

## 再現の手順

```matlab
% guilda-verification の checkout で、GUILDA_ROOT をこの worktree にして
setup_guilda
net = network.IEEJ_EAST10(Section="night", LocalController=true);
net.initialize();
res = net.get_sys();                         % 既定の Type は "ODE"
lO  = res.get_eigenvalue("ODE");
lD  = res.get_eigenvalue("DAE");
f   = @(l) max(real(l(abs(l) > 1e-4)));
[f(lO), f(lD)]                               % -0.0609  -0.0609（一致）
f(eig(res.A))                                % +1.68（E を無視した誤り）
l = eig(res.A, res.E);  f(l(isfinite(l)))   % -0.0609（特異な E のため Inf を含むので、有限な値だけ）
nnz(all(res.E == 0, 2))                      % 10（AVR_DC1 の Vtr の行）
```

表の数値を出したスクリプト（`network.(s)(LocalController=lc)` を 6 系統で回すもの）は、この手順を系統と置き換えごとに繰り返しただけです。
