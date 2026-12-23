# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## 2026-12-22 18:10 | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。

## 2026-12-22 18:20 | 补齐四种特殊房

- 结果：地图生成改为每种特殊房各一间并优先支路；新增化妆间二选一（20 彩筹开戏路 / 本局换已解锁技能）和排练室 20 秒限时击破（成功三选一杂物，超时无奖励）。小地图/大地图/路线提示与 HUD 倒计时同步更新，排练状态写入 run 快照。
- 改动：`src/game.gd`、`src/ui.gd`、`src/i18n_en.gd`、`tests/special_rooms.gd`、`tools/run_tests.ps1`、本任务记录。
- 验证：直接以 Godot 4.8 无头运行 `tests/special_rooms.gd`、`tests/controls.gd`、`tests/smoke.gd`、`tests/deep_smoke.gd`，四者均退出 0 且 fails=0；`git diff --check -- src/game.gd src/ui.gd src/i18n_en.gd tools/run_tests.ps1` 无输出。
- 失败与绕过：统一 `tools/run_tests.ps1` 在 i18n 阶段被并行遗物任务尚未翻译的新增文案阻断，尚未进入测试阶段；这些翻译不是本任务改动，待该线补齐后统一重跑。
- 下一步：并行任务收尾后运行统一脚本确认合并结果并交回主代理。

## 2026-12-22 | 主代理合并验证

- 结果：并行遗物线收窄为原有 13 件加 22% 普通房掉落；移除了奖励 UI 对临时 rarity 字段的依赖，保留四房型与统一测试入口。
- 验证：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 退出 0；i18n 994 条 0 问题，controls/smoke/relics/special_rooms/deep 全部 fails=0。
- 未验证：窗口版人工视觉复看。
- 下一步：归档完成，可交用户。
