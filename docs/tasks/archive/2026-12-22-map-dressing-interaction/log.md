# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## 2026-12-22 18:35 | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。

## 2026-12-22 | 完成交互与地图调整

- 结果：隐藏地图、门口的房型提示；化妆间改为清场后靠近镜台主动互动。无可用选项时可离开，未购买可重访。
- 改动：`src/game.gd`、`src/ui.gd`、`src/diorama.gd`、`src/i18n_en.gd`、`tests/special_rooms.gd`、`docs/PLAY_GUIDE.md`。
- 验证：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 全部通过，涵盖资源不足、戏路已满、购买、换装和重访。`git diff --check` 通过。
- 未进行人工画面检查。下一步无。
