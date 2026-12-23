# 音效素材来源与授权

游戏中的战斗、机关与界面音效大多来自 Kenney（www.kenney.nl）的 CC0 素材。
CC0 1.0 Universal：可商用、可修改、无需署名；这里仍保留来源便于维护。

## 使用的素材包

| 素材包 | 来源页面 | 本项目内使用的文件 |
| --- | --- | --- |
| Interface Sounds | https://kenney.nl/assets/interface-sounds | `sfx_click_*`, `sfx_tick_*`, `sfx_drop_*`, `sfx_confirm_*`, `sfx_glass_*`, `sfx_bong.wav`, `sfx_error_*` |
| Impact Sounds | https://kenney.nl/assets/impact-sounds | `sfx_punch_*`, `sfx_heavy_*`, `sfx_soft_*`, `sfx_bell_*` |
| RPG Audio | https://kenney.nl/assets/rpg-audio | `sfx_swing_*`, `sfx_thread_*`, `sfx_cloth_*`, `sfx_hat_*` |
| Digital Audio | https://kenney.nl/assets/digital-audio | `sfx_power_*`, `sfx_jump_*`, `sfx_zap_*`, `sfx_thunder_*`, `sfx_boss_*`, `sfx_low_tone.ogg` |

文件为便于阅读重命名，内容未修改。原始 CC0 授权文本见同目录 `LICENSE-interface.txt`、`LICENSE-impact.txt`、`LICENSE-rpg.txt`、`LICENSE-digital.txt`。

## 游戏内映射

| 游戏事件 | 实际播放的素材组 |
| --- | --- |
| 菜单 / 卡牌点击 | Interface clicks（4 个变体） |
| 攻击命中、受击 | Impact medium / heavy punches（5 / 3 个变体） |
| 鼓波、音波 | Impact soft heavy（5 个变体） |
| 挥击、飞牌 | RPG knife draw / belt / cloth（5 / 2 个变体） |
| 白线的针、丝线 | RPG knife slice（2 个变体） |
| 彩幕、碎布 | RPG cloth（4 个变体） |
| 闪步、电光 | Digital phase jump / zap（3 / 2 个变体） |
| 雷云、雷击 | Digital space trash + power up（3 / 4 个变体） |
| 倒计时、警报 | Interface error + Digital low down |
| 钟声 / 小头目 / 场主 | Impact bell heavy（5 个变体）+ Digital low tones |
| 掉落、击败 | Interface drop（4 个变体） |
| 通关、结算确认 | Interface confirmation（3 个变体） |
| 礼花、护盾偏折 | Interface glass（5 个变体） |

`game.gd::_build_sfx()` 在启动时 `load()` 上表文件并建立音效池；`_play_sfx()` 每类从多个真实录制变体轮换/抽取，并在非界面音效上叠加轻微音高差异，避免同一声音连播时听感重复。惊蛰 v1.14 的「引雷魔杖」不再使用礼帽旧音效：`wand_fire`（逐渐升高的发光蓄能声）与 `wand_zap`（干裂的命中放电声）由 `game.gd` 在启动时用波形合成，不来自第三方素材。旧 `sfx_hat_*` 文件留在素材目录中但不再载入。落雷另用 `game.gd` 合成的 `jz_strike`：两道低频、短衰减、低噪声的轻扫落声交替播放，每道命中只响一次，第三道不再叠加 `thunder` 收尾；`sfx_zap_*` 与 `sfx_thunder_*` 文件仍留在素材目录中，但不再载入。18 个 `AudioStreamPlayer` 全部发送到 `SFX` 总线，设置页的「音效 / 音乐」控制真实生效。

## 原创配乐

配乐不是第三方素材，也不在上面的 CC0 音效包中：

| 文件 | 时长 | 循环播放场景 | 编制 |
| --- | --- | --- | --- |
| `assets/music/menu_nocturne.wav` | 34.286 秒 | 标题、设置、后台排练厅、结局 | 84 BPM、3/4、D 小调；八音盒旋律、竖琴拨弦与弦乐铺底 |
| `assets/music/run_caper.wav` | 30.968 秒 | 普通战斗、清场奖励 | 124 BPM、4/4；跳跃拨弦低音、木管般主旋律、轻刷与小鼓 |
| `assets/music/boss_last_encore.wav` | 27.826 秒 | 小头目与场主房 | 138 BPM、4/4；D 小调管风琴托卡塔、铜管与定音鼓 |

三首曲子均由 `tools/make_bgm.py` 从零合成（Python + NumPy 生成，再写入 44.1 kHz / 16-bit 单声道 PCM WAV）；音符、和弦与编排均为本项目原创，没有外部采样，没有版权限制。`game.gd::_build_bgm()` 载入后使用 `AudioStreamWAV.LOOP_FORWARD` 首尾无缝循环；`_sync_bgm()` 按游戏状态和当前房间类型切换曲目。配乐播放器输出到同一个 `SFX` 总线。
