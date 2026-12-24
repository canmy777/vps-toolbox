#!/bin/bash
# VPS 一键工具箱
# 把常用一键脚本整合到一个总菜单
#
# 用法：
#   sudo bash toolbox.sh
#   或安装后直接输入：box（不是 root 时自动 sudo 提权）
#
# 菜单：
#   1 kejilion 面板
#   2 eooce SSH工具箱
#   3 SOCKS5 一键搭建
#   4 FRP 一键安装
#   5 dun 盾 @byJoey
#   6 BBR 管理脚本 @byJoey
#   7 3x-ui 面板
#   9 更新脚本
#   0 退出
#
# 说明：每个选项先下载对应脚本到临时文件，校验非空后再执行，
# 执行完删除临时文件并返回主菜单。下载失败不会悄悄跳过。

# ---------- 颜色 ----------
GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info()  { echo -e "${GREEN}[i]${NC} $*" >&2; }
warn()  { echo -e "${YELLOW}[!]${NC} $*" >&2; }
error() { echo -e "${RED}[x]${NC} $*" >&2; exit 1; }

# ---------- 工具箱自身地址 ----------
TOOLBOX_URL="https://raw.githubusercontent.com/canmy777/vps-toolbox/main/toolbox.sh"

# ---------- 必须有 curl ----------
if ! command -v curl >/dev/null 2>&1; then
    error "缺少 curl，请先安装：apt install -y curl"
fi

# ---------- 需要 root：不是 root 时自动用 sudo 重新执行 ----------
# 输入 box 实际就是运行 sudo box，不用再手动加 sudo
if [ "$(id -u)" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
        case "$0" in
            /dev/fd/*|bash)
                # 管道/标准输入运行：$0 不是真实文件，先下载到临时文件再用 sudo 执行
                tmp=$(mktemp) || error "无法创建临时文件"
                if curl -fsSL "$TOOLBOX_URL" -o "$tmp" 2>/dev/null && [ -s "$tmp" ]; then
                    exec sudo bash "$tmp" "$@"
                else
                    rm -f "$tmp"
                    error "下载失败，请检查网络或用 root 运行"
                fi
                ;;
            *)
                exec sudo bash "$(readlink -f "$0")" "$@"
                ;;
        esac
    else
        error "请用 root 运行，或先安装 sudo"
    fi
fi

# ---------- 安装快捷键 box ----------
# 首次运行时把自己复制到 /usr/local/bin/box，以后直接输入 box 即可打开
# 通过 curl 管道运行时 $0 是 /dev/fd/*，改从 GitHub 拉取一份安装
install_shortcut() {
    local src dst tmp
    dst="/usr/local/bin/box"
    # 管道运行：$0 是 /dev/fd/*，readlink 后会变成 pipe:[...]，所以直接判 $0
    case "$0" in
        /dev/fd/*)
            tmp=$(mktemp) || return 0
            if curl -fsSL "$TOOLBOX_URL" -o "$tmp" 2>/dev/null && [ -s "$tmp" ]; then
                if cp "$tmp" "$dst" 2>/dev/null && chmod +x "$dst" 2>/dev/null; then
                    info "已安装快捷键：以后直接输入 box 即可打开工具箱"
                fi
            else
                warn "快捷键安装失败（无法从 $TOOLBOX_URL 下载）"
            fi
            rm -f "$tmp"
            return 0
            ;;
    esac
    src=$(readlink -f "$0" 2>/dev/null)
    [ -f "$src" ] || return 0
    if [ -f "$dst" ] && cmp -s "$src" "$dst"; then
        return 0
    fi
    if cp "$src" "$dst" 2>/dev/null && chmod +x "$dst" 2>/dev/null; then
        info "已安装快捷键：以后直接输入 box 即可打开工具箱"
    fi
}

# ---------- 下载并运行远程脚本 ----------
run_remote() {
    local name="$1" url="$2" tmp
    echo
    info "正在启动：$name"
    info "来源：$url"
    tmp=$(mktemp) || { warn "无法创建临时文件"; return 0; }
    if ! curl -fsSL "$url" -o "$tmp"; then
        warn "下载失败：$url（请检查网络或链接）"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    if [ ! -s "$tmp" ]; then
        warn "下载的文件为空：$url"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    echo
    bash "$tmp" || warn "$name 执行结束（返回码非 0，可能是脚本本身退出或失败）"
    rm -f "$tmp"
    echo
    read -rp "按回车返回主菜单..." _ || true
}

# ---------- 更新工具箱自身 ----------
# 从 GitHub 拉取最新版，覆盖本地脚本文件和 /usr/local/bin/box
# 更新完用新版替换当前进程，菜单立即生效
update_toolbox() {
    local tmp self dst
    dst="/usr/local/bin/box"
    echo
    info "正在检查更新：$TOOLBOX_URL"
    tmp=$(mktemp) || { warn "无法创建临时文件"; return 0; }
    if ! curl -fsSL "$TOOLBOX_URL" -o "$tmp"; then
        warn "下载失败，请检查网络"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    if [ ! -s "$tmp" ]; then
        warn "下载的文件为空"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    # 简单校验：确实是工具箱脚本，防止拉到错误页面
    if ! grep -q "VPS 一键工具箱" "$tmp"; then
        warn "下载的内容不是工具箱脚本，已取消更新"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    # 本地脚本文件（非管道运行时 $0 是真实文件）
    self=""
    case "$0" in
        /dev/fd/*) ;;
        *) self=$(readlink -f "$0" 2>/dev/null) ;;
    esac
    # 已是最新则不覆盖
    if [ -n "$self" ] && [ -f "$self" ] && cmp -s "$tmp" "$self" \
        && [ -f "$dst" ] && cmp -s "$tmp" "$dst"; then
        info "已是最新版本，无需更新"
        rm -f "$tmp"
        echo
        read -rp "按回车返回主菜单..." _ || true
        return 0
    fi
    if [ -n "$self" ] && [ -f "$self" ]; then
        if cp "$tmp" "$self" 2>/dev/null && chmod +x "$self" 2>/dev/null; then
            info "已更新本地脚本：$self"
        else
            warn "更新本地脚本失败：$self"
        fi
    fi
    if cp "$tmp" "$dst" 2>/dev/null && chmod +x "$dst" 2>/dev/null; then
        info "已更新快捷键：$dst"
    else
        warn "更新快捷键失败：$dst"
    fi
    rm -f "$tmp"
    echo
    info "更新完成，正在重新加载最新版..."
    if [ -n "$self" ] && [ -f "$self" ]; then
        exec bash "$self"
    elif [ -f "$dst" ]; then
        exec bash "$dst"
    else
        exit 0
    fi
}

# ---------- 主菜单 ----------
main_menu() {
    while true; do
        echo
        echo "=============================================="
        echo "  VPS 一键工具箱"
        echo "=============================================="
        echo "  1. kejilion 面板"
        echo "  2. eooce SSH工具箱"
        echo "  3. SOCKS5 一键搭建"
        echo "  4. FRP 一键安装"
        echo "  5. dun 盾 @byJoey"
        echo "  6. BBR 管理脚本 @byJoey"
        echo "  7. 3x-ui 面板"
        echo "----------------------------------------------"
        echo "  9. 更新脚本"
        echo "  0. 退出"
        echo "----------------------------------------------"
        echo "  快捷键：box"
        echo "=============================================="
        read -rp "请输入选项 [0-7,9]: " choice
        case "$choice" in
            1) run_remote "kejilion 面板" "https://kejilion.sh" ;;
            2) run_remote "eooce SSH工具箱" "https://ssh_tool.eooce.com" ;;
            3) run_remote "SOCKS5 一键搭建" "https://raw.githubusercontent.com/canmy777/socks5-install/main/socks5.sh" ;;
            4) run_remote "FRP 一键安装" "https://raw.githubusercontent.com/canmy777/frp-openwrt-one-click/master/bootstrap.sh" ;;
            5) run_remote "dun 盾 @byJoey" "https://github.com/byJoey/dun/releases/latest/download/install.sh" ;;
            6) run_remote "BBR 管理脚本 @byJoey" "https://raw.githubusercontent.com/byJoey/Actions-bbr-v3/refs/heads/main/install.sh" ;;
            7) run_remote "3x-ui 面板" "https://raw.githubusercontent.com/MHSanaei/3x-ui/main/install.sh" ;;
            9) update_toolbox ;;
            0) echo "退出"; exit 0 ;;
            *) echo "无效选项，请重新输入" ;;
        esac
    done
}

install_shortcut
main_menu
