# Changelog

## v1.3.0

第一个公开版本。

- 开机把 `accelerometer_rotation` 置 0，被改开就压回；`inotifyd` 监听，没它则轮询
- WebUI：看状态、一键切换锁定
- 音量键：音量＋ 切换锁定，音量－ 退出
- `narctl`：on/off、mode、interval、backend、pause、log 等免重启调节
- 日志默认关闭，开启后上限 64 KiB
