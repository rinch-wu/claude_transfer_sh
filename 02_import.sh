#!/bin/bash
# 02_import.sh - 在 Server B 运行
# 功能：恢复配置，初始化新环境，处理路径变更

set -e

ARCHIVE_NAME="${1:-claude_migration_backup.tar.gz}"
RESTORE_DIR="$HOME/claude_restore_temp"
CLAUDE_DIR="$HOME/.claude"

echo "🚀 开始导入 Claude Code 配置到 $(hostname)..."

# 1. 检查安装包是否存在
if [ ! -f "$ARCHIVE_NAME" ]; then
    echo "❌ 错误: 找不到安装包 $ARCHIVE_NAME"
    echo "请确保已从 Server A 传输文件。"
    exit 1
fi

# 2. 预检查：确保 claude 已安装并运行过一次以创建基础结构
if ! command -v claude &> /dev/null; then
    echo "❌ 错误: 未检测到 'claude' 命令。请先在 Server B 安装 Claude Code CLI。"
    exit 1
fi

if [ ! -d "$CLAUDE_DIR" ]; then
    echo "⚠️  首次运行检测：~/.claude 不存在。正在运行一次 claude 以初始化..."
    echo "y" | claude --help > /dev/null 2>&1 || true 
    # 注意：某些版本可能需要实际运行一次交互才能创建目录，这里尝试触发
    if [ ! -d "$CLAUDE_DIR" ]; then
        echo "❌ 无法自动初始化 ~/.claude。请手动运行一次 'claude' 然后退出，再重试此脚本。"
        exit 1
    fi
fi

# 3. 解压
echo "📦 正在解压..."
rm -rf "$RESTORE_DIR"
mkdir -p "$RESTORE_DIR"
tar -xzvf "$ARCHIVE_NAME" -C ~ # 假设包内是 claude_migration_backup 文件夹
# 修正路径：tar 解压后通常是 ~/claude_migration_backup
if [ -d "$HOME/claude_migration_backup" ]; then
    mv "$HOME/claude_migration_backup"/* "$RESTORE_DIR/"
fi

# 4. 恢复配置 (智能合并)
echo "🔧 正在恢复配置..."

# 4.1 Settings
if [ -f "$RESTORE_DIR/settings.json" ]; then
    echo "   - 恢复 settings.json..."
    # 备份旧配置
    cp "$CLAUDE_DIR/settings.json" "$CLAUDE_DIR/settings.json.bak_$(date +%F)"
    # 覆盖
    cp "$RESTORE_DIR/settings.json" "$CLAUDE_DIR/"
fi

# 4.2 Rules (合并而非覆盖，防止丢失新服务器特有的规则)
if [ -d "$RESTORE_DIR/rules" ]; then
    echo "   - 合并 rules 目录..."
    mkdir -p "$CLAUDE_DIR/rules"
    cp -rn "$RESTORE_DIR/rules/"* "$CLAUDE_DIR/rules/" 2>/dev/null || true
    echo "      (已跳过已存在的规则文件，避免冲突)"
fi

# 4.3 Skills & Plugins
for dir in skills plugins; do
    if [ -d "$RESTORE_DIR/$dir" ]; then
        echo "   - 恢复 $dir..."
        mkdir -p "$CLAUDE_DIR/$dir"
        cp -r "$RESTORE_DIR/$dir/"* "$CLAUDE_DIR/$dir/" 2>/dev/null || true
    fi
done

# 4.4 History (可选)
if [ -f "$RESTORE_DIR/history.jsonl" ]; then
    echo "   - 追加全局历史记录..."
    cat "$RESTORE_DIR/history.jsonl" >> "$CLAUDE_DIR/history.jsonl"
    echo "      ⚠️ 注意：由于代码路径变更，历史中的文件链接可能失效。"
elif [ -f "$RESTORE_DIR/.history_skipped" ]; then
    echo "   - 跳过历史记录 (源端未包含)"
fi

# 5. 清理临时文件
rm -rf "$RESTORE_DIR"

echo "✅ 配置导入完成!"
echo ""
echo "⚠️  重要提示：代码根目录已变更!"
echo "   旧的 Project Index (缓存) 已被保留但未激活，以避免路径错误。"
echo "   你需要进入新的项目目录运行 '03_reindex.sh' 来重建索引。"
