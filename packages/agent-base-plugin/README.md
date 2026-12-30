# Agent Base Plugin

**一切の依存を持たない** skill だけを置く package。base の名はここから来ている。

## 入るもの・入らないもの

- 入る: 他の skill・package・外部ツールのどれにも依存せず、単体で完結する skill
- 入らない: 依存を1つでも持つ skill。用途が汎用でも、依存があれば用途別の package に置く

依存を持たない skill は、他のどの skill からも安全に呼べる。
情報を整理する、という作業は多くの skill の中に現れる。各 skill がそれぞれの言い方で
「整理する」と書くと、agent は整理のたびに情報を足したり要約したりして、元の情報を壊す。
README のような長く残る文書を書くときも、agent はその時点の状況や数を書き込み、文書はすぐに古くなる。
この package は、こうした土台になる手順を1本ずつ切り出して置く。

## Skills

- `structured-refactor`: 情報を1行ずつ分析し、増やさずに構造へ組み替える
- `leap-by-imitation`: 貯めた種・検索・自分の知識から実例を集め、今の課題に結びつけて、前提から作り直す案を出す
- `writing-docs`: README・設計書のような恒久ドキュメントに、何を書き何を書かないかを決める
- `learning-material`: 学ぶための教材を、効き目の根拠が強い学び方と見せ方を基盤にして作る
- `writing-examples`: 決まりや説明に添える例を、要る所にだけ、短く、前提が伝わるように書く

## Dependency

なし。この package の skill は定義上、依存を持たない。

## Install from Marketplace

```bash
apm marketplace add ph-2-wo/agent-harness-marketplace
apm install agent-base-plugin@agent-harness-marketplace
```

## Usage

`structured-refactor`: 情報を構造的に整理するとき。`instruction-management`、`organized-explain`、
`retrospective`、`skill-review` から呼ばれる。

`leap-by-imitation`: 改善では届かない案（飛躍）を出すとき。飛躍の種になる事例に触れたとき。

`writing-docs`: 恒久ドキュメントを書く・書き直す・削って整理するとき。`custom-review` から呼ばれる。

`learning-material`: 学ぶための教材を作る・直すとき。

`writing-examples`: 例や事例を書く・足す・直すとき。`custom-review` から呼ばれる。
