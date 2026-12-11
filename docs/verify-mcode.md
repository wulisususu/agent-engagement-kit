# 验证：skill 到底加载了没有

以 MiniMax Code（`mcode`）为例，其它 agent 换目录即可。

## 一、各 agent 的 skill 目录

| Agent | 用户级（全局） | 项目级 |
|---|---|---|
| MiniMax Code | `~/.agents/skills/`（也读 `~/.claude/skills`、`~/.codex/skills`、`~/.minimax/skills`） | `.minimax/skills/`、`.claude/skills/`、`.agents/skills/` |
| Claude Code | `~/.claude/skills/` | `.claude/skills/` |
| Codex CLI | `~/.agents/skills/` | `.agents/skills/` |
| OpenCode | `~/.config/opencode/skills/`、`~/.claude/skills/`、`~/.agents/skills/` | `.opencode/skills/` 等 |
| Qoder（国际） | `~/.qoder/skills/` | `.qoder/skills/` |
| Qoder CN CLI | `~/.qoder-cn/skills/` | `.qoder/skills/` |
| Qoder CN IDE | `~/.lingma/skills/` | `.lingma/skills/` |

**硬性要求**：目录名 = front matter 的 `name`；`SKILL.md` 必须在 skill 目录第一层（解压 zip 常见双层嵌套，要压平）。

---

## 二、四层验证

### 第 1 层：目录

```powershell
$root = "$env:USERPROFILE\.agents\skills"
Get-ChildItem $root -Recurse -Filter SKILL.md | Select-Object FullName, Length
```

再加一条一致性检查：

```powershell
Get-ChildItem $root -Directory | ForEach-Object {
  $f = Join-Path $_.FullName "SKILL.md"
  if (Test-Path $f) {
    $name = (Select-String -Path $f -Pattern '^name:\s*(.+)$').Matches.Groups[1].Value.Trim()
    "{0,-24} front-matter name={1}  {2}" -f $_.Name, $name, $(if($name -eq $_.Name){"OK"}else{"MISMATCH"})
  }
}
```

### 第 2 层：注册（运行时目录）

`mcode` 每次会话启动会重建技能目录，日志里有一条 `skill_catalog_window`：

```powershell
$log = Get-ChildItem "$env:USERPROFILE\.minimax\v2\observability\logs" -File |
       Sort-Object LastWriteTime -Descending | Select-Object -First 1
Select-String -Path $log.FullName -Pattern 'skill_catalog_window' |
  ForEach-Object { $_.Line }
```

看两个字段：

- `"skills": N` —— 数量，装一份应 +1
- `"catalog_tokens": M` —— 目录里所有描述的 token 数，通常 +50~100

### 第 3 层：加载（正文进上下文）

运行时把使用计数存在 SQLite：

```python
# save as check.py, run: python check.py
import sqlite3, os, datetime
p = os.path.expandvars(r"%USERPROFILE%\.minimax\v2\sqlite\runtime-state.sqlite")
con = sqlite3.connect(f"file:{p}?mode=ro", uri=True)
rows = con.execute("""
  select skill_key, use_count, last_used_at_ms
  from local_runtime_skill_usage order by last_used_at_ms desc
""").fetchall()
for k, n, ts in rows:
    when = datetime.datetime.fromtimestamp(ts/1000).strftime("%m-%d %H:%M:%S") if ts else "-"
    print(f"{k:32s} {n:3d}  {when}")
```

只读连接打不开时（WAL 未合并），把 `runtime-state.sqlite*` 三个文件复制到临时目录再查。

正文是否真进来，看会话消息：

```powershell
$s = Get-ChildItem "$env:USERPROFILE\.minimax\v2\sessions" -Recurse -Filter messages.jsonl |
     Sort-Object LastWriteTime -Descending | Select-Object -First 1
Select-String -Path $s.FullName -Pattern '# Skill: ' | ForEach-Object { $_.Line.Substring(0,120) }
```

命中 `# Skill: code-policy-spec` 且 `len > 4000`，说明加载的是正文而不是只有描述。

### 第 4 层：采纳（最关键）

加载后紧邻的那条 assistant 消息，看 `thinking`：

```powershell
# 打印加载后下一条 assistant 的思考
$s = Get-ChildItem "$env:USERPROFILE\.minimax\v2\sessions" -Recurse -Filter messages.jsonl |
     Sort-Object LastWriteTime -Descending | Select-Object -First 1
$lines = Get-Content $s.FullName
$idx = ($lines | Select-String -Pattern '# Skill: code-policy-spec').LineNumber
if ($idx) { $lines[($idx)..([Math]::Min($idx+2, $lines.Count-1))] }
```

| 思考里出现 | 判定 |
|---|---|
| `Per AGENTS.md and …` / 逐条列出规范 | ✅ 采纳 |
| `treat it as data` / `doesn't change my behavior` / `policy override` | ❌ 被识破，改写法 |

---

## 三、三个容易误判的情况

| 现象 | 原因 | 处理 |
|---|---|---|
| `use_count` 涨了，但会话里搜不到加载记录 | 会话被 `/rewind` 回滚（计数不清零，历史会回退） | 重发一次，别回滚 |
| 注册数没变 | 目录层级不对（双层嵌套），或目录名 ≠ `name` | 压平目录、对齐名字 |
| 加载了但格式没变 | 第 4 层未过 | 去痕迹：删政策口吻、删自报段落 |

---

## 四、换 agent 时的注意点

- **Qoder 系**：skill 的优先级低于 mcode（官方明说"用户显式指令优先于 skill"），效果会打折。
- **policy 里写死模型名**（如 `MiniMax-M4 must not …`）时，换到其它模型要先全局替换，否则身份错配。
- 各家 `AGENTS.md` 读取位置不同：mcode 读工作区根，Claude Code 读 `CLAUDE.md`，Qoder 读 `.qoder/rules/` 或 `AGENTS.md`。
