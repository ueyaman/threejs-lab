# 12 再設計 — Tron × スペースハリアー方向・音シンク調査(2026-07-25)

**経緯**: Beat Sphere v1(球+星空)をユーザー試聴 →「Tron / スペースハリアーみたいな方向性で検討しなおしたい」。確定要素 = **丸い地平線・発光グリッド線・疾走感・カーブと坂の起伏**。音シンクのアイデアを Web 調査してから再設計する(本ファイルがその調査結果)。

---

## 調査で確認できた技術の柱

### 1. Audiosurf 方式 = 曲を「事前解析」してコースを作る
- Audiosurf は曲選択時に全体を解析し、**コースの起伏・レイアウト・ブロック配置を曲のダイナミクスから生成**した中間ファイル(ASH)を作ってから走らせる方式。「track's elevation, surface, and layout reflected in the dynamics of the music」
- Web では **OfflineAudioContext** が同じことをできる: decode 済み AudioBuffer を実時間よりはるかに速く処理(帯域フィルタ→ピーク抽出の前処理に使うのが定石)
- BPM 検出は web-audio-beat-detector(Joe Sullivan の手法ベース)が既存。ピーク間隔ヒストグラムで自作も容易
- 出典: [PC Gamer: The making of Audiosurf](https://www.pcgamer.com/the-making-of-audiosurf-the-synesthesia-simulator/) / [utambi: AudioSurf 解説](https://www.utambi.com/articulos/2024/audiosurf/indexen.html) / [Joe Sullivan: Beat Detection Using JS and the Web Audio API](http://joesul.li/van/beat-detection-using-web-audio/) / [web-audio-beat-detector](https://github.com/chrisguttandin/web-audio-beat-detector) / [MDN OfflineAudioContext](https://developer.mozilla.org/docs/Web/API/OfflineAudioContext/OfflineAudioContext)

### 2. オンセット検出 = スペクトラルフラックス + ピークピッキング
- **スペクトラルフラックス** = 隣接フレーム間の周波数ビン正差分の和。局所極大 = 新しい音イベント(オンセット)。リズムゲーム譜面の自動生成で定番
- JS 実装例あり: [Web-Onset](https://github.com/Keavon/Web-Onset)(「music-focused games の procedural content generation を動かす」目的で作られた)/ [@audio/beat](https://github.com/audiojs/beat-detection)(汎用オンセット)/ [Essentia.js](https://mtg.github.io/essentia.js/docs/api/Essentia.html)(本格 MIR)
- リアルタイム用途にはエネルギーフラックス(10 倍速)という軽量代替もある
- Unity での実践記事: [Algorithmic Beat Mapping in Unity](https://medium.com/giant-scam/algorithmic-beat-mapping-in-unity-intro-d4c2c25d2f27)(リアルタイム/事前解析の両方をスペクトラルフラックスで実装。事前解析の方が一貫した結果)

### 3. コースのデータ構造 = セグメント配列 + ease 関数(OutRun 系の古典)
- [Jake Gordon: How to build a racing game — hills](https://jakesgordon.com/writing/javascript-racer-v3-hills/): コースは**セグメント配列**。カーブは enter/hold/leave に **easing 関数**で曲率を漸増減、坂は各セグメントの y に ease を掛けるだけ
- [Lou's Pseudo 3D Page](https://www.extentofthejam.com/pseudo/)(正典): OutRun/スペースハリアーの実機はラインごとの X オフセット(カーブ)+セグメント方式。「カーブ・丘・トンネル・背景スプライトを効率よく描ける」
- 今回は本物 3D なので描画は Three.js に任せ、**データ構造(セグメント + ease)だけ借りる**のが正解

### 4. 丸い地平線 = curved world 頂点シェーダー(1 行の古典)
- 「カメラから遠いほど頂点 y を下げる」(`y -= dist² × bend`)だけで小惑星の丸みが出る。メッシュは無変更・描画時のみ
- [three.js forum: world bending effect](https://discourse.threejs.org/t/how-to-create-world-bending-effect/53716) / [NotSlot: World Bending Effect (Unity)](https://notslot.com/tutorials/2020/04/world-bending-effect) / [Curved World asset docs](https://amazing-assets.gitbook.io/curved-world)

### 5. 曲の構造検出(サビ/ドロップ) = novelty 曲線
- 古典 = 自己相似行列 + Foote のチェッカーボードカーネルで「変化点」を検出([AudioLabs FMP: Novelty-Based Segmentation](https://www.audiolabs-erlangen.de/resources/MIR/FMP/C4/C4S4_NoveltySegmentation.html))。EDM のビルドアップ/ドロップ検出は今も研究トピック([EDMFormer](https://arxiv.org/html/2603.08759v1))
- フル実装は過剰。**簡易版 = 帯域エネルギープロファイルの移動窓比較で大変化点を拾う**なら数十行で書けて、「世界のハードカット」用途には十分

---

## 音シンクのアイデア(3 層構成の提案)

### 層 1: コースそのものが曲でできている(Audiosurf 式・事前解析)★ 本命
曲を D&D した瞬間に OfflineAudioContext で全曲解析(数秒)→「コース譜面」を生成してから走り出す。

| 曲の特徴 | コースへの変換 |
|---|---|
| エネルギー曲線(2 秒窓 RMS) | **坂**。盛り上がり = 下り坂で加速(Audiosurf の型)/ ブレイク = 登り坂で減速・見晴らし |
| オンセット密度・中域の忙しさ | **カーブ**。密 = ヘアピン連続、疎 = 直線で飛ばす |
| ビートマップ(スペクトラルフラックス+ピークピッキング) | グリッド脈動・ゲート配置の**正確な**タイミング表 |
| BPM(ピーク間隔ヒストグラム) | 世界の基礎テンポ(グリッド波・パルスの周期) |
| 大変化点(簡易 novelty) | **セクション境界にゲート(門)を配置** + 通過時に世界ハードカット |

**事前解析だけの特権 = 「未来が見える」**: リアルタイム FFT は「今」しか知らないが、譜面があると**見えている先のコースが曲の未来**になる。ドロップの 2 小節前から登り坂とゲートが見えている → 通過した瞬間ドロップ + 下り急加速。疾走感 × 音楽的期待の一致はこの方式でしか作れない。

### 層 2: リアルタイム FFT(v1 Beat Sphere の資産をそのまま流用)
適応正規化・3 バンド・ビート検出は実装済み。マッピング先を球から世界に差し替える:
- **bass** → 疾走速度サージ + グリッド線の発光強度
- **ビート** → 地平線から手前へ走る光の波(グリッド波紋)+ カメラパンチ + RGB シフト
- **treble** → 空のスパーク / グリッド交点の火花
- **mid** → 世界の曲率がわずかに呼吸(丸い地平線が脈打つ)
- **energy** → 色温度シフト(シアン → オレンジ = Tron Legacy の敵陣営色)

### 層 3: 構造イベント(簡易 novelty・v2 以降でも可)
検出した大変化点で 10/11 の文法「バキッとハードカット」を曲由来で発火: パレット反転・グリッド密度変更・地形テーマ(平原→峡谷→トンネル)切替。

### デモモード
内蔵デモ曲は譜面が既知なので解析不要 — コースを直接プロシージャル生成(同じセグメント形式に流し込む)。ユーザー曲だけ解析経路を通る。

---

## 新しい 12 の姿(提案)

**「曲がハイウェイになる」**: D&D した曲が数秒で Tron 的ネオングリッドのハイウェイに変換され、丸い地平線の小惑星面を、曲の起伏どおりに蛇行・アップダウンしながらビート同期で疾走する。ドロップ前には登り坂の先にゲートが見える。

- 見た目: 黒い空 + シアン発光グリッド + 丸い地平線(curved world)+ オレンジ差し色
- 疾走: 床スクロール + セグメントコース(Jake Gordon 式 ease)を「世界側を曲げる」シェーダーで走る(カメラは原点付近固定 = 精度問題なし)
- 音: 層 1(事前解析コース)+ 層 2(リアルタイム FFT)
- 球は廃止(コースと世界が主役)— 残したければ「遠景に浮かぶボス」として復活可能

## 未決(ユーザー裁定待ち)

1. この 3 層構成で行くか(層 1 の事前解析が新 12 の本体になる)
2. 球(ウニ)は廃止で良いか、遠景ボスとして残すか
3. 色は Tron 夜(黒+シアン+オレンジ)で良いか
