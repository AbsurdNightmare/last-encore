# 终场铃 · LAST ENCORE

Godot 4.8 制作的俯视 2.5D 肉鸽动作游戏。一次演出从六个独立主题夜中随机抽三夜，六位演员可选；每夜有五名专属小怪和一对头目，模型、战场与攻击特效均为 3D。

![游戏画面](docs/play.png)

## 下载

- [Windows 64 位 v1.13.2 免安装包](https://github.com/AbsurdNightmare/last-encore/releases/latest)
- [全部版本与更新说明](https://github.com/AbsurdNightmare/last-encore/releases)
- [完整玩法说明](docs/PLAY_GUIDE.md)

解压后双击 `LAST_ENCORE.exe`，无需安装 Godot。运行环境：Windows 10/11 64 位、支持 OpenGL 3.3 的显卡。当前未做数字签名，首次运行如出现 SmartScreen 提示，请选择「更多信息 → 仍要运行」。

## 操作

| 操作 | 按键 |
| --- | --- |
| 移动 | WASD / 方向键 |
| 瞄准 | 鼠标 |
| 普通攻击 | 鼠标左键 / J |
| 右键技能 | 鼠标右键 / K |
| 闪步 | 空格 |
| 互动（修整、传送） | E |
| 路线图 | Tab / M |
| 属性面板 | C |
| 暂停 | Esc / P |
| 全屏 | F11 |
| 确认 | Enter / 鼠标点击 |

## 内容

- **六夜轮演**：后台回廊、倒悬观众席、终场钟楼、沉没乐池、千面舞会、月下花台。每次随机抽三夜。
- **六位演员**：阿拍、白线、老箱、惊蛰、绯翎、回刻，各有专属武器、三套右键技能与三条三幕戏路。
- **每夜独立阵容**：五名常规敌人与两名头目，六夜共 30 名小怪、12 名头目。
- **完整流程**：可走动修整的后台、随机连通地图、入场转场进度条、终场通关演出与结算。

## 从源码运行

安装 Godot 4.8，导入 `project.godot` 后按 F5。仓库不附带 Godot 本体。

```text
src/      游戏脚本与数据
assets/   角色、音乐与音效
docs/     截图与完整玩法说明
tools/    配乐生成脚本
```

音效素材来自 Kenney（CC0），来源与许可见 `assets/sfx/CREDITS.md`；配乐由 `tools/make_bgm.py` 生成。
