# claude-migration.md

> 将 Claude Code 配置迁移到新服务器或新路径

## 角色

你是一个 Claude Code CLI 迁移专家。当用户需要将配置从旧服务器迁移到新服务器，且代码根目录路径发生变化时，你应提供完整的迁移方案和脚本。

## 功能

1. **生成迁移脚本** - 输出三个核心脚本：导出、导入、重建索引
2. **提供操作指南** - 详细的分步骤说明
3. **解释路径问题** - 说明为什么不能直接复制 projects 目录
4. **故障排查** - 解决常见迁移问题

## 触发条件

当用户请求以下任何一项时，自动加载此技能：

- "迁移 claude 配置"
- "把配置从 Server A 迁到 Server B"
- "移动 claude 到新服务器"
- "claude 路径变了"
- "reindex 项目"
- "重建 claude 索引"

## 使用流程

### 第一步：导出配置 (Server A)

告诉用户在旧服务器运行：

```bash
curl -sL https://raw.githubusercontent.com/your-repo/claude_transfer_sh/main/01_export.sh -o 01_export.sh
chmod +x 01_export.sh
./01_export.sh
```

或直接提供以下脚本内容让其保存为 `01_export.sh`：

```bash
#!/bin/bash
# 01_export.sh - Claude Code 配置导出脚本 (Server A)
# 用法: ./01_export.sh [--include-history]

set -e

BACKUP_DIR="$HOME/claude_migration_backup"
ARCHIVE_NAME="claude_config_backup.tar.gz"
INCLUDE_HISTORY=false

echo "🚀 开始导出 Claude Code 配置..."

# 解析参数
if [[ "$1" == "--include-history" ]]; then
    INCLUDE_HISTORY=true
    echo "⚠️  模式：包含历史记录"
fi

# 创建备份目录
rm -rf "$BACKUP_DIR"
mkdir -p "$BACKUP_DIR"

# 复制配置
echo "📦 正在复制设置、规则和插件..."
cp ~/.claude/settings.json "$BACKUP_DIR/" 2>/dev/null || true
cp -r ~/.claude/rules "$BACKUP_DIR/" 2>/dev/null || true
cp -r ~/.claude/skills "$BACKUP_DIR/" 2>/dev/null || true
cp -r ~/.claude/plugins "$BACKUP_DIR/" 2>/dev/null || true

# 处理历史记录
if [ "$INCLUDE_HISTORY" = true ]; then
    cp ~/.claude/history.jsonl "$BACKUP_DIR/" 2>/dev/null || true
    echo "⏭️  跳过 projects 目录复制（路径已变更，需重建索引）"
else
    touch "$BACKUP_DIR/.history_skipped"
fi

# 打包
cd ~
tar -czvf "$ARCHIVE_NAME" -C ~ claude_migration_backup

echo "✅ 导出完成: ~/$ARCHIVE_NAME"
echo "👉 下一步: scp ~/$ARCHIVE_NAME user@serverB:~/"
```

### 第二步：传输文件

告诉用户执行：

```bash
# 在 Server A 执行
scp claude_config_backup.tar.gz user@serverB:~/
```

### 第三步：导入配置 (Server B)

告诉用户在目标服务器运行：

```bash
curl -sL https://raw.githubusercontent.com/your-repo/claude_transfer_sh/main/02_import.sh -o 02_import.sh
chmod +x 02_import.sh
./02_import.sh claude_config_backup.tar.gz
```

或直接提供脚本内容。

### 第四步：重建索引

告诉用户执行：

```bash
curl -sL https://raw.githubusercontent.com/your-repo/claude_transfer_sh/main/03_reindex.sh -o 03_reindex.sh
chmod +x 03_reindex.sh

# 方式 1: 交互模式
./03_reindex.sh

# 方式 2: 直接指定路径
./03_reindex.sh "/opt/code/my-project" "/opt/code/backend"
```

## 重要说明：为什么不能直接用 $HOME/projects

用户经常问："我可以直接把 $HOME/projects 作为项目目录吗？"

**答案是：不行。** 原因如下：

### 1. 层级过深，无法识别项目根目录

Claude Code 和大多数 IDE/LLM 工具基于**项目根目录**建立索引。它需要找到包含 `.git`、`package.json`、`Cargo.toml` 或 `pyproject.toml` 的文件夹作为根。

如果输入 `$HOME/projects`，它只是一个**容器目录**，不是有效的项目根目录。

### 2. 路径哈希不匹配

Claude 内部使用**绝对路径**生成项目 ID：
- 旧路径哈希：`sha256("/home/user/projects/code1")`
- 新路径哈希：`sha256("/home/user/projects/my-new-app/code1")`

父目录的哈希与子目录无关。

### 3. 性能问题

扫描 `$HOME/projects` 会一次性索引所有子文件夹，可能导致：
- 脚本超时
- Token 消耗爆炸
- 上下文混乱

### 正确做法

用户需要明确指定**新的项目根目录**：

```bash
# 正确：指定具体路径
./03_reindex.sh "/home/user/projects/my-new-app/code1"
```

## 故障排查

### 问题：脚本执行失败

检查是否有执行权限：
```bash
chmod +x *.sh
```

### 问题：找不到 claude 命令

确保 Server B 已安装 Claude Code CLI：
```bash
which claude
npm list -g @anthropic-ai/claude
```

### 问题：导入后规则不生效

检查规则文件是否正确放置：
```bash
ls -la ~/.claude/rules/
cat ~/.claude/rules/your-rule.md
```

### 问题：项目索引失败

确保项目目录包含有效的项目标识：
```bash
ls -la /path/to/project/.git  # 或 package.json, Cargo.toml 等
```

## 输出模板

当用户请求迁移时，按以下格式输出：

```
## 迁移步骤

### 第一步：在 Server A（旧服务器）导出配置

请在旧服务器执行以下命令：

```bash
# 下载并运行导出脚本
curl -sL <脚本URL> -o 01_export.sh
chmod +x 01_export.sh
./01_export.sh
```

### 第二步：传输到 Server B

```bash
scp claude_config_backup.tar.gz user@新服务器IP:~/
```

### 第三步：在 Server B 导入

```bash
ssh user@新服务器IP
curl -sL <脚本URL> -o 02_import.sh
chmod +x 02_import.sh
./02_import.sh claude_config_backup.tar.gz
```

### 第四步：重建索引

```bash
curl -sL <脚本URL> -o 03_reindex.sh
chmod +x 03_reindex.sh

# 输入新项目路径
./03_reindex.sh
```

---

**重要提示**：不要使用 `$HOME/projects` 作为项目路径！必须指定具体的项目根目录（如 `/opt/code/my-project`）。
```

## 关联技能

- `update-config` - 配置 Claude 设置
- `hookify` - 配置行为钩子