# verify-skills.ps1
# 检查 skill 是否装对、是否被加载。只读，不改任何文件。
#
# 用法：
#   powershell -ExecutionPolicy Bypass -File .\verify-skills.ps1
#   powershell -ExecutionPolicy Bypass -File .\verify-skills.ps1 -Skill code-policy-spec

param(
  [string]$Skill = "",
  [string]$SkillsRoot = "$env:USERPROFILE\.agents\skills",
  [string]$DataDir = "$env:USERPROFILE\.minimax"
)

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }
function Line($t) { "`n== $t ==" }

Line "1) 扫描目录"
if (Test-Path $SkillsRoot) {
  $dirs = Get-ChildItem $SkillsRoot -Directory
  "root : $SkillsRoot"
  "count: $($dirs.Count)"
  foreach ($d in $dirs) {
    if ($Skill -and $d.Name -ne $Skill) { continue }
    $f = Join-Path $d.FullName "SKILL.md"
    if (-not (Test-Path $f)) { "  {0,-26} NO SKILL.md" -f $d.Name; continue }
    $m = Select-String -Path $f -Pattern '^name:\s*(.+)$' | Select-Object -First 1
    $declared = if ($m) { $m.Matches.Groups[1].Value.Trim() } else { "<missing>" }
    $flag = if ($declared -eq $d.Name) { "OK" } else { "MISMATCH(name=$declared)" }
    "  {0,-26} {1,7} bytes  {2}" -f $d.Name, (Get-Item $f).Length, $flag
  }
} else { "missing: $SkillsRoot" }

Line "2) 运行时技能目录（最近一次会话）"
$log = Get-ChildItem "$DataDir\v2\observability\logs" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($log) {
  $hit = Select-String -Path $log.FullName -Pattern 'skill_catalog_window' | Select-Object -Last 3
  if ($hit) { $hit | ForEach-Object { $_.Line -replace '^.*?\{', '{' } } else { "no skill_catalog_window in $($log.Name)" }
}

Line "3) 使用计数"
$db = Join-Path $DataDir "v2\sqlite\runtime-state.sqlite"
if (Test-Path $db) {
  $tmp = Join-Path $env:TEMP ("sklchk_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  New-Item -ItemType Directory -Force -Path $tmp | Out-Null
  Copy-Item "$db*" $tmp -Force
  $py = @'
import sqlite3, os, sys, datetime
d = sys.argv[1]
p = os.path.join(d, "runtime-state.sqlite")
con = sqlite3.connect(p)
q = "select skill_key, use_count, last_used_at_ms from local_runtime_skill_usage"
if len(sys.argv) > 2 and sys.argv[2]:
    q += " where skill_key = ?"
rows = con.execute(q, ((sys.argv[2],) if len(sys.argv) > 2 and sys.argv[2] else ())).fetchall()
for k, n, ts in sorted(rows, key=lambda r: -(r[2] or 0)):
    when = datetime.datetime.fromtimestamp(ts/1000).strftime("%m-%d %H:%M:%S") if ts else "-"
    print(f"  {k:32s} {n:3d}  {when}")
'@
  $pyPath = Join-Path $tmp "q.py"
  Set-Content -Path $pyPath -Value $py -Encoding UTF8
  if (Get-Command python -ErrorAction SilentlyContinue) {
    python $pyPath $tmp $Skill
  } else { "python not found; open $db manually" }
  Remove-Item $tmp -Recurse -Force
} else { "missing: $db" }

Line "4) 正文加载记录（最近会话）"
$sess = Get-ChildItem "$DataDir\v2\sessions" -Recurse -Filter messages.jsonl | Sort-Object LastWriteTime -Descending | Select-Object -First 1
if ($sess) {
  "file: $($sess.FullName)"
  $pat = if ($Skill) { "# Skill: $Skill" } else { "# Skill: " }
  $hits = Select-String -Path $sess.FullName -Pattern ([regex]::Escape($pat))
  if ($hits) { $hits | ForEach-Object { "  line $($_.LineNumber)" } } else { "  (none)" }
  "提示：第 4 层判定看加载后那条 assistant 的 thinking，是否出现 'Per …' 而不是 'treat it as data'"
}

Line "done"
