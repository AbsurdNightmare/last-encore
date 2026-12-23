# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## 2026-12-22 22:16 | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。

## 2026-12-22 23:20 | 熔岩 shader 调研与玩法修正

- 外部资料：检索到 GitHub 公开项目 `gamedevboi/Bubbly-Lava-shader` 的 `lava_bubbly.shader`，其核心是用 value noise → 多层 FBM → 用噪声扭曲坐标并向 `TIME` 方向漂移，再按阈值形成熔体、暗壳与气泡；同时核对 Godot 官方 spatial shader 文档中的 `unshaded`、`TIME`、`EMISSION` 与 per-instance uniform 说明。
- 采用方案：新建 `src/lava_tile.gdshader`，在 world-space 上做双域扭曲 FBM 流动、漂移冷却结壳、热缝与短生命周期气泡；一个场共享一个 ShaderMaterial，每块砖只保留一个替代原地砖的 slab，不增加透明叠层或粒子系统。
- 玩法：`LAVA_TICK_DAMAGE` 从 5 降为 3；中间列与中间行四条通路全部禁止熔岩，门口边格本来也不参与生成，因此不会占入口或封死走廊。
- 验证（已做）：`tests/molten_opera.gd` 通过，含 7×7 尺寸、中央通路十字、3 点双跳伤害、ShaderMaterial/TIME/FBM 断言。真实 OpenGL 截图确认熔流、结壳与气泡；无 UI 遮挡的同一砖块间隔 0.9 秒像素差为 37.2%。
- 子代理：`boss_ultimate_ideas` 已交付七个大 Boss 构思并写入 `ultimate_concepts.md`，未改代码；`stats_panel_en_layout` 正在检查英文属性面板。

## 2026-12-23 00:05 | 3D 熔岩与七套专属大招落地

- 用户追加要求：熔岩不要像2D贴图；Boss构思不再停留文档，直接实现；全程不用廉价引导线；流畅度优先。
- 熔岩：shader 改为受光材质并用高度梯度扰动真实法线；地形网格跳过被替换的原砖，让熔面下沉到连续冷却结壳倒角中。真实截图确认立体边缘、受光与熔流；间隔像素运动仍可测。
- 大招：`game.gd` 新增统一 `_start_boss_ultimate/_update_boss_ultimate/_finish_boss_ultimate` 框架与七种独立机制；`diorama.gd` 增加最多16格的临时熔金砖池，熔炉大招不改持久 `room_lava`。所有视觉均为填充面/流体带/圆盘/实体弹丸，没有引导线。
- UI子代理：修正英文属性面板左侧溢出与武器名宽度，覆盖六角色、页签页脚与全部后台遗物；无重叠截图已验证。
- 验证：`tools/run_tests.ps1` 全绿（1059条翻译 + 新增 `boss_ultimates.gd` + 英文属性布局回归 + deep smoke）；真实 OpenGL 42敌360帧 69.8 FPS / 14.33 ms；查看熔岩3D、七套大招、英文属性截图。
