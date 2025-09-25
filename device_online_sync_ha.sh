#!/bin/sh
# OpenWrt设备监控脚本
# 功能：监控多个设备的联网状态，控制Home Assistant开关
# 作者：AI Assistant
# 版本：1.0

# 配置文件路径
CONFIG_FILE="/etc/config/device_online_sync_ha.conf"
LOG_FILE="/var/log/device_online_sync_ha.log"
PID_FILE="/var/run/device_online_sync_ha.pid"

# 日志函数
log() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >>"$LOG_FILE"
}

# 加载配置文件
load_config() {
    if [ ! -f "$CONFIG_FILE" ]; then
        log "错误：配置文件 $CONFIG_FILE 不存在"
        log "请先创建配置文件或复制示例配置文件"
        exit 1
    fi

    # 读取配置文件
    . "$CONFIG_FILE"

    # 验证配置
    if [ -z "$DEVICES" ] || [ -z "$HA_URL" ] || [ -z "$HA_TOKEN" ] || [ -z "$HA_ENTITY_ID" ]; then
        log "错误：配置文件不完整，请检查配置"
        exit 1
    fi

    log "配置加载成功"
    log "监控设备数量: $(echo "$DEVICES" | wc -l)"
    log "Home Assistant URL: $HA_URL"
    log "开关实体ID: $HA_ENTITY_ID"
}

# 检查设备是否在线
check_device_online() {
    local mac="$1"
    local interface="$2"
    # local interface=$(cat /proc/net/arp | grep '0x[26]' | grep -w -i "$mac" | awk '{print $6}' | grep -v "^$" | sort -u | head -n1)
    local ip=$(cat /proc/net/arp | grep '0x[26]' | grep -w -i "$mac" | awk '{print $1}' | grep -v "^$" | sort -u | head -n1)

    # 使用arping命令发包检查设备响应
    ip_ms=$(arping -I "$interface" -c 20 -f -w 3 "$ip" 2>/dev/null)

    if echo "$ip_ms" | grep -q "ms"; then
        return 0 # 设备在线
    else
        return 1 # 设备离线
    fi
}

# 检查所有设备状态
check_all_devices() {
    local online_count=0
    local total_count=0

    for device in $DEVICES; do
        # 跳过空行和注释行
        if [ -n "$device" ] && ! echo "$device" | grep -q '^#'; then
            total_count=$((total_count + 1))
            if check_device_online "$device" "$NETWORK_INTERFACE"; then
                online_count=$((online_count + 1))
                log "设备 $device 在线"
            else
                log "设备 $device 离线"
            fi
        fi
    done

    echo "$online_count:$total_count"
}

# 调用Home Assistant API
call_ha_api() {
    local state="$1"
    local url="$HA_URL/api/states/$HA_ENTITY_ID"

    log "调用Home Assistant API，设置开关状态为: $state"

    # 构建JSON数据
    local json_data="{\"state\": \"$state\"}"

    # 发送HTTP请求
    local response=$(curl -s -X POST \
        -H "Authorization: Bearer $HA_TOKEN" \
        -H "Content-Type: application/json" \
        -d "$json_data" \
        "$url")

    if [ $? -eq 0 ]; then
        log "Home Assistant API调用成功: $response"
        return 0
    else
        log "错误：Home Assistant API调用失败"
        return 1
    fi
}

# 主监控循环
monitor_loop() {
    local last_state="unknown"
    local off_nums=0

    log "开始监控循环，检查间隔: ${CHECK_INTERVAL}秒"

    while true; do
        # 检查所有设备状态
        local device_status=$(check_all_devices)
        local online_count=$(echo "$device_status" | cut -d: -f1)
        local total_count=$(echo "$device_status" | cut -d: -f2)

        log "当前状态: $online_count/$total_count 设备在线"

        # 确定当前状态
        local current_state
        if [ "$online_count" -eq 0 ] && [ "$total_count" -gt 0 ]; then
            current_state="off"
        elif [ "$online_count" -gt 0 ]; then
            current_state="on"
            off_nums=0
        else
            current_state="unknown"
        fi

        # 如果状态发生变化，调用Home Assistant API
        if [ "$current_state" != "$last_state" ] && [ "$current_state" != "unknown" ]; then
            if [ "$current_state" = "off" ]; then
                off_nums=$((off_nums + 1))
                if [ "$off_nums" -ge 3 ]; then
                    call_ha_api "off"
                    log "状态变化: $last_state -> $current_state"
                    last_state="$current_state"
                    off_nums=0
                fi
            elif [ "$current_state" = "on" ]; then
                call_ha_api "on"
                log "状态变化: $last_state -> $current_state"
                last_state="$current_state"
            fi
        fi

        # 等待下次检查
        sleep "$CHECK_INTERVAL"
    done
}

# 启动监控
start_monitor() {
    log "启动设备监控服务"

    # 检查是否已经在运行
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            log "监控服务已经在运行 (PID: $pid)"
            exit 1
        else
            log "清理过期的PID文件"
            rm -f "$PID_FILE"
        fi
    fi

    # 加载配置
    load_config

    # 启动监控循环
    monitor_loop &

    # 保存PID
    echo $! >"$PID_FILE"
    log "监控服务已启动 (PID: $!)"
}

# 停止监控
stop_monitor() {
    log "停止设备监控服务"

    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            kill "$pid"
            log "监控服务已停止 (PID: $pid)"
        else
            log "监控服务未运行"
        fi
        rm -f "$PID_FILE"
    else
        log "PID文件不存在，监控服务可能未运行"
    fi
}

# 查看状态
status_monitor() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 "$pid" 2>/dev/null; then
            log "监控服务正在运行 (PID: $pid)"

            # 显示当前设备状态
            if [ -f "$CONFIG_FILE" ]; then
                . "$CONFIG_FILE"
                local device_status=$(check_all_devices)
                local online_count=$(echo "$device_status" | cut -d: -f1)
                local total_count=$(echo "$device_status" | cut -d: -f2)
                log "当前设备状态: $online_count/$total_count 在线"
            fi
        else
            log "监控服务未运行 (PID文件过期)"
            rm -f "$PID_FILE"
        fi
    else
        log "监控服务未运行"
    fi
}

# 显示帮助信息
show_help() {
    echo "OpenWrt设备监控脚本"
    echo ""
    echo "用法: $0 {start|stop|restart|status|help}"
    echo ""
    echo "命令:"
    echo "  start   启动监控服务"
    echo "  stop    停止监控服务"
    echo "  restart 重启监控服务"
    echo "  status  查看服务状态"
    echo "  help    显示此帮助信息"
    echo ""
    echo "配置文件: $CONFIG_FILE"
    echo "日志文件: $LOG_FILE"
}

# 主程序
case "$1" in
start)
    start_monitor
    ;;
stop)
    stop_monitor
    ;;
restart)
    log "重启监控服务"
    stop_monitor
    sleep 2
    start_monitor
    ;;
status)
    status_monitor
    ;;
help | --help | -h)
    show_help
    ;;
*)
    show_help
    exit 1
    ;;
esac

exit 0
