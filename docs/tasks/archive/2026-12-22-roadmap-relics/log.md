# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## 2026-12-22 18:11 | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。

## 2026-12-22 | 完成遗物系统

- 结果：补齐 30 件遗物与元数据；新增 17 个效果钩子，重做倒彩哨子/失灵追光；头目奖励六选二，普通房 22% 确定性掉落；卡片显示稀有度与六卡布局。
- 改动：`src/data.gd`、`src/game.gd`、`src/ui.gd`、`src/i18n_en.gd`、`tests/relics.gd`、`tools/run_tests.ps1`。
- 验证：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 退出 0；i18n 1073 条 0 问题，controls/smoke/relics/special_rooms/deep 全通过。`tests/relics.gd` 全部断言通过。
- 风险：未做窗口版人工视觉验收；与房间类型任务共享工作树。
- 下一步：主代理合并检查后在窗口版复验六卡排版与最终全套测试。

## 2026-12-22 | 按用户澄清收窄为出现率微调

- 范围变化：用户确认遗物已有实现，只需要缓解一层半遇不到的问题。
- 清理：撤回本任务新增的 17 件遗物、rarity/hook 元数据、稀有度权重、头目六选二与额外效果钩子；恢复原 13 件、原描述和原奖励流程。
- 最终保留：普通房清场 22% 确定性掉落及对应 `tests/relics.gd`。
- 验证：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 退出 0；i18n 994 条 0 问题，controls/smoke/relics/special_rooms/deep 全部 fails=0。
- 说明：本文件上方“完成遗物系统”是本任务中途越界的记录，随后已按用户最新范围撤回，最终状态以本段和 state 为准。
