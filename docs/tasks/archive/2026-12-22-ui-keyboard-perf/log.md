# 工作日志

> 只追加。恢复任务时默认只读最近 40 行；完整历史需要查证时再搜。

## 2026-12-22 17:51 | 建立任务

- 结果：创建 brief、state 和日志。
- 验证：未运行。
- 下一步：确认范围与第一个可验证切片。

## 2026-12-22 17:56 | 完成设置、全键盘、版式、性能与发布

- 结果：设置重做为三页固定列布局并可从暂停页进入；纯键盘覆盖完整流程；中英文角色/技能/HUD 版式修复；性能子代理优化 diorama 阴影与节点复用，主代理加入负载阴影预算；play.cmd、测试脚本与 v1.16 发布包完成。
- 改动位置：src/game.gd、src/ui.gd、src/i18n_en.gd、src/diorama.gd、src/data.gd、play.cmd、tests/、tools/run_tests.ps1、README/docs、D:\game\release。
- 验证：tools/run_tests.ps1 退出 0（964 条译文、controls/smoke/deep 全通过）；_matrix.gd 49 张真实 OpenGL 图完成；_perf.gd 33 敌初测 19.008ms/52.6fps，最终稳态 16.927ms/59.1fps、p95 19.641ms、无 >30ms 尖峰；10 敌稳态 8.929ms/112fps；导出 exe 1.16.0.0 实际启动 Responding=True，ZIP 47,701,936 字节。
- 下一步：无；任务归档。note：工作过程中并发出现的 AGENTS/workflow 文件保持不动并用于记录本任务。

## 2026-12-22 18:02 | 按新工作流补齐长期决定

- 结果：读取新出现的 AGENTS.md / docs/WORKFLOW.md 后，补建并归档任务卡；将存储字段、全键盘导航、响应式版式和性能预算写入 ADR-001，避免后续功能重复踩坑。
- 验证：python tools/workflow.py check 2026-12-22-ui-keyboard-perf 通过（0 提醒）；workflow.py list 显示任务已归档且 status=done。
- 下一步：无。代码交付与发布物验证不受工作流文件影响。

## 2026-12-22 18:05 | 校正截图矩阵计数

- 上条日志的“49 张”是初版矩阵数量；最终脚本另含六位演员的衣橱、升级、属性 36 张，总数为 84 张。state 已改为准确数字，其余验证结论不变。
