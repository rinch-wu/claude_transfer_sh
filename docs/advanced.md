# 进阶用法

## 批量迁移多个项目

如果需要迁移多个项目，可以修改 `03_reindex.sh` 中的 `PROJECT_DIRS` 数组：

```bash
PROJECT_DIRS=(
    "/opt/code/project-a"
    "/opt/code/project-b"
    "/opt/code/project-c"
)
```

或者通过命令行参数传入：

```bash
./03_reindex.sh "/path1" "/path2" "/path3"
```

## 自动扫描项目

创建一个自动扫描脚本：

```bash
#!/bin/bash
# auto-scan.sh - 自动扫描并重建索引

BASE_DIR="$HOME/projects"

echo "🔍 正在扫描 $BASE_DIR 下的有效项目..."

find "$BASE_DIR" -maxdepth 3 -name ".git" -type d | while read gitdir; do
    proj_root=$(dirname "$gitdir")
    echo "✅ 发现项目: $proj_root"

    cd "$proj_root"
    timeout 10s claude --help > /dev/null 2>&1 || true

    echo "   -> 已触发索引"
done
```

## 使用 SSH 远程执行

可以通过 SSH 在远程服务器上执行迁移：

```bash
# 在本地执行远程命令
ssh user@serverB "bash -s" < 02_import.sh claude_config_backup.tar.gz

# 或使用 heredoc
ssh user@serverB << 'EOF'
    chmod +x 02_import.sh
    ./02_import.sh claude_config_backup.tar.gz
EOF
```

## 自动化 CI/CD 集成

可以将迁移脚本集成到 CI/CD 流程：

```yaml
# .github/workflows/migrate-claude.yml
name: Migrate Claude Config

on:
  workflow_dispatch:
    inputs:
      server:
        description: 'Target server'
        required: true

jobs:
  migrate:
    runs-on: ubuntu-latest
    steps:
      - name: Export config
        run: |
          chmod +x 01_export.sh
          ./01_export.sh

      - name: Transfer to server
        run: |
          scp claude_config_backup.tar.gz ${{ github.inputs.server }}:~/

      - name: Import on target
        run: |
          ssh ${{ github.inputs.server }} "chmod +x 02_import.sh && ./02_import.sh claude_config_backup.tar.gz"

      - name: Reindex
        run: |
          ssh ${{ github.inputs.server }} "chmod +x 03_reindex.sh && ./03_reindex.sh"
```

## 增量迁移

如果只需要迁移部分配置，可以单独复制：

```bash
# 只迁移规则
tar -czvf rules_backup.tar.gz -C ~/.claude rules

# 恢复规则
tar -xzvf rules_backup.tar.gz -C ~/.claude/
```

## 迁移后的验证脚本

```bash
#!/bin/bash
# verify-migration.sh - 验证迁移是否成功

CLAUDE_DIR="$HOME/.claude"
ERRORS=0

echo "🔍 验证迁移结果..."

# 检查配置文件
if [ -f "$CLAUDE_DIR/settings.json" ]; then
    echo "✅ settings.json 已恢复"
else
    echo "❌ settings.json 缺失"
    ((ERRORS++))
fi

# 检查规则
if [ -d "$CLAUDE_DIR/rules" ]; then
    RULE_COUNT=$(ls -1 "$CLAUDE_DIR/rules" | wc -l)
    echo "✅ rules 目录已恢复 ($RULE_COUNT 个规则)"
else
    echo "❌ rules 目录缺失"
    ((ERRORS++))
fi

# 检查技能
if [ -d "$CLAUDE_DIR/skills" ]; then
    SKILL_COUNT=$(ls -1 "$CLAUDE_DIR/skills" | wc -l)
    echo "✅ skills 目录已恢复 ($SKILL_COUNT 个技能)"
else
    echo "⚠️ skills 目录不存在（可选）"
fi

# 检查插件
if [ -d "$CLAUDE_DIR/plugins" ]; then
    PLUGIN_COUNT=$(ls -1 "$CLAUDE_DIR/plugins" | wc -l)
    echo "✅ plugins 目录已恢复 ($PLUGIN_COUNT 个插件)"
else
    echo "⚠️ plugins 目录不存在（可选）"
fi

echo ""
if [ $ERRORS -eq 0 ]; then
    echo "🎉 迁移验证通过!"
else
    echo "❌ 发现 $ERRORS 个问题，请检查"
    exit 1
fi
```