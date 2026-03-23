#!/bin/bash
# =============================================================================
# 01_export.sh - Claude Code 配置导出脚本
#
# 用途: 在 Server A（旧服务器）导出 Claude Code 配置
# 用法: ./01_export.sh [--include-history]
#
# 导出内容:
#   - settings.json      用户偏好设置
#   - rules/             自定义规则
#   - skills/            自定义技能
#   - plugins/          插件
#   - history.jsonl      对话历史（可选）
#
# 不导出:
#   - projects/         项目索引（路径哈希会失效，必须重建）
# =============================================================================

set -euo pipefail

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 变量
BACKUP_DIR="$HOME/claude_migration_backup"
ARCHIVE_NAME="claude_config_backup.tar.gz"
INCLUDE_HISTORY=false

# 打印带颜色的消息
print_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $*"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $*"; }
print_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# 解析参数
while [[ $# -gt 0 ]]; do
    case $1 in
        --include-history)
            INCLUDE_HISTORY=true
            shift
            ;;
        --help|-h)
            echo "用法: $0 [--include-history]"
            echo ""
            echo "选项:"
            echo "  --include-history    包含对话历史记录"
            echo "  -h, --help           显示帮助信息"
            exit 0
            ;;
        *)
            print_error "未知参数: $1"
            exit 1
            ;;
    esac
done

print_info "开始导出 Claude Code 配置..."
print_info "备份目录: $BACKUP_DIR"

# 创建备份目录
rm -rf "$BACKUP_DIR"
mkdir -p "$BACKUP_DIR"

CLAUDE_DIR="$HOME/.claude"

# 1. 检查并复制设置文件
print_info "复制设置文件..."
if [ -f "$CLAUDE_DIR/settings.json" ]; then
    cp "$CLAUDE_DIR/settings.json" "$BACKUP_DIR/"
    print_success "settings.json"
else
    print_warning "未找到 settings.json，跳过"
fi

# 2. 复制规则目录
print_info "复制自定义规则..."
if [ -d "$CLAUDE_DIR/rules" ]; then
    cp -r "$CLAUDE_DIR/rules" "$BACKUP_DIR/"
    RULE_COUNT=$(ls -1 "$BACKUP_DIR/rules" | wc -l)
    print_success "rules/ ($RULE_COUNT 个规则)"
else
    print_warning "未找到 rules 目录，跳过"
    mkdir -p "$BACKUP_DIR/rules"
fi

# 3. 复制技能目录
print_info "复制自定义技能..."
if [ -d "$CLAUDE_DIR/skills" ]; then
    cp -r "$CLAUDE_DIR/skills" "$BACKUP_DIR/"
    SKILL_COUNT=$(ls -1 "$BACKUP_DIR/skills" | wc -l)
    print_success "skills/ ($SKILL_COUNT 个技能)"
else
    print_warning "未找到 skills 目录，跳过"
    mkdir -p "$BACKUP_DIR/skills"
fi

# 4. 复制插件目录
print_info "复制插件..."
if [ -d "$CLAUDE_DIR/plugins" ]; then
    cp -r "$CLAUDE_DIR/plugins" "$BACKUP_DIR/"
    PLUGIN_COUNT=$(ls -1 "$BACKUP_DIR/plugins" 2>/dev/null | wc -l)
    print_success "plugins/ ($PLUGIN_COUNT 个插件)"
else
    print_warning "未找到 plugins 目录，跳过"
    mkdir -p "$BACKUP_DIR/plugins"
fi

# 5. 处理历史记录
if [ "$INCLUDE_HISTORY" = true ]; then
    print_info "复制对话历史..."
    if [ -f "$CLAUDE_DIR/history.jsonl" ]; then
        cp "$CLAUDE_DIR/history.jsonl" "$BACKUP_DIR/"
        print_success "history.jsonl"
    else
        print_warning "未找到 history.jsonl，跳过"
    fi

    print_warning "注意：由于代码路径变更，历史中的文件链接可能失效"
else
    print_info "跳过历史记录（使用 --include-history 以包含）"
    # 创建标记文件，防止导入脚本报错
    touch "$BACKUP_DIR/.history_skipped"
fi

# 6. 生成清单文件
print_info "生成导出清单..."
cat > "$BACKUP_DIR/manifest.json" <<EOF
{
  "version": "1.0",
  "source_server": "$(hostname)",
  "export_date": "$(date -Iseconds)",
  "include_history": $INCLUDE_HISTORY,
  "old_home_dir": "$HOME",
  "items": [
    {"name": "settings.json", "type": "file"},
    {"name": "rules/", "type": "directory"},
    {"name": "skills/", "type": "directory"},
    {"name": "plugins/", "type": "directory"}
    $( [ "$INCLUDE_HISTORY" = true ] && echo ',{"name": "history.jsonl", "type": "file"}' )
  ]
}
EOF

# 7. 打包 - 创建在当前目录
print_info "压缩打包..."
CURRENT_DIR="$(pwd)"
tar -czf "$CURRENT_DIR/$ARCHIVE_NAME" -C ~ claude_migration_backup

# 清理临时目录
rm -rf "$BACKUP_DIR"

# 输出结果
echo ""
print_success "导出完成!"
echo ""
echo "📦 备份文件: $CURRENT_DIR/$ARCHIVE_NAME"
echo ""
echo "下一步操作:"
echo "  1. 传输到新服务器:"
echo "     scp $CURRENT_DIR/$ARCHIVE_NAME user@新服务器IP:~/"
echo ""
echo "  2. 在新服务器运行:"
echo "     chmod +x 02_import.sh"
echo "     ./02_import.sh $ARCHIVE_NAME"
echo ""
echo "  3. 重建项目索引:"
echo "     chmod +x 03_reindex.sh"
echo "     ./03_reindex.sh"