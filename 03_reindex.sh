#!/bin/bash
# =============================================================================
# 03_reindex.sh - Claude Code 项目索引重建脚本
#
# 用途: 在 Server B（新服务器）重建项目索引
# 用法: ./03_reindex.sh [options] [path1] [path2] ...
#
# 选项:
#   --scan, -s <dir>   扫描目录下的所有项目（递归搜索）
#   --depth, -d <n>    递归深度（默认: 3）
#
# 说明:
#   由于代码根目录发生变化，Claude 内部的项目 ID（基于路径哈希）也会改变
#   必须让 Claude 重新扫描新位置的文件以建立新的索引
# =============================================================================

set -euo pipefail

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# 打印带颜色的消息
print_info() { echo -e "${BLUE}[INFO]${NC} $*"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $*"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $*"; }
print_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# 项目目录数组
PROJECT_DIRS=()
SCAN_DIRS=()
SCAN_DEPTH=3
AUTO_YES=false

# 显示帮助
if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    echo "用法: $0 [options] [path1] [path2] ..."
    echo ""
    echo "选项:"
    echo "  --scan, -s <dir>    扫描目录下的所有有效项目"
    echo "  --depth, -d <n>    递归深度（默认: 3）"
    echo "  --yes, -y          自动确认所有提示"
    echo "  -h, --help         显示帮助信息"
    echo ""
    echo "参数:"
    echo "  path1, path2 ...    项目根目录路径（可选）"
    echo ""
    echo "示例:"
    echo "  $0                                    # 交互模式"
    echo "  $0 \"/opt/code/my-project\"              # 指定单个项目"
    echo "  $0 \"/path/a\" \"/path/b\"                # 指定多个项目"
    echo "  $0 --scan \"/opt/code\"                  # 扫描目录下所有项目"
    echo "  $0 -s \"/projects\" -d 5                 # 深度扫描"
    echo "  $0 -s \"/code\" -y                       # 扫描并自动确认"
    exit 0
fi

# 解析参数
while [[ $# -gt 0 ]]; do
    case $1 in
        --scan|-s)
            SCAN_DIRS+=("$2")
            shift 2
            ;;
        --depth|-d)
            SCAN_DEPTH="$2"
            shift 2
            ;;
        --yes|-y)
            AUTO_YES=true
            shift
            ;;
        -*)
            print_error "未知选项: $1"
            exit 1
            ;;
        *)
            PROJECT_DIRS+=("$1")
            shift
            ;;
    esac
done

# 如果指定了扫描目录，查找所有项目
if [ ${#SCAN_DIRS[@]} -gt 0 ]; then
    print_info "扫描模式: 递归查找有效项目"
    print_info "最大深度: $SCAN_DEPTH"

    for scan_dir in "${SCAN_DIRS[@]}"; do
        if [ ! -d "$scan_dir" ]; then
            print_error "扫描目录不存在: $scan_dir"
            continue
        fi

        print_info "扫描目录: $scan_dir"

        # 查找所有有效项目
        # 方法1: 查找 .git 目录
        while IFS= read -r -d '' gitdir; do
            proj_path=$(dirname "$gitdir")
            # 检查是否已经添加（避免重复）
            if [[ ! " ${PROJECT_DIRS[@]} " =~ " ${proj_path} " ]]; then
                PROJECT_DIRS+=("$proj_path")
                print_info "  发现: $proj_path (.git)"
            fi
        done < <(find "$scan_dir" -maxdepth "$SCAN_DEPTH" -name ".git" -type d -print0 2>/dev/null)

        # 方法2: 查找项目配置文件
        for pattern in "package.json" "Cargo.toml" "requirements.txt" "go.mod" "pyproject.toml" "pom.xml" "build.gradle"; do
            while IFS= read -r -d '' config_file; do
                proj_path=$(dirname "$config_file")
                if [[ ! " ${PROJECT_DIRS[@]} " =~ " ${proj_path} " ]]; then
                    PROJECT_DIRS+=("$proj_path")
                    print_info "  发现: $proj_path ($pattern)"
                fi
            done < <(find "$scan_dir" -maxdepth "$SCAN_DEPTH" -name "$pattern" -type f -print0 2>/dev/null)
        done
    done

    echo ""
    print_info "共找到 ${#PROJECT_DIRS[@]} 个项目"

    # 如果没有找到项目，直接退出
    if [ ${#PROJECT_DIRS[@]} -eq 0 ]; then
        print_info "未找到任何项目"
        exit 0
    fi

    # 如果没有使用 --yes，自动确认
    if [ "$AUTO_YES" = false ]; then
        echo ""
        print_warning "以下步骤将为每个项目触发 Claude 索引..."
        print_info "这会在每个项目目录中运行 'claude --help' 来建立项目 ID"
        echo ""

        read -p "是否立即开始索引这些项目？(Y/n): " confirm
        if [[ "$confirm" =~ ^[Nn]$ ]]; then
            print_info "已取消。稍后可以用以下命令手动索引："
            echo "  ./03_reindex.sh ${PROJECT_DIRS[*]}"
            exit 0
        fi
    fi
fi

# 如果没有指定项目且没有扫描，进入交互模式
if [ ${#PROJECT_DIRS[@]} -eq 0 ] && [ ${#SCAN_DIRS[@]} -eq 0 ]; then
    print_info "开始重建项目索引..."
    print_warning "由于代码根目录发生变化，需要让 Claude 在新位置重新扫描文件"
    echo ""

    # 交互式输入
    echo "请输入新的项目根目录路径"
    echo "  - 多个路径用空格分隔"
    echo "  - 或使用 --scan 选项扫描目录"
    echo "  - 直接回车跳过，稍后手动执行"
    echo ""
    echo "注意: 不要使用 $HOME/projects 这种父目录！"
    echo "      必须指定具体项目路径，如 /opt/code/my-project"
    echo ""
    read -p "项目路径: " input_dirs

    if [ -n "$input_dirs" ]; then
        read -ra PROJECT_DIRS <<< "$input_dirs"
    fi
fi

# 如果没有指定项目
if [ ${#PROJECT_DIRS[@]} -eq 0 ]; then
    print_info "未指定项目目录"
    print_info "你可以通过以下方式手动触发索引："
    echo ""
    echo "  方式 1: 进入项目目录运行 claude"
    echo "    cd /你的项目路径"
    echo "    claude"
    echo ""
    echo "  方式 2: 运行本脚本并指定路径"
    echo "    ./03_reindex.sh \"/你的项目路径\""
    echo ""
    echo "  方式 3: 扫描目录下的所有项目"
    echo "    ./03_reindex.sh --scan \"/你的项目目录\""
    echo ""
    print_info "稍后可以随时运行本脚本"
    exit 0
fi

# 检查 claude 命令
if ! command -v claude &> /dev/null; then
    print_error "未检测到 'claude' 命令"
    print_error "请先安装 Claude Code CLI"
    exit 1
fi

# 处理每个项目
TOTAL=${#PROJECT_DIRS[@]}
CURRENT=0

for proj_dir in "${PROJECT_DIRS[@]}"; do
    CURRENT=$((CURRENT + 1))

    echo ""
    echo "========================================"
    print_info "处理项目 ($CURRENT/$TOTAL): $proj_dir"
    echo "========================================"

    # 验证目录存在
    if [ ! -d "$proj_dir" ]; then
        print_error "目录不存在: $proj_dir"
        continue
    fi

    # 解析绝对路径
    abs_path=$(readlink -f "$proj_dir")
    print_info "绝对路径: $abs_path"

    # 检查是否为有效的项目根目录
    VALID_PROJECT=false
    if [ -d "$abs_path/.git" ]; then
        VALID_PROJECT=true
        print_info "检测到: .git (Git 项目)"
    elif [ -f "$abs_path/package.json" ]; then
        VALID_PROJECT=true
        print_info "检测到: package.json (Node.js 项目)"
    elif [ -f "$abs_path/Cargo.toml" ]; then
        VALID_PROJECT=true
        print_info "检测到: Cargo.toml (Rust 项目)"
    elif [ -f "$abs_path/requirements.txt" ]; then
        VALID_PROJECT=true
        print_info "检测到: requirements.txt (Python 项目)"
    elif [ -f "$abs_path/go.mod" ]; then
        VALID_PROJECT=true
        print_info "检测到: go.mod (Go 项目)"
    elif [ -f "$abs_path/pyproject.toml" ]; then
        VALID_PROJECT=true
        print_info "检测到: pyproject.toml (Python 项目)"
    fi

    # 如果不是标准项目目录，提示确认
    if [ "$VALID_PROJECT" = false ]; then
        print_warning "这不是一个标准的代码项目根目录"
        echo "  (未发现 .git, package.json, Cargo.toml 等)"
        echo ""

        # 检查是否在 WSL 中
        if grep -qE "Microsoft|WSL" /proc/version 2>/dev/null; then
            print_info "检测到 WSL 环境"
        fi

        read -p "仍要继续索引吗？(y/N): " confirm
        if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
            print_info "跳过: $proj_dir"
            continue
        fi
    fi

    # 进入目录并触发索引
    print_info "触发 Claude 索引..."

    cd "$abs_path"

    # 方法 1: 运行 claude --help 触发元数据读取
    # 使用 timeout 防止卡住
    if timeout 10s claude --help > /dev/null 2>&1; then
        print_success "索引触发成功"
    else
        # 方法 2: 尝试直接进入目录
        print_info "尝试备用方法..."
        timeout 10s claude --version > /dev/null 2>&1 || true
    fi

    # 等待一下让文件写入
    sleep 1

    # 提示用户
    print_success "✅ $proj_dir 处理完成"
    echo ""
    echo "  建议: 进入目录运行一次 claude 以完成索引"
    echo "    cd $abs_path"
    echo "    claude"
    echo ""
    echo "  验证: 运行 'claude -r' 查看会话列表"
done

# 输出结果
echo ""
echo "========================================"
print_success "索引重建向导完成!"
echo "========================================"
echo ""
echo "验证清单:"
echo "  1. 进入项目: cd \"/你的新项目路径\""
echo "  2. 运行 claude: claude"
echo "  3. 查看规则: /rules"
echo "  4. 检查索引: claude -r"
echo ""
print_warning "重要: 如果之前有同名项目，Claude 可能会保留旧的会话"
print_warning "       建议在新的项目目录下开启全新会话"