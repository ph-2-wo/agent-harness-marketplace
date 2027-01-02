# Skill Gate Plugin

読み込んだ skill をタスクにし、決まった道具の前に skill とプロジェクトが決めたファイルを読み込ませる hook の package。

## 入るもの・入らないもの

- 入る: 読み込んだ skill をタスクにする hook と、決まった道具の呼び出しの前に skill とプロジェクトが決めたファイルの読み込みを求める hook
- 入らない: hook が名指しする skill そのものと、プロジェクトの `skill-gate.json`、他の package が配る規則

他の package に依存しない。
`next-action-plugin` にも依存しない。
hook が求める skill が入っていない環境では、その規則では何もしない。
そのため、単独で入れられる。
自前の承認の仕組みを持つ環境にも入れられる。

## Hooks

- `skill-task`（`PreToolUse`、`Skill`）: skill を読み込むたびに`<skill 名> を使う`タスクを1件登録する。
  `instruction-management`・`rolling-wave-planning`・`create-next-action`・`workflow-placement` と、サブエージェントからの呼び出しは除く。
  hook からタスクを作る公式の方法は無いので、タスクのファイル（`~/.claude/tasks/` の下）を直接書く。
  ファイルの形は実測によるもので、Claude Code の版が変わると効かなくなりうる

- `skill-gate`（`PreToolUse`、すべての道具）: 決まった道具の呼び出しの前に、その手順を持つ skill をこのセッションで読み込んだかをトランスクリプトで見て、読み込んでいなければその呼び出しを止める。
  会話が要約されると、読み込んだ本文は文脈から落ちるか、途中で切られることがある。そのため、最後の要約より後だけを見る。
  `mcp__github__create_pull_request`・`gh pr create`・`gh api` での PR の作成の前に `create-pull-request-generally` を、`baton` という名前で登録した [baton](https://github.com/ph-2-wo/baton) の MCP server の `action_create`・`request_create`・`deferral_create` と、`item_settle` で後回しに移す呼び出しの前に `create-next-action` を求める。
  公開リポジトリ `agent-harness-marketplace` への PR と `push` の前に `agent-harness-marketplace-change` を求める。
  `.apm/skills/<名前>/SKILL.md` の編集と書き込みの前に `skill-review` を求める。
  `Agent` の呼び出しの前に `write-subagent-brief` を求める。
  `.claude/skills/<名前>/SKILL.md` を `Read` や `cat`・`head`・`tail`・`sed`・`less` で直接読む前に、その `<名前>` の skill を求める。
  Skill で読み込まずに中身だけ使う抜け道を塞ぐためで、正本の `.apm/skills/` を読むのは止めない。
  1回の呼び出しで複数の規則に当たったときは、読み込んでいない skill をまとめて返す。
  description に場面を書いても skill が使われないことがあるので、Stop で応答を差し戻さず、1回の道具の呼び出しだけを止める。
  Skill で読み込めば次の呼び出しは通る。
  その skill が入っていない環境では止めない。
  サブエージェントからの呼び出しは、サブエージェント自身のトランスクリプトで見る。見つからなければ止めない。
  プロジェクトの直下に `skill-gate.json` があれば、その `reads` の行で、決まった道具の呼び出しの前にファイルを `Read` で読んだかも見る（下の「プロジェクトで読ませるファイル」）。
  他の package が配る規則でも、skill を求められる（下の「package で配る規則」）。

### プロジェクトで読ませるファイル

skill にしていない手順書も、プロジェクトの直下の `skill-gate.json` に行を書くと、決まった道具の前に読ませられる。

```json
{
  "reads": [
    {"tool": "Edit|Write", "field": "file_path", "pattern": "^docs/records/", "read": "docs/how-to-record.md"}
  ]
}
```

- `tool`: 道具の名前の正規表現。全体で当てる
- `field`: 見る入力の項目（`file_path`・`command` など）
- `pattern`: その項目に当てる正規表現。`file_path` がプロジェクトの中なら、プロジェクトからの相対パスにしてから当てる
- `read`: 先に読むファイルの、プロジェクトからの相対パス

読んだかは、そのファイルを `offset` と `limit` を付けずに `Read` したかで見る。一部だけ読んだのと、`cat` などで読んだのと、最後の要約より前に読んだのは数えない。
`read` のファイルが無い行と、そのファイル自身を `Read` する呼び出しでは止めない。
`skill-gate.json` を読めないときと、使えない行があるときは、止めずに、その理由を文脈に返す。
`reads` の行は、サブエージェントからの呼び出しには当てない。サブエージェントが読むものは、渡された依頼文が決める。

### package で配る規則

他の package は、`.apm/hooks/skill-gate/rules.json` に `skills` の行を書くと、決まった道具の前に skill を求める規則を配れる。
その package に、`.apm/hooks/` の下のスクリプトを呼ぶ hook が1つ以上要る。

```json
{
  "skills": [
    {"tool": "Edit|Write", "field": "file_path", "pattern": "^docs/", "skill": "documentation-review"}
  ]
}
```

- `tool`: 道具の名前の正規表現。全体で当てる
- `field`: 見る入力の項目。省くと、道具の名前だけで当てる
- `pattern`: その項目に当てる正規表現。`file_path` がプロジェクトの中なら、プロジェクトからの相対パスにしてから当てる
- `skill`: 先に読み込む skill の名前

skill が入っていない環境で止めないことと、サブエージェントの扱いは、上の決まった規則と同じ。
`rules.json` を読めないときと、使えない行があるときは、止めずに、その理由を文脈に返す。
`Skill` の呼び出しには当てない。

すべての hook は、失敗してもセッションは止めない。
どちらも `python3` が要る。

## Dependency

| 部品 | 参照する skill |
|---|---|
| `skill-gate` | `create-pull-request-generally`（`pull-request-communication-plugin`）、`create-next-action`（`next-action-plugin`）、`skill-review`（`review-plugin`）、`write-subagent-brief`（`dev-workflow-plugin`）。`agent-harness-marketplace-change` はこのリポジトリに無い |

これらは参照するだけで、依存としては引かない。
入っていない skill の規則では止めない。

## Install from Marketplace

```bash
apm marketplace add ph-2-wo/agent-harness-marketplace
apm install skill-gate-plugin@agent-harness-marketplace
```

## Usage

install すると、hook は `.claude/settings.json` に登録されて毎回動く。
