---
id: 2026-12-22-jz-strike-sfx
status: done
updated: 2026-12-22
---

# 当前快照

惊蛰落雷已改为每道只播放一次独立合成的轻声落雷，不再载入或叠加旧的两层录音。数值、落点、节奏和视觉表现未改。

## 已验证事实

- `_resolve_jz_strike()` 调用 `_play_sfx("jz_strike", 1.0, -8.0)`；`jz_strike` 是两道 0.085/0.095 秒低频短衰减波形，噪声占比 0.08，振幅 0.16/0.15。
- `_build_sfx()` 已移除 `raw_zap` 与 `thunder`；旧素材文件仍在，但没有载入。
- 无头回归直接从落雷结算入口验证：一次落雷只消耗一个播放器、使用 `jz_strike`、音高约 1.0、调用音量 -8 dB。

## 已做决定

- 用户明确主诉是音色本身难听且太大声，因此没有复用魔杖音效，而是换成更短、更低频、低噪声、低振幅的专用合成音。

## 下一步

- 无代码项。可人工进游戏试听；若仍偏响，优先继续下调该调用点的 dB，不影响玩法逻辑。

## 阻塞与待确认

- 无头测试不能判断主观音色和响度，实际听感未由我人工试听确认。

## 工作集

- `src/game.gd`
- `assets/sfx/CREDITS.md`
- `tests/smoke.gd`

## 验收对照

1. 通过：旧 `raw_zap` / `thunder` 已从音效池移除，落雷只调用单个 `jz_strike`。
2. 通过：只改音效池与 `_resolve_jz_strike()` 的播放语句；伤害、范围、延迟、雷签、眩晕和特效代码未动，完整回归通过。
3. 通过：`powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1` 全部通过。

## 最近验证

- 2026-12-22：`tools/run_tests.ps1` 退出码 0；i18n 964 条 0 问题，controls/smoke/deep 均 fails=0。首次运行因测试错误地要求音高严格等于基准值失败；放宽为覆盖 `_play_sfx()` 的 ±0.025 随机抖动后重跑通过，未改产品逻辑。
