# No Auto-Rotate

把 Android 的自动旋转开关按在 0 上的 KernelSU 模块。

起因：让 AI 通过 ADB 操作手机，总是莫名其妙把自动旋转打开。

## 它做什么

- 开机把 `system/accelerometer_rotation` 写成 `0`
- 之后谁把它改回 `1`，就再压回 `0`
- 不动 `user_rotation`，不影响当前屏幕方向

锁定可以随时开关，改完立即生效，不用重启。入口有三个：

- WebUI：模块页的 WebUI 按钮
- 音量键：模块页的「执行」按钮
- narctl：`su -c "sh /data/adb/modules/no-autorotate/bin/narctl status"`

## 测试过的环境

只在 OnePlus 13（PJZ110）、Android 16、KernelSU v3.3.2 上测试过，请机主自行判断是否刷入。

## 安装

1. 到 Releases 下载 `no-autorotate-v1.4.1.zip`
2. KernelSU 管理器 → 模块 → 从本地安装
3. 重启

装完就是锁定状态。

## 使用

### WebUI

模块页里会多一个 WebUI 按钮。打开能看到当前锁定状态、`accelerometer_rotation` 的值和守护进程有没有在跑；点按钮切锁定，立即生效。

页面走的是 KernelSU 的 `ksu.exec` / `ksu.moduleInfo` 接口，在别的管理器里打不开或者提示没法执行命令的话，那就是接口不一样。

### 音量键

模块页点「执行」，进音量键界面：

- **音量＋**：开锁定
- **音量－**：关锁定

60 秒没有操作就自动退出，这时执行页右下角才会出现关闭按钮（✕）。按左上角返回也能离开，脚本最迟一分钟内自己停。

### 命令行

```sh
su
NAR="sh /data/adb/modules/no-autorotate/bin/narctl"

$NAR                 # status，看状态
$NAR on              # 开锁定，立刻写一遍并起守护
$NAR off             # 关锁定，守护停掉
$NAR toggle
$NAR mode once       # 改成开机写一次就收手
$NAR pause 10        # 临时放开 10 分钟，到点自动锁回
$NAR resume
$NAR log on          # 日志，默认关
$NAR log show
$NAR help
```

| 命令 | 作用 |
| --- | --- |
| `status` | 配置、守护、当前值 |
| `on` / `off` / `toggle` | 锁定开关，立即生效 |
| `mode lock\|once` | `lock` 持续锁；`once` 开机写一次就撒手 |
| `interval <秒>` | 轮询间隔 1~300，只在没有 `inotifyd` 时用得上 |
| `backend auto\|inotify\|poll` | 监听方式，默认 `auto` |
| `pause <分钟>` / `resume` | 临时解锁一段时间 |
| `apply` | 重新读一遍 `config.conf` 并写一遍 |
| `log on\|off\|show\|clear` | 日志开关 / 查看 / 清空 |

## 配置

都在 `config.conf`，也可以直接改文件，改完 `narctl apply`。

| 字段 | 默认 | 说明 |
| --- | --- | --- |
| `ENABLED` | `1` | `1` 锁定，`0` 完全不管 |
| `MODE` | `lock` | `lock` 一直锁；`once` 开机写一次就撒手 |
| `BACKEND` | `auto` | `auto` / `inotify` / `poll` |
| `INTERVAL` | `5` | 轮询间隔，秒 |
| `USER_ID` | 空 | 多用户设备填 uid，单用户留空 |
| `RULES` | `system:accelerometer_rotation=0` | 命名空间:键=目标值，空格分隔多个 |
| `LOG` | `0` | `1` 写 `run/nar.log`，`0` 不写 |
| `PAUSE_UNTIL` | `0` | `narctl pause` 用的时间戳，不用手改 |

## 原理

`service.sh` 在 late_start 阶段以 root 运行，读 `config.conf`，`ENABLED=1` 就起守护 `nard`。

`nard` 默认用 `inotifyd` 盯 `/data/system/users/<uid>/` 下的 `*settings_*.xml*`。系统写设置是 AtomicFile：先写 `settings_system.xml.new`，再改名。事件到了就 `settings get` / `settings put` 把值按回去，改完马上再确认一次。`inotifyd` 起不来或者一直秒退，就退化成 `INTERVAL` 秒的轮询。`MODE=once` 时不驻留，开机写一次就完事。

设置值归系统的 SettingsProvider 管，`settings put` 写完就是持久的，重启还在，所以不用在开机时改别的东西。

## 日志

模块自己的，跟 KernelSU 的日志没关系。默认 `LOG=0` 不写。开了以后写 `run/nar.log`，只记改值、启动、出错这类事；超过 64 KiB 会把前面一半砍掉，留后 32 KiB。

## 卸载

KernelSU 里移除模块后重启。`uninstall.sh` 会杀掉守护、清掉 `run/`。`accelerometer_rotation` 保持卸载时的值，想开自动旋转把它点开就行。

## 文件

```
no-autorotate/
├── module.prop
├── config.conf
├── service.sh            开机启动
├── action.sh             音量键界面入口
├── customize.sh          安装时补执行位
├── uninstall.sh
├── bin/
│   ├── common.sh         公共函数
│   ├── nard              守护进程
│   ├── nar-event         inotifyd 回调
│   ├── narctl            命令行控制
│   └── nar-keys          音量键界面
├── webroot/index.html    WebUI
├── tools/build_zip.py
└── META-INF/             安装器占位
```

打包：`python tools/build_zip.py` → `no-autorotate-v1.4.1.zip`。

## License

MIT © lselisi
