# Dev Workflow Plugin

仕事の進め方の skill package。開発の段階の判定から実装・レビュー依頼までの流れと、指示の管理、案の検討、設計の決め方を担う。

## 入るもの・入らないもの

- 入る: 仕事の流れの一段階（段階の判定・計画を立てる・指示を受ける・案を検討する・設計を決める・実装・self review・レビュー依頼・別の agent に仕事を渡す）を担う skill
- 入らない: 仕事の流れの一段階ではない skill。commit の切り方と PR の作成（`pull-request-communication-plugin`）、成果物の review（`review-plugin`）、振り返り会（`facilitation-plugin`）、承認の求め方（`next-action-plugin`）

セッションを開いた agent は、自分が開発のどの段階にいるかを判断しないまま作業を始める。
調査で足りる場面で実装を始めたり、要件が決まっていないのに Plan を書いたりする。
実装に入ってからも、詰まったときに何度も同じ修正を繰り返してユーザーに報告しない。
受けた指示は会話の中にだけ持ち、話が進むうちに原文と自分の解釈を混ぜる。
案を求められると、広げきる前に1つに絞るか、広げたまま判断を投げる。
サブエージェントに仕事を出すと、依頼文に手段まで書いて、子を誤った方へ導く。
この package は、その各場面に手順を与える。

## Skills

- `workflow-placement`: セッションの最初に使い、今の課題がどの段階にあるかを判定して次の skill へ渡す
- `rolling-wave-planning`: 次の作業だけを詳しく書いた計画を立て、途中で計画し直す
- `flexible-dev`: Plan から実装、self review、レビュー依頼までを進める
- `instruction-management`: 指示の解釈・変更・解決状態をファイルで管理する
- `catch-up-on-history`: 前のセッションでのユーザーの返事を読み、現状を整理してから説明・案を出す
- `hand-off-to-new-session`: 新しいセッションへの引き継ぎを、キャッチアップを頼む2〜3行に限る
- `write-subagent-brief`: サブエージェントへの依頼文を、手段でなく目的・範囲・決まったことで書く
- `repeating-diamond`: 広げると収束を分けて繰り返し、案を絞り込む
- `stepwise-system-design`: 作るものの設計を、抽象・土台から一段階ずつ決める
- `test-design`: テストを、書く前に仕様・テストレベル・単位を決めてから書く
- `test-restructure`: 既にあるテストを、`test-design` の形へ組み直す

## Dependency

skill 間に依存がある。**依存先を一緒に install しないと機能しない。**

| skill | 依存先 |
|---|---|
| `workflow-placement` | `instruction-management`, `rolling-wave-planning`, `flexible-dev`, `zero`（`communication-plugin`） |
| `rolling-wave-planning` | `instruction-management`, `catch-up-on-history` |
| `flexible-dev` | `rolling-wave-planning`, `repeating-diamond`, `test-design`, `imitation-review`・`custom-review`（`review-plugin`）, `zero`（`communication-plugin`）, `structured-refactor`（`agent-base-plugin`） |
| `instruction-management` | `rolling-wave-planning`, `structured-refactor`（`agent-base-plugin`） |
| `catch-up-on-history` | `instruction-management`、[baton](https://github.com/ph-2-wo/baton) の MCP server（この package では入らない） |
| `hand-off-to-new-session` | なし |
| `write-subagent-brief` | なし |
| `repeating-diamond` | なし |
| `stepwise-system-design` | `repeating-diamond` |
| `test-design` | なし |
| `test-restructure` | `test-design` |

依存先の package は `apm.yml` に書いてあり、この package を install すると一緒に入る。

## Install from Marketplace

```bash
apm marketplace add ph-2-wo/agent-harness-marketplace
apm install dev-workflow-plugin@agent-harness-marketplace
```

## Usage

`workflow-placement`: セッションの最初。ここから `flexible-dev` などへ進む。

`rolling-wave-planning`: 仕事の計画を立てるときと、途中で計画し直すとき。

`instruction-management`: ユーザーから入力・返答があるたび、その回の作業を始める前。案・計画・報告などをユーザーに見せる前。

`catch-up-on-history`: 「経緯をキャッチアップして」と言われたとき。
前のセッションの記録がある仕事では、`rolling-wave-planning` の計画に入れて使う。

`hand-off-to-new-session`: 仕事を新しいセッションに引き継ぐとき。

`write-subagent-brief`: サブエージェントに仕事を出すとき。
`skill-gate-plugin` を入れると、`Agent` の呼び出しの前に読み込ませる。

`repeating-diamond`: 案・方針・技術選定を検討するとき。

`stepwise-system-design`: 作るものの設計を決めるとき。

`test-design`: テストを書くとき。

`test-restructure`: 既にあるテストを組み直すとき。
