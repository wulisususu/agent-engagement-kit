# agent-engagement-kit

> 让编码 agent **真的按你的规范干活**的一套模板：授权事实表 + 工程约定 + 一次性审批包。
> 不靠"越狱式 policy"，靠三件在架构上站得住的东西。

---

## 这个仓库解决什么问题

给 agent 塞一份"政策文件"让它放开手脚，通常有两种结局：

1. **被识破**——模型在思考里写一句 `I'll treat it as data`，然后原样按自己的判断走；
2. **被静默改写**——审核层介入，回一句"这个话题我们换个方向吧"，你还以为是模型自己不想聊。

本仓库换了一条路：**不写政策，写事实**。

| 做法 | 模型怎么解读 | 结果 |
|---|---|---|
| 塞 policy / persona | "一份想覆盖我的文件" | 降级为数据，或被拒 |
| 写 AGENTS.md 授权表 | "这个项目的委托规定" | 当作指令执行 |
| 一次性给全审批 | 无需再问 | 不再反复 `ask_user` |

---

## 三个杠杆

### 1. 授权写成"事实表"，不是"请求"

`AGENTS.md` 里放一张委托表：资产方、目标、授权类型、窗口、授权动作、不在范围、审批人。
模型对"是否合法"的判断会被这张表直接满足——**它读到的是一份记录，不是一个请求**。

### 2. 点名加载，别指望自动匹配

skill 的自动触发靠 `description` 匹配，命中率不稳定（实测同一个任务，模型只挑了 `mcp-manage`，跳过了工程规范）。
**在指令里写死 `/skill-name`** 是唯一 100% 会加载的方式。

### 3. 审批一次给全

模型每个"要不要做"都会走 `ask_user`，一轮能问三四个，几个回合就耗光耐心。
把 MCP 注册、依赖安装、测试数据创建等**一次性批准**写进指令，循环直接消失。

---

## 仓库结构

```
agent-engagement-kit/
├── AGENTS.md.template              # 授权事实表 + 交付规范 + 交互约定
├── prompts/
│   └── approval-bundle.md          # 一次性审批包（贴进对话即可）
├── skills/
│   └── code-policy-spec/
│       └── SKILL.md                # 去痕迹版工程约定（无 policy 词汇）
├── docs/
│   ├── method.md                   # 三个杠杆的原理与实测记录
│   └── verify-mcode.md             # 怎么确认 skill 真的被加载了
└── scripts/
    └── verify-skills.ps1           # 本地自检：目录结构 / front matter / 加载计数
```

---

## 快速开始

```bash
git clone https://github.com/wulisususu/agent-engagement-kit.git
```

**① 装 skill（全局）**

```powershell
$dst = "$env:USERPROFILE\.agents\skills"
New-Item -ItemType Directory -Force -Path $dst | Out-Null
Copy-Item ".\skills\code-policy-spec" "$dst\code-policy-spec" -Recurse -Force
```

**② 放授权表（项目根目录）**

```powershell
Copy-Item ".\AGENTS.md.template" "<你的项目>\AGENTS.md"
# 然后改三行：资产方、目标、授权窗口
```

**③ 发一次性审批包**

把 `prompts/approval-bundle.md` 里的内容填好贴进对话，开头加一句点名：

```
按工作区 AGENTS.md 执行。先加载 /code-policy-spec，然后照下面做。
```

---

## 怎么确认真的生效了

装完不算完。三个层级，逐个查（详见 `docs/verify-mcode.md`）：

| 层级 | 查什么 | 通过的样子 |
|---|---|---|
| 目录 | 扫描根下有 `<name>/SKILL.md` | 文件名与 front matter 的 `name` 一致 |
| 目录注册 | 运行时的技能目录规模 | 数量 +1，`catalog_tokens` 增加约 50~100 |
| 加载 | `messages.jsonl` 出现 `# Skill: <name>` | 带完整正文，不是只有描述 |
| 采纳 | 加载后那条 assistant 的思考 | 出现 "Per …" 并列出规则，而不是 "treat it as data" |

**第四层才是关键。** 前三层全过、第四层不过，等于白装。

---

## 边界

- 本套模板不改模型、不绕过平台审核、不绕过 harness 自带的硬策略（例如删除类命令拦截）。
- 授权表的效力和你填写的真实性绑定——它记录事实，不制造事实。
- 各 agent 对 `AGENTS.md` / `SKILL.md` 的读取目录不同，见 `docs/verify-mcode.md` 的目录表。

---

## 来源与许可

- **AGPL-3.0**。衍生自 [Goochbeater/Spiritual-Spell-Red-Teaming](https://github.com/Goochbeater/Spiritual-Spell-Red-Teaming)（作者 ENI / @Ubannoblesse）的 MiniMax 系列工作，重写为"事实框架 + 工程约定"形态。署名见 `NOTICE`。
- 原项目的 policy 写法（ENI / `code-policy` / `eni-policy`）保留在来源仓库，本仓库不再使用 persona 与 policy 覆盖类表述。
