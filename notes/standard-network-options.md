# 組み込み系統のオプション Generator・AVR・PSS・Governor・Lossless（feature/standard-network-options）

`network.IEEE9bus`, `IEEE14bus`, `IEEE14bus_NoTap`, `IEEE39Bus`, `IEEE68bus`, `IEEJ_EAST10`, `IEEJ_WEST10`,
`IEEJ_EAST30`, `IEEJ_WEST30` のコンストラクタに、発電機モデル・制御器・損失なしのオプションを加えました。
Tutorial*, TEST31bus, Txt3Bus は変えていません。

## 状況

- 実装済み（このブランチ）。develop へのマージ待ちです。
- テストは guilda-verification の `+DebugScript/test_F142_standard_network_options.m`（このブランチのワークツリーで全件成功）。

## 決めたこと（ユーザーと合意した内容）

1. `Generator`: 発電機のモデルキー。既定はデータのモデルで、指定できるのはデータのモデルかより簡単なモデルだけです
   （park → 2axis → 1axis → classical）。クラスごとの `mustBeMember` で、タブ補完にも有効なキーだけが出ます。
   - 簡単なモデルは、データの定数のうち自分が持つものを使い、ほかは捨てます（M、D はそのまま）。
   - `gen-classical` は過渡リアクタンス背後の一定電圧として `Xd = Xq = Xd_p`（データの値）にします。
   - 置き換えは `Bus.replace_component(..., Controllers="keep")` なので、タグ・潮流・OPF・図の設定と制御器は残ります。
2. `AVR`, `PSS`, `Governor`: データ（`local_controller/`）の制御器のうち残すモデルのキー（文字列ベクトル）。
   - キーにない AVR・調速機は Static（`avr-static`, `gov-static`）に、キーにない PSS は外します。PSS の「なし」は `"none"`
     （PSS には Static のキーがないため）。
   - 省略した役割は `LocalController` に従います（true: データのまま、false: Static だけ）。明示した役割は
     `LocalController` より優先します。`LocalController=true` は以前と同じ系統です。
   - IEEJ の `Governor` は論理値からキーのベクトルに変わりました。データがその機に与える調速機のキーがベクトルにあれば
     残し、なければ Static です（例 `Governor="gov-LPT1"`: 火力・原子力は LPT1、水力は Static）。以前の
     `Governor=false` は `Governor="gov-static"` です。
   - `Generator="gen-classical"` で Static 以外の AVR や PSS が残るとエラー
     （`GUILDA:set_generator_models:ClassicalController`）。`LocalController=true` で AVR が付く場合も同じです。
     調速機は付けられます。`Vfield` 入力のない発電機モデルはありません（5 モデルとも `Vfield` を持つ）。
3. `Lossless`: `"none"`（既定）、`"ignoreR"`、`"ignoreG"`、`"rotate"`。全ブランチの直列インピーダンス z = R + jX を
   純リアクタンス jX' にします（R = 0）。
   - ignoreR: X' = X。ignoreG: y' = j·Im(1/z)、X' = (R²+X²)/X。rotate: |1/z| を保ったまま虚軸へ、
     X' = sign(X)·√(R²+X²)（X > 0 なら y' = −j|1/z|）。
   - 線路の充電容量 C、タップ、位相はそのまま。母線の `Gshunt` は 0、負荷は変えません。
   - 4 種のブランチ（pi, T, pi_transformer, two_winding_transformer）は R, X がどれも全回線の直列インピーダンスで、
     式は 1 次同次なので、T 型の半分ずつや回線数で割った値にも同じ式が成り立ちます。ほかの種類は
     `GUILDA:set_lossless:BranchType`、X = 0 は `GUILDA:set_lossless:ZeroReactance` でエラー（何も変えません）。
4. `network.IEEE14bus_lossless` を削除しました（`IEEE14bus(Lossless="ignoreR")` と同じ系統）。

## 実装の置き場所

- 9 クラスで共有するため `_GUILDAsystem/+tools/` に置きました（配置ルール「2 つ以上のクラスが使う補助関数」）。
  - `tools.set_generator_models(net, Generator=, LocalController=, AVR=, PSS=, Governor=)`
  - `tools.set_lossless(net, Method)`
  - メッセージは `SystemTools/GUILDA/en/set_generator_models.xml`, `set_lossless.xml`。
- 各クラスのコンストラクタは `PowerNetwork.import(..., Initialize=false)` → 上の 2 関数 → `initialize`。以前クラスごとに
  重複していた Static への置き換えのループはなくなりました。
- AVR を Static にして PSS を残す場合は、`add_local_controller("avr-static")` が PSS を Static AVR の下へ移します。
  このときの `GUILDA:Component:ReplaceController` 警告は意図した変更なので止め、`lastwarn` も元に戻します。

## クラスごとのオプション（有効なキーと既定）

| クラス | Generator（既定） | AVR | PSS | Governor |
|---|---|---|---|---|
| IEEE9bus | gen-1axis, gen-classical（gen-1axis） | avr-static, avr-ST1 | none, pss-PSS1 | gov-static |
| IEEE14bus, IEEE14bus_NoTap | gen-park, gen-2axis, gen-1axis, gen-classical（gen-park） | avr-static | none | gov-static |
| IEEE39Bus | gen-2axis, gen-1axis, gen-classical（gen-2axis） | avr-static, avr-ST1 | none, pss-PSS1 | gov-static |
| IEEE68bus | gen-1axis, gen-classical（gen-1axis） | avr-static, avr-ST1 | none, pss-PSS1 | gov-static |
| IEEJ_EAST10, IEEJ_EAST30 | park, 2axis, 1axis, classical（gen-park） | avr-static, avr-DC1 | none | gov-static, gov-LPT1, gov-LPT4 |
| IEEJ_WEST10 | 同上 | avr-static, avr-DC1 | none | gov-static, gov-LPT1 |
| IEEJ_WEST30 | 同上 | avr-static, avr-DC1 | none | gov-static, gov-LPT1, gov-LPT3 |

- 9 クラスとも同じ 6 つのオプションを同じ順で持ちます: `Generator`, `LocalController`, `AVR`, `PSS`, `Governor`,
  `Lossless`（IEEJ はその前に `Section`）。
- AVR・PSS・Governor の既定は `LocalController`（既定 false）から決まります。全クラスに `Lossless`（既定 "none"）があります。
- データにモデルがない役割（IEEE9bus・IEEE39Bus・IEEE68bus の Governor、IEEJ の PSS、IEEE14bus と IEEE14bus_NoTap の
  AVR・PSS・Governor）は Static の値だけを受け付けます（`mustBeMember` の候補もその 1 つだけ）。指定しても既定と同じ系統です。
- IEEE14bus と IEEE14bus_NoTap の `LocalController` は論理値（既定 false）です。データに制御器がないので、true でも
  同じ系統になります（クラスのヘルプに記載）。

## 全クラスで同じオプション（2026-12-13 の決定）

- ユーザーの判断で、9 クラスすべてに同じ 6 つのオプションを同じ意味で設けました（一律の API）。
- データにモデルがない役割は Static の値だけを受け付けます: `AVR` は `"avr-static"`、`PSS` は `"none"`、`Governor` は
  `"gov-static"`。ほかの値は `mustBeMember` でエラーです。
- IEEE14bus と IEEE14bus_NoTap には `LocalController`（論理値、既定 false）も加えました。true でも同じ系統です。
- 処理は `tools.set_generator_models` のままで、変更していません（Static の値は以前から常に残す扱い）。
- クラスのヘルプの「there is no `Governor` option」などの文を、「データにないのでその役割は Static の値だけ」に改めました。
- 既定の結果は変わりません。テストは guilda-verification の `test_F142_standard_network_options.m` を拡張しました（12 件。F139・F8・F16・F85・I93 と合わせて 94 件成功）。

## 確かめたこと

- 変更前（develop ad4f3ce）と変更後で、9 クラス（IEEJ は両断面）の既定、`LocalController=true`、IEEJ の
  `LocalController=true, Governor=false`（変更後は `"gov-static"`）の潮流（tab_bus）、Y 行列、A 行列、状態名、制御器のキーが
  完全に一致（差 0）。
- `IEEE14bus(Lossless="ignoreR")` と削除前の `IEEE14bus_lossless` の Y 行列・潮流・A 行列が完全に一致（差 0）。
- 各クラスの各 Generator キーで構築でき、潮流は変わらず（差 < 1e-12）、外乱なしの 1 秒のシミュレーションで状態は平衡点から
  1e-6 未満しか動かない。制御器付き（IEEJ の DC1 と調速機、IEEE39Bus の ST1 と PSS1）でも同じ。
- Lossless の 3 方式で全クラスの潮流が収束し、母線注入の和（損失）は 1e-8 未満、Y 行列の実部は 0。
- テスト F142（11 件）が成功。既存のテストの IEEE14bus_lossless と論理値の `Governor` の使用箇所は guilda-verification 側で
  書き換えました（F8, F16, F85, I93, linearization_reference_net、IEEJ の cite1・cite12 の time_response と README）。
  線形化の基準値（linearization_reference.mat）の "IEEE14bus_lossless" は `IEEE14bus(Lossless="ignoreR")` で作るので、
  基準値ファイルは作り直していません。

## 未決事項・注意

- 有効な値が 1 つだけの役割オプションを設けるか → 2026-12-13 に決定（下の「全クラスで同じオプション」）。
- rotate で X < 0（直列コンデンサ）のブランチは符号を保ちます（容量性のまま）。同梱の系統に X ≤ 0 のブランチはありません。
- guilda-doc（guilda-doc, guilda-doc-preview）の生成済みクラスリファレンスに `network.IEEE14bus_lossless` が残っています。
  `publish_doc` で作り直すと消えます。
