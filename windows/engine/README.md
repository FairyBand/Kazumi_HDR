# Windows HDR 合成与验证

## 构建

Windows 播放器和诊断程序使用自定义 Flutter Windows API。仅更新 Dart SDK 或安装官方 Flutter 预编译引擎无法提供这两个导出函数。补丁基于 Flutter 3.50.3（`493b58a7f990b9f69491a0116208c713946ece77`），从 FairyBand/kazumi-flutter-engine 的 `8826dc2814e` 移植了接口，并改用了独立的 DirectComposition 目标。

准备好 [Flutter 引擎源码构建环境](https://github.com/flutter/flutter/blob/master/docs/engine/contributing/Setting-up-the-Engine-development-environment.md) 后，在 Kazumi_HDR 根目录使用 PowerShell。下面假设 Flutter 源码已通过 gclient 同步，且处于上述版本。

```powershell
$flutter = "C:\src\flutter"
$patch = (Resolve-Path windows/engine/flutter-3.50.3-hdr.patch).Path
git -C $flutter apply --check $patch
if ($LASTEXITCODE) { throw "Flutter source does not match" }
git -C $flutter apply $patch
if ($LASTEXITCODE) { throw "Patch failed" }
Push-Location "$flutter\engine\src"
python flutter/tools/gn --runtime-mode release --no-goma
ninja -C out/host_release
Pop-Location
& "$flutter\bin\flutter.bat" --local-engine-src-path="$flutter\engine\src" --local-engine=host_release --local-engine-host=host_release build windows --release
```

需使用同一版本的引擎 DLL、导入库和包装头文件。应用仓库中的补丁不会自动修改本机 Flutter，也不会自动接入 GitHub Actions。上述 Windows 命令需在 Windows 构建机验证。

## 合成路径

* ANGLE 在 Flutter 窗口的上层目标合成 UI。引擎在同一个 HWND 的下层目标显示 PQ / BT.2020 视频。视频层独立于 EGL 窗口表面的重建，Flutter 通过透明绘制区域露出视频。当前每个 Flutter 视图支持一个轴对齐的视频矩形，不支持任意旋转和复杂遮罩。
* 直接模式把 DXGI 后缓冲交给 mpv，宿主统一 Present。去掉了应用层的跨设备共享纹理和每帧 CopyResource。驱动和桌面合成器仍可能拷贝。渲染上下文初始化失败时重试旧路径。若只在呈现阶段遇到黑屏、闪烁或驱动问题，可手动切换兼容模式。
* Windows 在创建输出时读取峰值亮度。更改后重新打开视频。DXGI 的 [MaxMasteringLuminance](https://learn.microsoft.com/windows/win32/api/dxgi1_5/ns-dxgi1_5-dxgi_hdr_metadata_hdr10) 使用整数 nit。SDR 映射无法恢复片源没有记录的高光细节。

## 对照测试

开启系统 HDR，退出已运行的程序，在同一显示器、分辨率和刷新率下重复播放同一段 SDR 片源。每次改变环境变量后重新启动应用。

```powershell
$exe = ".\build\windows\x64\runner\Release\kazumi.exe"
$env:KAZUMI_HDR_PLAYER_TEST_FILE = "C:\video\sample.mp4"
$env:KAZUMI_HDR_COMPAT = "0"
& $exe
# 完全退出后再运行
$env:KAZUMI_HDR_COMPAT = "1"
& $exe
Remove-Item Env:KAZUMI_HDR_PLAYER_TEST_FILE, Env:KAZUMI_HDR_COMPAT
```

从调试输出确认实际使用 direct 或 compat。可单独设置 `KAZUMI_HDR_DCOMP_TEST=1` 检查原生色块。正式播放器中检查弹幕、字幕、控制栏、裁切和 4:3，测试暂停缩放、跨 DPI 拖动、全屏和连续切换 SDR/HDR。记录同一片段的 GPU 复制引擎负载、独立显存、掉帧和帧时间分位数。对比前先确认两个模式的峰值和 Anime4K 设置相同。
