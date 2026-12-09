# About タブのカルーセルの作り直し(解析の特長・可視化の特長)

基準: guilda `refactor/design-alignment` の 5beea6d、guilda-doc `docs/new-site` の ced2120 から分岐したブランチ `docs/about-anim-update`、2026-12-09。

guilda-doc の About タブにある 2 つのカルーセル(`#about-analysis` と `#about-output`)のコード・動画・説明を作り直した記録です。スクリプトと動画は guilda-doc にあります(`scripts/figures/make_about_*.m`、`images/about/**`)。このリポジトリにはこのノートだけを置きます。

## 1. 方針(依頼の内容)

- 各スライドのコードは、新しい MATLAB にそのまま貼れば表示どおりの結果になる完全なコードにします(ネットワークの定義から書き、行を省きません)。動画はそのコード自身が作ったもの(`export_video` の出力か、コードが描いた図)です。
- 条件を変えて描き直すスライドは、すべてのコマで軸の範囲を固定し、凡例を軸の外に置きます。GUILDA のオプション(`plot_eigenvalue` の `XLim`/`YLim`)か、返ったグラフ(`G.ax`)への MATLAB の標準の呼び出しで行います。
- GUI とクリックの動画では、窓の境界(タイトルバー、枠、窓どうしの区切り)が分かるようにします。

## 2. 変えたスライド

解析の特長(`make_about_analysis.m` ほか):

- 02 ヤコビ行列を要素ごとに取り出す: 左に全体のヤコビ行列を描いて `G.select` で発電機 1・AVR・PSS の行と列を強調し、右に `get_contribution` で取り出した部分を描く形に作り直しました。足し戻しの差は 7.1e-15 です。旧 `make_about_jacobian.m` は `make_about_analysis.m` の項目 `jacobian` に統合して削除しました。
- 08(新規)線形モデルを Control System Toolbox で解析する: `get_ss("ODE", Input="Pmech_B002SG1", Output="omega_B002SG1")` の ss を `balred` で 27 → 8 状態に縮約し、`damp`・`bode`・`step` で比べます。電気機械モードは 3.67 rad/s と 8.04 rad/s(減衰比約 4 %)。ページでは 02 の次に置きます。
- 03 PSS を 1 台ずつ追加: `net.remove_local_controller(gens, Role="pss")` と `net.add_local_controller(gens(i), ...)` で短くし、固有値の軸を `XLim`/`YLim`、omega の縦軸を `G.ax.YLim` で固定、凡例を `eastoutside` にしました。不安定な固有値の数は前と同じ(14 → 12 台目で 0)。
- 04 自作の制御器: `net.add_local_controller` で 3 台に一度に付け、2 つの結果を `Compare` で 1 枚に重ねる形にしました(慣性中心の omega)。
- 07 CPF の固有値: 固有値の軸を固定し(実部 -60〜10、虚部 -12〜12)、PV 曲線の凡例を軸の外に出しました。
- 01・05・06 は変えていません。

可視化の特長(`make_about_carousel.m` を全面的に書き直し):

- すべての項目のコードを完全なコードにし、スクリプトはそのコードをファイルに書いて一時フォルダで実行し、その出力(図、`exportgraphics` の画像、`export_video` の動画)をそのまま使います。
- `network.IEEE39Bus().calculate_powerflow()` の連鎖は R2026a で動きますが、通常の 2 行に分けました。クラス名は `network.IEEE39Bus`(B が大文字。`network.IEEE39bus` は見つからない)。
- 時間応答の静止画を `images/about/output-frequency.png` から、このコードで作る `carousel/10-time-response.png` に替えました。
- 06〜09 は灰色のデスクトップに、タイトルバー・枠・影のある窓として描きます。07 はコマンドウィンドウを別の窓として描き、パネル操作のあとにプロパティを読んで値を示します。09 はアプリの窓を 1360 x 680 px にし(既定は 1440 x 860)、結果の窓をその上に重ねます。

## 3. 満たせなかった点・注意

- 06(再生バーとクリック)はローカル関数 `select_bus` を使うので、コマンドウィンドウには貼れず、スクリプトファイルとして保存して実行するコードです(コードの 1 行目のコメントとキャプションに書きました)。
- 08 の bode と step では、Control System Toolbox の TeX 解釈により信号名の `_` が下付き文字になります(ツールボックスの既定の動作。直すには行が増えるのでそのままにしました)。
- 09 の窓の大きさの変更は、ユーザーが窓を広げる操作に当たるものとして、スクリプトのヘッダーとマニフェストに書きました。

## 4. 英語の出力で MATLAB を動かす方法

日本語の環境では MATLAB の表示(`damp` の表、エラーメッセージ、ツールボックスの図のラベル)が日本語になります。`LANG`・`LC_ALL`・java.opts・`-AppleLanguages` では変わりませんでした。次で英語になります(確認済み、R2026a)。

1. フォルダを作り、次の `lcdata.xml` と、MATLAB の `bin/lcdata.xsd` の写しを置きます。

   ```xml
   <lcdata><locale name="ja_JP" encoding="UTF-8" xpg_name="ja_JP.UTF-8">
   <l10n disable="LOWAI"/></locale><codeset></codeset></lcdata>
   ```

2. `MWLOCALE_LCDATA_PATH=<そのフォルダ> matlab -batch "..."` で起動します。

guilda-doc のスクリプトは `GUILDA_ROOT`(なければサブモジュール `guilda/`)から GUILDA を読み込むので、作業中の GUILDA を使うときは `GUILDA_ROOT` も設定します。
