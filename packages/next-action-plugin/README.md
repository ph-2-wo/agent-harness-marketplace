# Next Action Plugin

承認の求め方の package。承認が要る事項・ユーザーに頼む作業・後回しを [baton](https://github.com/ph-2-wo/baton) に登録する形と、それを前提にした承認の判定を担う。

## 入るもの・入らないもの

- 入る: いつ、何を、どう書いて登録するか（カードの作り方、返事の受け方、返事の予想、今の段階で何をアクションにするか）
- 入る: 承認の求め方を前提にした部品（当初の要求に立ち返る skill、何を承認とみなすかの instruction）
- 入らない: baton そのものと、baton の MCP server と hook の設定（「baton につなぐ」）
- 入らない: 指示の管理や案の検討など、仕事の流れのほかの段階（`dev-workflow-plugin`）
- 入らない: 承認の求め方を毎回の手順として注入する hook（`skill-routine-plugin`）

agent は、承認が要ることを、承認を取らずに実行するか、どれが承認待ちなのかが読み手に分からない形で書く。
baton は、承認待ちの事項に番号を振って記録し、画面で返事を受ける。
この package は、何を登録するかと、返事をどう扱うかの判断を agent に与える。

別の package にした理由は、同じ `create-next-action` という名前で別の書き方の skill を既に使っている環境がありうるため。
同じ名前の skill が2つ入るとどちらか一方しか残らないので、`dev-workflow-plugin` だけを入れた環境に持ち込まないよう分けている。
`create-next-action` を前提にする skill・instruction も、同じ理由でこの package に置く。

## baton につなぐ

1. [baton の README](https://github.com/ph-2-wo/baton#始め方) のとおりに baton を動かす
2. 出てきた MCP server の URL を、`baton` という名前で agent に登録する
   - `skill-gate-plugin` は、この名前の MCP server のツールを見張る
3. 呼び出し元のセッションの ID が、baton に届くようにする。届かなければ、baton は登録を断る
   - Codex CLI: 自分で送るので、設定は要らない
   - ほかの agent: HTTP ヘッダー `x-baton-session-id` に入れる
     - Claude Code のクラウドのセッションでは、環境変数 `CLAUDE_CODE_REMOTE_SESSION_ID` の値を入れる
     - 自分の PC で動かす Claude Code には、HTTP の MCP server のヘッダーにセッションの ID を入れる方法が、公式ドキュメントに無い
4. 画面で押した選択肢とコメントを毎回のターンの始めに受け取り、チャットの発言も残すなら、baton の hook を設定する
   - 設定しなくても、agent が `item_list` で返事を読める
   - 残るものと書き方は [baton の README](https://github.com/ph-2-wo/baton#チャットの発言の記録) にある

## Skills

- `create-next-action`: 承認を求める事項・ユーザーへの依頼・後回しを baton に登録する
- `realign-with-original-request`: 同じ件で続けて差し戻されたときに、当初の要求と現状のギャップから直近の要求を読み直し、本来やるべきだったことをネクストアクションにする
- `instruction-coverage-check`: これまでのユーザーの指示が、未処理のアクション・依頼・後回しに全部載っているかを、会話を見ない新しいサブエージェントに確かめさせる。`realign-with-original-request` から呼ばれる

## Instructions

- `approval`: 承認の要否の判定、何を承認とみなすか、承認を求める事項は `create-next-action` に従うこと、承認後に予定が失敗したら止まって承認を求め直すこと

## Dependency

skill・instruction の間に依存がある。**依存先を一緒に install しないと機能しない。**

| 部品 | 依存先 |
|---|---|
| `create-next-action` | [baton](https://github.com/ph-2-wo/baton) の MCP server（この package では入らない）、`workflow-placement`・`rolling-wave-planning`（`dev-workflow-plugin`）、`custom-review`（`review-plugin`。`dev-workflow-plugin` 経由で入る） |
| `realign-with-original-request` | `create-next-action`（この package） |
| `realign-with-original-request`（2の呼び出し） | `instruction-coverage-check`（この package）、`explanation-evidence-review`（`review-plugin`。`dev-workflow-plugin` 経由で入る） |
| `instruction-coverage-check` | baton の MCP server（この package では入らない） |
| `approval` | `create-next-action`（この package）、`rolling-wave-planning`（`dev-workflow-plugin`） |

依存先の package は `apm.yml` に書いてあり、この package を install すると一緒に入る。

## Install from Marketplace

```bash
apm marketplace add ph-2-wo/agent-harness-marketplace
apm install next-action-plugin@agent-harness-marketplace
```

## Usage

承認を求める事項、ユーザーに作業を頼む事項、後回しにする事項があるとき。
install すると、Claude Code では skill は `.claude/skills/`、instruction は `.claude/rules/` に置かれる。
Codex では skill は `.agents/skills/` に置かれ、instruction は `apm compile` で `AGENTS.md` に入る。
