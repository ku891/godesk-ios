# -*- coding: utf-8 -*-
import sys

p = r'g:\Projects\GoDesk\项目设计.md'

entry = '''
### [30] 2026-12-10 iOS 版：GitHub Actions 云构建未签名 ipa（Sideloadly 免费签名安装，1.5.12）
- 需求来源：用户要求把 GoDesk 编译并安装到 iPhone（iOS 18）。本机为 Windows，无 Apple 工具链无法本地构建 iOS；经用户确认采用：GitHub Actions macOS runner 云构建未签名 ipa + Windows 端 Sideloadly 以免费 Apple ID 重签名安装（7 天有效期）。
- 影响文件：新增 `.github/workflows/godesk-ios-ipa.yml`；工作区外构建快照仓库（推送至用户 GitHub 仓库，不入本库）；无 Rust/Dart 源码改动，iOS 品牌沿用 [29]（主色 #2E6BE6、AppIcon 全套 GoDesk 图标、显示名 GoDesk）。
- 具体改动：
  1. 新增独立工作流 `godesk-ios-ipa.yml`（workflow_dispatch 手动触发，macos-latest）：Flutter 3.24.5（含 dropdown enableFilter 补丁）+ Rust 1.75 + target aarch64-apple-ios + vcpkg arm64-ios（commit 9e593bb1）；`cargo build --locked --features flutter,hwcodec --release --target aarch64-apple-ios --lib` → `flutter build ipa --release --no-codesign` → 手工打包 `Payload/Runner.app` 为未签名 ipa → upload-artifact 供下载。
  2. 构建快照：当前工作区（含 [26]-[29] 全部改动与未提交重构）复制为独立快照仓库；`libs/hbb_common` 子模块展开为普通目录，bridge 生成文件（`src/bridge_generated*.rs`、`flutter/lib/generated_bridge*.dart`）强制纳入，免 codegen 直接编译。
  3. 安装路径：GitHub 下载 ipa → Windows Sideloadly 以免费 Apple ID 重签名安装；iOS 18 需在 iPhone 设置中开启开发者模式；免费签名 7 天到期后重签（同一 ipa 可复用）。
  4. 不改动：iOS 工程 Bundle ID（com.carriez.flutterHbb）、exportOptions.plist、连接协议与服务器配置。
- 验证方式：Actions 构建全绿；ipa 结构核验（Payload/Runner.app、Info.plist 版本 1.5.12、arm64）；Sideloadly 安装到 iPhone；运行时核对 GoDesk 图标、品牌主色与页面风格。
- 实测结果（2026-12-10）：
  1. （待回填）
- Git 提交：无（未经要求不提交）。


******************************
2026-12-10 提问：
我有iPhone手机需要安装在它上面,帮我编译好
******************************
'''

with open(p, 'rb') as f:
    data = f.read()
text = data.decode('utf-8')
text = text.replace('\r\n', '\n')
if not text.endswith('\n'):
    text += '\n'
text += entry
text = text.replace('\n', '\r\n')
with open(p, 'wb') as f:
    f.write(text.encode('utf-8'))

print('DOC_LINES', len(text.split('\r\n')))
print('HAS_30', '### [30]' in text)
print('HAS_Q', '我有iPhone手机需要安装在它上面' in text)
