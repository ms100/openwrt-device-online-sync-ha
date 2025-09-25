#!/bin/sh
# OpenWrt设备监控服务安装脚本

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 打印带颜色的消息
print_info() {
    echo -e "${BLUE}[信息]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[成功]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[警告]${NC} $1"
}

print_error() {
    echo -e "${RED}[错误]${NC} $1"
}

# 检查是否为root用户
check_root() {
    if [ "$(id -u)" != "0" ]; then
        print_error "此脚本需要root权限运行"
        print_info "请使用: sudo $0"
        exit 1
    fi
}

# 检查OpenWrt系统
check_openwrt() {
    if [ ! -f "/etc/openwrt_release" ]; then
        print_warning "未检测到OpenWrt系统，但脚本将继续安装"
    else
        print_success "检测到OpenWrt系统"
    fi
}

# 安装依赖包
install_dependencies() {
    print_info "检查并安装依赖包..."

    # 检查curl是否安装
    if ! command -v curl >/dev/null 2>&1; then
        print_info "安装curl包..."
        opkg update
        opkg install curl
    else
        print_success "curl已安装"
    fi

    # 检查arp命令
    if ! command -v arping >/dev/null 2>&1; then
        print_info "安装iputils-arping包..."
        opkg update
        opkg install iputils-arping
    else
        print_success "arping命令可用"
    fi
}

# 安装脚本文件
install_script() {
    print_info "安装设备监控脚本..."

    # 复制主脚本
    cp device_online_sync_ha.sh /usr/bin/
    chmod +x /usr/bin/device_online_sync_ha.sh
    print_success "主脚本已安装到 /usr/bin/device_online_sync_ha.sh"

    # 复制init.d服务脚本
    cp device_online_sync_ha.init /etc/init.d/device_online_sync_ha
    chmod +x /etc/init.d/device_online_sync_ha
    print_success "服务脚本已安装到 /etc/init.d/device_online_sync_ha"

    # 启用服务
    /etc/init.d/device_online_sync_ha enable
    print_success "设备监控服务已启用，将在系统启动时自动运行"
}

# 创建配置文件
create_config() {
    print_info "创建配置文件..."

    if [ ! -f "/etc/config/device_online_sync_ha.conf" ]; then
        cp device_online_sync_ha.conf.example /etc/config/device_online_sync_ha.conf
        print_success "配置文件已创建: /etc/config/device_online_sync_ha.conf"
        print_warning "请编辑配置文件并设置正确的设备MAC地址和Home Assistant信息"
    else
        print_warning "配置文件已存在，跳过创建"
    fi
}

# 显示安装后的配置说明
show_post_install_info() {
    echo ""
    print_success "安装完成！"
    echo ""
    echo "接下来的步骤："
    echo "1. 编辑配置文件: /etc/config/device_online_sync_ha.conf"
    echo "2. 设置要监控的设备MAC地址"
    echo "3. 配置Home Assistant连接信息"
    echo "4. 启动服务: /etc/init.d/device_online_sync_ha start"
    echo ""
    echo "常用命令："
    echo "  启动服务:   /etc/init.d/device_online_sync_ha start"
    echo "  停止服务:   /etc/init.d/device_online_sync_ha stop"
    echo "  重启服务:   /etc/init.d/device_online_sync_ha restart"
    echo "  查看状态:   /etc/init.d/device_online_sync_ha status"
    echo ""
    echo "日志文件位置: /var/log/device_online_sync_ha.log"
    echo ""
}

# 主安装流程
main() {
    echo "=========================================="
    echo "    OpenWrt设备监控服务安装程序"
    echo "=========================================="
    echo ""

    # 检查权限和系统
    check_root
    check_openwrt

    # 安装依赖
    install_dependencies

    # 安装脚本
    install_script

    # 创建配置
    create_config

    # 显示安装后信息
    show_post_install_info
}

# 运行主程序
main "$@"
