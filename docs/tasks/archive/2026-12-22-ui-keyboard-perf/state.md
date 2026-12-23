---
id: 2026-12-22-ui-keyboard-perf
status: done
updated: 2026-12-22
---

# 当前快照

本任务的界面、全键盘、性能、审计整改和 v1.16 重打包均已完成并验证。

## 已验证事实

- 设置页为「声音与操作 / 显示与语言 / 按键绑定」三选项卡，统一标签、说明与控制列；纯键盘 Q/E 切页、方向键选择/调整、Enter 确认、Esc 返回。暂停页可进入同一设置并回到暂停。
- 纯键盘覆盖标题、选角、后台、衣橱、镜面升级、属性、奖励卡及商店嵌套选择、暂停和结算；战斗移动朝向即瞄准，J 普攻，K 读取当时方向并施放。
- 中英文字体切换、按实际宽度适配标题/奖励卡/HUD/小地图；路径文案分开翻译再拼接，修复英文属性页残留中文。六个演员的衣橱、升级、属性、局内属性矩阵均实机渲染检查。
- 新存档字段 control_mode 默认 mouse，旧档缺字段自动补默认；语言与回退字体只改现有设置结构。
- 性能：真实 OpenGL 1280×720、禁用 VSync 的 33 敌持续攻击压力基准从初测 avg 19.008ms/52.6fps、p95 21.846ms 降到最终稳态 avg 16.927ms/59.1fps、p95 19.641ms，>30ms 尖峰 0；10 敌稳态约 8.9ms/112fps。
- play.cmd 改用 console 版并保留错误输出/错误码；仓库新增 tools/run_tests.ps1 与 tests/。
- D:\game\release\LAST_ENCORE.exe 已重新导出，FileVersion/ProductVersion 为 1.16.0.0；ZIP 已重建并包含更新后的 HOW_TO_PLAY。导出 exe 实际启动响应正常。

## 已做决定

- 设置按职责分三页，不使用滚动；控制列固定右对齐，避免分辨率缩放后按钮拥挤。
- 英文复合说明先翻译字段再拼接，避免 i18n 片段扫描破坏长句。
- 保留正常战斗的完整方向光阴影；仅当敌人、弹幕和特效压力越过阈值时临时跳过阴影通道，负载下降后恢复。
- 发布目录在仓库外，重打包是独立交付步骤；未提交 Git commit。
- 输入模式、响应式版式和性能预算的长期约定已记入 docs/decisions/ADR-001-input-modes-and-layout.md。

## 下一步

1. 无待实现项。用户如需提交或发布到 GitHub Releases，可在此提交基础上进行。

## 阻塞与待确认

- 无。

## 工作集

- src/game.gd、src/ui.gd、src/diorama.gd、src/i18n_en.gd
- play.cmd、README.md、docs/PLAY_GUIDE.md、D:\game\release\
- tests/、tools/run_tests.ps1

## 验收对照

1. 通过：tests/controls.gd 验证三页导航、设置值、Esc 暂停内设置往返；真实渲染查看三页中英文。
2. 通过：tests/controls.gd 从标题新游戏一路到后台、战斗、奖励全键盘；控制测试 38 项无失败。
3. 通过：_matrix.gd 生成 84 张中英文关键页面并逐页检查；修正设置、后台头、镜像、衣橱、属性、HUD、小地图。
4. 通过：_perf.gd 改前/改后数据见日志；tools/run_tests.ps1 全通过，无脚本异常。
5. 通过：play.cmd 保留输出；回归脚本可运行；发布 exe/ZIP v1.16 已导出并启动验证。

## 最近验证

- pwsh tools/run_tests.ps1：i18n 964 条 0 问题；controls/smoke/deep 全通过。
- _matrix.gd：MATRIX DONE，实际 OpenGL 无脚本异常。
- _perf.gd --warm=300：最终稳态数据见上；33 敌峰值粒子 213、特效 50。
- 导出 exe：FileVersion 1.16.0.0，实际启动 Responding=True。
