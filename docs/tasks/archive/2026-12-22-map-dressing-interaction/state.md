---
id: 2026-12-22-map-dressing-interaction
status: done
updated: 2026-12-22
---

# 当前快照

## 已验证事实

- 地图与门口提示只显示路线、编号和探索状态，战斗中 HUD 使用场次编号。
- 化妆间进入后正常战斗，清场后镜台出现，靠近并按互动键才打开选择。
- 无可购买戏路或可换技能时仍可离开。未购买离开可再次交互，购买或换装后镜台失效。

## 已做决定

- 保留原有房间生成及其余奖励规则。镜台使用现有互动键。

## 下一步

- 无。

## 阻塞与待确认

- 无。尚未进行人工画面检查。

## 工作集

- `src/game.gd`、`src/ui.gd`、`src/diorama.gd`、`src/i18n_en.gd`
- `tests/special_rooms.gd`、`docs/PLAY_GUIDE.md`

## 验收对照

- 地图隐藏房型：回归检查地图及门口绘制代码不读取房型、房名或头目编号。
- 主动交互：测试进入、清场、远近交互及重访。
- 不会卡死：测试彩筹不足、技能未解锁和戏路已满时离开并恢复游戏。

## 最近验证

- `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 全部通过。
- `git diff --check` 通过。
