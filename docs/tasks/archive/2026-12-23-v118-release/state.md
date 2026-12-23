---
id: 2026-12-23-v118-release
status: done
updated: 2026-12-23
---

# 当前快照

v1.18 已完成实现、总回归、版本更新、Windows 导出与发布压缩包；等待推送提交到 GitHub。

## 已验证事实

- 红绒大幕：阶段入场技，Boss退场免伤；左右各两钩；四钩全断停止收幕，漏钩合拢受13伤害；二阶段5秒、三阶段3.6秒。
- 包厢合唱团：二阶段两体真实3D演员散射夹击，三阶段四体更小3D声部散射后靠拢并发射3D追踪激光；冷却重复与试招R保留。
- 终场铃：二阶段3D青铜梵钟单砸，三阶段退场五连钟；3D钟舌、落点、冲击环、石屑、尘球与持久3D裂纹；真实命中才眩晕，T可切阶段。
- 深海女伶：二阶段三连3D浪潮，三阶段中心3D纵深螺旋漩涡、3D珊瑚锚点与追踪爆炸；断锚削弱吸力、三锚全断免爆；T可切模式。
- Boss试招主页入口固定阿拍、无敌、可选七名场主；底部R重播，终场铃/女伶T切换阶段。
- 版本：`project.godot` 1.18.0，`export_presets.cfg` FileVersion/ProductVersion 1.18.0.0，README/玩法说明/试招页/游戏内标签同步v1.18。
- Windows产物：`D:\game\release\LAST_ENCORE.exe` 为 v1.18.0.0，`LAST_ENCORE-win64.zip` 与 `HOW_TO_PLAY.txt` 已重建。

## 已做决定

- 采用多个子代理分别负责合唱团、终场铃、女伶设计/逻辑/3D表现；主代理负责红幕、3D补强、终端集成、回归和发布。
- 终场铃与女伶试招共用阶段切换，R重播当前模式；红幕与合唱团按阶段或血量决定形态。

## 下一步

1. 推送到 GitHub origin/main。

## 阻塞与待确认

- 无。

## 工作集

- `src/game.gd`、`src/diorama.gd`、`src/ui.gd`、`src/i18n_en.gd`、`tests/`、版本与说明文件

## 验收对照

- 全部验证通过，待推送。

## 最近验证

- `tools/run_tests.ps1 -Quick`：全部通过（i18n 1115条，含 choir split 35项、bell temple slam 34项、diva current 25项及全部既有回归）。
- `tests/deep_smoke.gd`：通过。
- 非无头截图：合唱二/四体、靠拢与3D激光；3D铜钟与五连钟/裂地；3D浪墙、纵深漩涡与珊瑚锚点。
- 导出：Godot `--export-release` 成功；EXE为1.18.0.0，headless启动退出0；ZIP 49,252,484字节。
