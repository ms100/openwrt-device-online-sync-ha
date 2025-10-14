# OpenWrt设备在线同步Home Assistant脚本

这是一个为OpenWrt路由器系统设计的设备在线同步ha脚本，可以监控多个设备的网络连接状态，并根据设备在线情况自动控制Home Assistant中的开关。

## 功能特性

- 🔍 **设备监控**: 监控指定设备的MAC地址，检测其网络连接状态
- 🏠 **Home Assistant集成**: 自动调用Home Assistant API控制开关
- 📊 **智能控制**: 当所有设备断开时关闭开关，有设备连接时打开开关
- 🚀 **系统服务**: 作为OpenWrt系统服务运行，支持开机自启
- 📝 **日志记录**: 完整的操作日志记录
- ⚙️ **配置管理**: 支持配置文件管理，易于维护

## 工作原理

脚本通过以下方式监控设备状态：

1. **ARP表检查**: 使用`arp`命令检查指定MAC地址是否在ARP表中
2. **状态判断**: 统计在线设备数量，判断整体状态
3. **API调用**: 当状态发生变化时，调用Home Assistant REST API
4. **循环监控**: 按设定间隔持续监控设备状态

## 系统要求

- OpenWrt系统（推荐19.07或更新版本）
- 支持shell脚本的路由器
- 网络连接正常
- Home Assistant实例可访问

## 安装步骤

### 1. 下载脚本文件

将以下文件上传到您的OpenWrt路由器：
- `device_online_sync_ha.sh` - 主监控脚本
- `device_online_sync_ha.init` - 系统服务脚本
- `device_online_sync_ha.conf.example` - 配置文件示例
- `install.sh` - 自动安装脚本

### 2. 自动安装（推荐）

```bash
# 上传文件到路由器后，执行安装脚本
chmod +x install.sh
./install.sh
```

### 3. 手动安装

```bash
# 设置执行权限
chmod +x device_online_sync_ha.sh
chmod +x device_online_sync_ha.init

# 复制文件到系统目录
cp device_online_sync_ha.sh /usr/bin/
cp device_online_sync_ha.init /etc/init.d/device_online_sync_ha

# 启用服务
/etc/init.d/device_online_sync_ha enable
```

## 配置说明

### 1. 编辑配置文件

配置文件位置：`/etc/config/device_online_sync_ha.conf`

```bash
# 编辑配置文件
nano /etc/config/device_online_sync_ha.conf
```

### 2. 配置参数说明

| 参数 | 说明 | 示例 |
|------|------|------|
| `DEVICES` | 监控设备的MAC地址列表 | `00:11:22:33:44:55` |
| `HA_URL` | Home Assistant地址 | `http://192.168.1.100:8123` |
| `HA_TOKEN` | 长期访问令牌 | `eyJ0eXAiOiJKV1QiLCJhbGciOiJIUzI1NiJ9...` |
| `HA_ENTITY_ID` | 开关实体ID | `switch.living_room_light` |
| `CHECK_INTERVAL` | 检查间隔（秒） | `30` |
| `NETWORK_INTERFACE` | 网络接口名称 | `br-lan` |

### 3. 获取设备MAC地址

```bash
# 查看当前连接的设备
arp -i br-lan | grep -v incomplete

# 或者使用ip命令
ip neigh show dev br-lan
```

### 4. 获取Home Assistant令牌

1. 登录Home Assistant
2. 进入 **配置** → **用户**
3. 点击您的用户名
4. 滚动到底部，点击 **长期访问令牌**
5. 创建新令牌并复制

### 5. 获取开关实体ID

1. 在Home Assistant中进入 **开发者工具** → **状态**
2. 搜索您的开关名称
3. 复制实体ID（如：`switch.living_room_light`）

## 使用方法

### 服务管理命令

```bash
# 启动服务
/etc/init.d/device_online_sync_ha start

# 停止服务
/etc/init.d/device_online_sync_ha stop

# 重启服务
/etc/init.d/device_online_sync_ha restart

# 查看服务状态
/etc/init.d/device_online_sync_ha status

# 重新加载配置
/etc/init.d/device_online_sync_ha reload
```

### 手动运行脚本

```bash
# 启动监控
device_online_sync_ha.sh start

# 停止监控
device_online_sync_ha.sh stop

# 查看状态
device_online_sync_ha.sh status

# 重启监控
device_online_sync_ha.sh restart

# 显示帮助
device_online_sync_ha.sh help
```

## 日志查看

```bash
# 查看实时日志
tail -f /var/log/device_online_sync_ha.log

# 查看最近100行日志
tail -n 100 /var/log/device_online_sync_ha.log

# 搜索特定设备的日志
grep "00:11:22:33:44:55" /var/log/device_online_sync_ha.log
```

## 故障排除

### 常见问题

1. **服务无法启动**
   - 检查配置文件语法
   - 确认依赖包已安装
   - 查看日志文件

2. **无法连接Home Assistant**
   - 检查网络连通性
   - 验证URL和令牌
   - 确认防火墙设置

3. **设备状态检测不准确**
   - 检查网络接口名称
   - 确认MAC地址格式正确
   - 调整检查间隔

### 调试模式

```bash
# 手动测试设备检测
arp -i br-lan | grep "00:11:22:33:44:55"

# 测试Home Assistant API
curl -X POST \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"state": "on"}' \
  http://YOUR_HA_IP:8123/api/states/switch.YOUR_SWITCH
```

## 高级配置

### 自定义网络接口

如果您的路由器使用不同的网络接口：

```bash
# 查看可用接口
ifconfig

# 修改配置文件中的接口名称
NETWORK_INTERFACE=eth0.2
```

### 调整检查频率

根据网络环境调整检查间隔：

```bash
# 快速响应（10秒）
CHECK_INTERVAL=10

# 标准响应（30秒）
CHECK_INTERVAL=30

# 节能模式（60秒）
CHECK_INTERVAL=60
```

### 多开关控制

如果需要控制多个开关，可以修改脚本或创建多个配置文件。

## 安全注意事项

1. **令牌安全**: 不要在公开场合分享您的Home Assistant令牌
2. **网络访问**: 限制对Home Assistant的访问权限
3. **日志安全**: 定期清理日志文件，避免占用过多存储空间
4. **权限控制**: 确保脚本文件权限设置正确

## 更新和维护

### 更新脚本

```bash
# 备份当前配置
cp /etc/config/device_online_sync_ha.conf /etc/config/device_online_sync_ha.conf.backup

# 更新脚本文件
# 重新启动服务
/etc/init.d/device_online_sync_ha restart
```

### 定期维护

- 检查日志文件大小
- 验证设备MAC地址是否变化
- 测试Home Assistant连接
- 更新依赖包

## 技术支持

如果您遇到问题或需要帮助：

1. 查看日志文件获取错误信息
2. 检查配置文件语法
3. 验证网络连接和权限设置
4. 参考OpenWrt和Home Assistant官方文档

## 许可证

此脚本采用MIT许可证，您可以自由使用、修改和分发。

## 更新日志

### v1.0
- 初始版本发布
- 支持基本的设备监控功能
- 集成Home Assistant API
- 提供完整的安装和配置说明

---

**注意**: 使用此脚本前，请确保您了解其工作原理，并在测试环境中验证功能正常后再部署到生产环境。
