#!/bin/bash
# 決まった道具を呼ぶ前に、その道具の手順を持つ skill をこのセッションで読み込んだかを確かめる。
# 読み込んでいなければ、その呼び出しを止め、先に Skill で読み込むよう返す。
#
# skill は description で当たる場面を書いても、使われないことがある。
# 道具の呼び出しは毎回起きる出来事なので、ここに結び付ければ description の読み方に左右されない。
# 読み込んだかは、トランスクリプトに Skill の tool_use があるかで見る。
# 会話が要約されると、読み込んだ本文は文脈から落ちるか、途中で切られることがある。そのため、最後の要約より後だけを見る。
# その skill が入っていない環境では止めない（入っていない skill は読み込めないので、止め続けることになる）。
# サブエージェントからの呼び出しは、サブエージェント自身のトランスクリプトで見る。見つからなければ止めない。
# SKILL.md を cat や Read で直接読むのも止める。Skill で読み込まずに中身だけ使う抜け道を塞ぐため。
# 正本の .apm/skills/ は読むのを止めない（編集のために読む場所なので）。
#
# プロジェクトの skill-gate.json の "reads" の行で、ファイルを読んだかも確かめる（書き方は README）。
# 読んだかは、offset と limit なしの Read で見る。一部だけ読んで、残りを読まずに進むのを防ぐため。
# read のファイルが無い行では止めない（読めないので、止め続けることになる）。
# プロジェクトの行は、サブエージェントからの呼び出しには当てない。サブエージェントが読むものは、渡された依頼文が決める。
# skill-gate.json を使えないときは止めずに、使えない理由を文脈に返す。黙って効かなくなるのを防ぐため。
#
# 他のパッケージが配った skill-gate/rules.json の "skills" の行でも、skill を求める（書き方は README）。
# Skill の呼び出しには当てない。当てると、求めた skill を読み込む呼び出し自体が止まる。
# 失敗してもセッションは止めない（exit 0 固定）。
set -u

python3 -c "$(cat <<'PY'
import glob, json, os, re, sys
# (道具の名前の正規表現, 見る入力の項目, 入力に当てる正規表現, 先に読み込む skill)
# 道具の名前は fullmatch で当てる。項目と正規表現が None なら道具の名前だけで当たる。
# skill が None のときは、正規表現の1つ目の組を skill 名とする。
# gh api で PR を作る呼び出し。%s にリポジトリ名の正規表現を入れる。一覧・コメント・マージには当てない
GH_API_PR = r"\bgh\s+api\b(?![^|;&]*(?:-X|--method)[=\s]*GET\b)(?=[^|;&]*\brepos/[^/\s]+/%s/pulls[\"\x27]?(?:\s|$))(?=[^|;&]*\s(?:-f|-F|--field|--raw-field|--input|-X\s*POST|--method[=\s]POST)\b)"
RULES = [
    ("mcp__github__create_pull_request", None, None, "create-pull-request-generally"),
    ("Bash", "command", r"\bgh\s+pr\s+create\b", "create-pull-request-generally"),
    ("Bash", "command", GH_API_PR % r"[^/\s]+", "create-pull-request-generally"),
    ("mcp__baton__(?:action_create|request_create|deferral_create)", None, None, "create-next-action"),
    ("mcp__baton__item_settle", "outcome", r"^deferred$", "create-next-action"),
    ("mcp__github__create_pull_request", "repo", r"^agent-harness-marketplace$", "agent-harness-marketplace-change"),
    ("Bash", "command", GH_API_PR % "agent-harness-marketplace", "agent-harness-marketplace-change"),
    ("Bash", "command", r"agent-harness-marketplace\S*\s+push\b", "agent-harness-marketplace-change"),
    ("Edit|Write", "file_path", r"/\.apm/skills/[^/]+/SKILL\.md$", "skill-review"),
    ("Agent", None, None, "write-subagent-brief"),
    ("Read", "file_path", r"/\.claude/skills/([^/]+)/SKILL\.md$", None),
    ("Bash", "command", r"\b(?:cat|head|tail|sed|less)\b[^|;&]*\.claude/skills/([^/\s]+)/SKILL\.md", None),
]


def required_skills(tool, tool_input):
    found = []
    for tool_pat, field, pat, skill in RULES:
        if not re.fullmatch(tool_pat, tool):
            continue
        if field is None:
            m = None
        else:
            m = re.search(pat, str(tool_input.get(field) or ""))
            if not m:
                continue
        name = skill or m.group(1)
        if name not in found:
            found.append(name)
    return found


def is_installed(skill, roots):
    return any(os.path.isfile(os.path.join(r, ".claude" if i == 0 else "", "skills", skill, "SKILL.md"))
               for i, r in enumerate(roots))


def is_loaded(skill, transcript):
    pat = re.compile(r'"name":"Skill","input":\{"skill":"(?:[^"]*:)?' + re.escape(skill) + '"')
    return any(pat.search(line) for line in transcript)


def after_last_compaction(transcript):
    for i in range(len(transcript) - 1, -1, -1):
        if '"compact_boundary"' not in transcript[i]:
            continue
        try:
            if json.loads(transcript[i]).get("subtype") == "compact_boundary":
                return transcript[i + 1:]
        except Exception:
            continue
    return transcript


def field_value(tool_input, field, project):
    # file_path がプロジェクトの中なら、プロジェクトからの相対パスにして返す
    value = str(tool_input.get(field) or "")
    if field == "file_path" and os.path.isabs(value):
        rel = os.path.relpath(value, project)
        if not rel.startswith(".."):
            value = rel
    return value


def required_reads(tool, tool_input, project, warnings):
    table = os.path.join(project, "skill-gate.json")
    if not os.path.isfile(table):
        return []
    try:
        with open(table, encoding="utf-8") as f:
            rows = json.load(f)["reads"]
        if not isinstance(rows, list):
            raise TypeError("reads が配列でない")
    except Exception as e:
        warnings.append(f"skill-gate.json を読めない（{type(e).__name__}: {e}）。")
        return []
    found = []
    for i, row in enumerate(rows):
        try:
            if not re.fullmatch(row["tool"], tool):
                continue
            value = field_value(tool_input, row["field"], project)
            read = os.path.normpath(row["read"])
            if not re.search(row["pattern"], value) or (tool == "Read" and value == read):
                continue
        except Exception as e:
            warnings.append(f"skill-gate.json の reads の {i + 1} 行目を使えない（{type(e).__name__}: {e}）。")
            continue
        if os.path.isfile(os.path.join(project, read)) and read not in found:
            found.append(read)
    return found


def config_skills(tool, tool_input, project, warnings):
    # パッケージが配った .claude/hooks/<パッケージ>/skill-gate/rules.json の skills の行
    # Skill の呼び出しには当てない。当てると、求めた skill を読み込む呼び出し自体が止まる
    if tool == "Skill":
        return []
    found = []
    for table in sorted(glob.glob(os.path.join(project, ".claude", "hooks", "*", "skill-gate", "rules.json"))):
        name = os.path.relpath(table, project)
        try:
            with open(table, encoding="utf-8") as f:
                rows = json.load(f)["skills"]
            if not isinstance(rows, list):
                raise TypeError("skills が配列でない")
        except Exception as e:
            warnings.append(f"{name} を読めない（{type(e).__name__}: {e}）。")
            continue
        for i, row in enumerate(rows):
            try:
                if not re.fullmatch(row["tool"], tool):
                    continue
                if "field" in row and not re.search(row["pattern"], field_value(tool_input, row["field"], project)):
                    continue
                skill = row["skill"]
            except Exception as e:
                warnings.append(f"{name} の skills の {i + 1} 行目を使えない（{type(e).__name__}: {e}）。")
                continue
            if skill not in found:
                found.append(skill)
    return found


def is_read(read, project, transcript):
    target = os.path.join(project, read)
    for line in transcript:
        if target not in line:
            continue
        try:
            content = json.loads(line)["message"]["content"]
        except Exception:
            continue
        if isinstance(content, list) and any(
                isinstance(c, dict) and c.get("type") == "tool_use" and c.get("name") == "Read"
                and c.get("input") == {"file_path": target} for c in content):
            return True
    return False


try:
    d = json.load(sys.stdin)
    tool = d["tool_name"]
    tool_input = d.get("tool_input") or {}
except Exception:
    sys.exit(0)
roots = [os.environ.get("CLAUDE_PROJECT_DIR") or d.get("cwd") or ".",
         os.environ.get("CLAUDE_CONFIG_DIR") or os.path.expanduser("~/.claude")]
project = os.path.abspath(roots[0])
warnings = []
candidates = [s for s in dict.fromkeys(required_skills(tool, tool_input) + config_skills(tool, tool_input, project, warnings))
              if is_installed(s, roots)]
agent_id = d.get("agent_id")
reads = [] if agent_id else required_reads(tool, tool_input, project, warnings)
missing, unread = [], []
if candidates or reads:
    path = d.get("transcript_path") or ""
    if agent_id and not os.path.basename(path).startswith("agent-"):
        path = os.path.join(os.path.splitext(path)[0], "subagents", "agent-" + re.sub(r"^agent-", "", agent_id) + ".jsonl")
    try:
        with open(path, encoding="utf-8") as f:
            transcript = after_last_compaction(f.readlines())
        missing = [s for s in candidates if not is_loaded(s, transcript)]
        unread = [r for r in reads if not is_read(r, project, transcript)]
    except Exception:
        pass
out = {"hookEventName": "PreToolUse"}
if missing or unread:
    steps = []
    if missing:
        steps.append(f"Skill で {'・'.join(missing)} を読み込み")
    if unread:
        steps.append(f"Read で {'・'.join(unread)} を offset と limit を付けずに読み")
    out["permissionDecision"] = "deny"
    out["permissionDecisionReason"] = "\n".join([f"この呼び出しの前に、{'、'.join(steps)}、その手順に従う。"] + warnings)
elif warnings:
    out["additionalContext"] = "\n".join(warnings)
else:
    sys.exit(0)
print(json.dumps({"hookSpecificOutput": out}, ensure_ascii=False))
PY
)" 2>/dev/null
exit 0
