---
id: 2026-12-22-roadmap-relics
status: done
updated: 2026-12-22
---

# 当前快照

遗物仍为原有 13 件；只给普通房清场增加 22% 的确定性遗物掉落，解决一层半都遇不到的问题。

## 已验证事实

- `D.TRINKETS` 保持 13 件、原字段与原有效果，`buzzer`、`spotlight`、`playbill` 等既有描述和钩子已恢复原基线。
- `_on_room_cleared()` 只对 `room_loot == "none"` 的普通房按 `hash(run_seed|floor|room)` 掷 22% 掉落；成功后将房间改为 `trinket`，复用原三选一界面。
- 掉落不消耗战斗 RNG，不作用于调音房、特殊房、头目房或起点；彩筹结算不变。
- `tests/relics.gd` 对 5000 个种子验证命中率约 22%，并覆盖成功掉落、三选一入口和调音房不叠加。

## 已做决定

- 采用 roadmap 建议的 20–25% 区间中值 22%，只补普通房来源，不扩展物品规模。

## 下一步

- 无代码项；人工长局试玩可继续观察实际遭遇频率。

## 阻塞与待确认

- 无。

## 工作集

- `src/game.gd`：`TRINKET_DROP_CHANCE`、`_on_room_cleared()`、`_trinket_drop_roll()`
- `tests/relics.gd`、`tools/run_tests.ps1`

## 验收对照

- 通过：保留 13 件与原结构；见 `tests/relics.gd` 的前两项断言。
- 通过：22% 普通房掉落，不叠加已有奖励；见掉落、奖励开关与调音房断言。
- 通过：统一无头回归全部通过。

## 最近验证

- `powershell -NoProfile -ExecutionPolicy Bypass -File tools/run_tests.ps1`：退出码 0；i18n 994 条 0 问题，controls、smoke、relics、special_rooms、deep 全部 fails=0。
