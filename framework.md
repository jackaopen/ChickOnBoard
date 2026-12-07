# ChickOnBoard 架構與分工

DE10-Lite 電子雞，純 Verilog，無 CPU、無 Framebuffer。
玩法細節見 [readme.md](readme.md)，畫面與行為參考 [assets/demo.html](assets/demo.html)。

> 分組、功能與時程來自提案書；**模組切分、訊號名稱與組內分配為建議稿，W1 由全組定案**。

## 1. 系統架構

```
KEY / SW ─▶ [A 底層與 I/O] ──tick、按鍵脈衝──▶ [B 遊戲邏輯] ──狀態、數值、選單──▶ [C VGA 顯示] ─▶ VGA
                  ▲                                │
                  └──────── 狀態、年齡、存檔資料 ────┘
                  └─▶ HEX、LEDR[0]

[D 整合與驗證]：頂層串接、Testbench、時序與資源分析
```

## 2. 分工總覽

| 組別 | 人員 | 目標 | 負責模組 |
|---|---|---|---|
| **A 底層與 I/O** | 待填 ×2 | 提供穩定的時間與按鍵訊號，驅動七段顯示器，斷電存檔 | `clk_en_gen`、`input_ctrl`、`hex_display`、`ufm_save`★ |
| **B 遊戲邏輯** | 待填 ×2 | 完成成長、數值、髒污、選單的遊戲規則 | `pet_fsm`、`pet_stats`、`menu_ctrl` |
| **C VGA 顯示** | 待填 ×2 | 把遊戲狀態即時畫成 640×480 畫面 | `vga_timing`、`sprite_rom`、`pixel_renderer` |
| **D 整合與驗證** | 待填 ×2 | 檢查 A、B、C 的所有模組，合併成可上板的完整系統 | `ChickOnBoard`（頂層）、`tb_*` |

★ = 延伸功能，核心完成後才做。

## 3. 各組模組與 I/O

- 所有模組都有 `clk`（50 MHz），表中省略；未標位寬者為 1-bit
- **脈衝** = 只維持 1 個 `clk` 的 `1`；**準位** = 持續維持的值
- 「來源 / 去向」寫的是要跟哪個模組對接

### A 底層與 I/O 組

**在做什麼：** 把板子上不穩定的按鍵、開關變成乾淨訊號，並提供全系統的時間基準。其他組都依賴 A，所以 `clk_en_gen` 和 `input_ctrl` 要最先完成。

#### `clk_en_gen`：時間基準

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst` | `input_ctrl` | 計數器歸零 |
| In | `fast`★ | `input_ctrl` | `1` 時 `tick_1hz` 加速 8 倍，方便 Demo |
| Out | `pix_en` | `vga_timing`, `pixel_renderer` | 每 2 個 `clk` 出現一次，等於 25 MHz 像素速度 |
| Out | `tick_1hz` | `pet_fsm`, `pet_stats` | 每秒一個脈衝，遊戲時間以它為準 |
| Out | `blink` | `pixel_renderer` | 1 Hz 方波（亮 0.5 秒、暗 0.5 秒），警示閃爍用，不受 `fast` 影響 |

#### `input_ctrl`：按鍵與開關

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `KEY[1:0]` | 板子 | 按下為 `0`，有彈跳，需同步與去彈跳（約 10–20 ms） |
| In | `SW[9:0]` | 板子 | 往上為 `1`，需同步 |
| Out | `key_sel` | `menu_ctrl` | `KEY0` 按一下 = 一個脈衝，切換選單 |
| Out | `key_ok` | `menu_ctrl` | `KEY1` 按一下 = 一個脈衝，執行動作 |
| Out | `rst` | 除 `input_ctrl`、`hex_display`、`sprite_rom`、`ufm_save` 外的模組 | `SW[9]` 準位，`1` = 重置回蛋 |
| Out | `sleep`★ | B 組全部, `pixel_renderer` | `SW[0]` 準位，`1` = 睡覺 |
| Out | `fast`★ | `clk_en_gen` | `SW[8]` 準位，`1` = 加速 |
| Out | `save_req`★ | `ufm_save` | `SW[7]` 由 `0` 變 `1` 時出一個脈衝 |
| Out | `hex_mode` | `hex_display` | `SW[1]` 準位，`0` = 年齡、`1` = 狀態字樣 |

#### `hex_display`：七段顯示器

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `state[1:0]`, `bad_care` | `pet_fsm` | 決定顯示 `EGG` / `BABY` / `GOOD` / `BAD` / `DEAD` |
| In | `age[11:0]` | `pet_fsm` | 二進位秒數，需轉成十進位再顯示 |
| In | `hex_mode` | `input_ctrl` | 選擇顯示內容 |
| Out | `HEX0`–`HEX5[7:0]` | 板子 | `0` = 亮，`[7]` 為小數點；`HEX0` 在最右邊 |

#### `ufm_save`★：斷電存檔

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `save_req` | `input_ctrl` | 收到後鎖住當下數值並開始存檔；忙碌時忽略 |
| In | `state`, `age`, `bad_care`, `hunger`, `happy`, `has_poop` | B 組 | 要存的資料，打包成第 4 節的 32-bit 格式 |
| Out | `load_valid` | `pet_fsm`, `pet_stats` | 上電讀到有效存檔（開頭為 `8'hA5`）時出一個脈衝；無存檔則不出 |
| Out | `load_state[1:0]`, `load_age[11:0]`, `load_bad_care` | `pet_fsm` | 還原值，`load_valid` 為 `1` 時有效 |
| Out | `load_hunger[3:0]`, `load_happy[3:0]`, `load_poop` | `pet_stats` | 同上 |
| Out | `ufm_busy` | `LEDR[0]` | 存檔中亮燈，此時不可斷電 |

- **建議分配：** A1 `clk_en_gen` + `input_ctrl`；A2 `hex_display` + `ufm_save`
- **完成標準：** 按一下只出一個脈衝；七段顯示正確；★斷電重開可還原進度

### B 遊戲邏輯組

**在做什麼：** 決定寵物「現在是什麼狀態」。B 只處理數字與規則，不碰畫面和按鍵細節。

#### `pet_fsm`：生命週期

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst` | `input_ctrl` | 回到 `EGG`，年齡歸零 |
| In | `tick_1hz` | `clk_en_gen` | 每次脈衝年齡 +1 |
| In | `sleep`★ | `input_ctrl` | `1` 時年齡暫停 |
| In | `hunger[3:0]`, `happy[3:0]` | `pet_stats` | 任一為 `0` → `DEAD`；幼年期任一 ≤ 2 → 鎖定 `bad_care`★ |
| In | `load_valid`, `load_state`, `load_age`, `load_bad_care`★ | `ufm_save` | 還原存檔 |
| Out | `state[1:0]` | 多數模組 | 目前階段，編碼見第 4 節 |
| Out | `age[11:0]` | `hex_display`, `ufm_save` | 存活秒數，到 4095 停住；滿 10 進幼年、滿 40 進成年 |
| Out | `bad_care`★ | `hex_display`, `pixel_renderer`, `ufm_save` | `0` = 乖寶寶、`1` = 叛逆版 |

#### `pet_stats`：數值與髒污

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst` | `input_ctrl` | 數值回初始值，清除髒污 |
| In | `tick_1hz` | `clk_en_gen` | 數值遞減與髒污判定的時間基準 |
| In | `sleep`★ | `input_ctrl` | `1` 時不遞減、不產生髒污 |
| In | `state[1:0]` | `pet_fsm` | 只有 `BABY` 和 `ADULT` 會遞減 |
| In | `act_feed`, `act_play`, `act_clean` | `menu_ctrl` | 飽食補到 10、快樂補到 10、清除髒污；與遞減同時發生時以動作優先 |
| In | `load_valid`, `load_hunger`, `load_happy`, `load_poop`★ | `ufm_save` | 還原存檔 |
| Out | `hunger[3:0]`, `happy[3:0]` | `pet_fsm`, `pixel_renderer`, `ufm_save` | 0–10，**越高越好**（`hunger` 是飽食度）；減到 0 為止，不可溢位 |
| Out | `has_poop` | `pixel_renderer`, `ufm_save` | `1` = 有髒污，數值掉兩倍快 |

#### `menu_ctrl`：選單與動作

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst` | `input_ctrl` | 選單回到 `Feed` |
| In | `key_sel` | `input_ctrl` | 每個脈衝切到下一項，`Clean` 後回到 `Feed` |
| In | `key_ok` | `input_ctrl` | 執行目前選到的動作 |
| In | `state[1:0]`, `sleep`★ | `pet_fsm`, `input_ctrl` | `EGG`、`DEAD` 或睡覺時不執行動作 |
| Out | `menu_idx[1:0]` | `pixel_renderer` | 目前選到第幾項（0–2） |
| Out | `act_feed`, `act_play`, `act_clean` | `pet_stats` | 執行動作的脈衝，一次只會有一個 |
| Out | `happy_anim`★ | `pixel_renderer` | `Play` 後維持 `1` 約 1 秒，不受加速影響 |

- **建議分配：** B1 `pet_fsm` + `menu_ctrl`；B2 `pet_stats`（含 LFSR）
- **完成標準：** 蛋 10 秒 → 幼年 30 秒 → 成年；任一數值歸零即死亡；數值不超出 0–10；重置回蛋

### C VGA 顯示組

**在做什麼：** 螢幕由左到右、由上到下逐點掃描，C 要在每一點即時算出該顯示的顏色。C 只讀取遊戲狀態，不會改變它。

#### `vga_timing`：掃描時序

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst` | `input_ctrl` | 掃描位置歸零 |
| In | `pix_en` | `clk_en_gen` | 每次前進一個像素 |
| Out | `pixel_x[9:0]`, `pixel_y[9:0]` | `pixel_renderer` | 目前座標，左上角為 (0,0)；可視範圍 0–639、0–479 |
| Out | `video_on` | `pixel_renderer` | `1` = 在可視範圍內；為 `0` 時 RGB 必須輸出 0 |
| Out | `hsync`, `vsync` | `pixel_renderer` | 換行、換頁同步訊號，低態有效 |

#### `sprite_rom`：圖庫

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `sprite_id[3:0]` | `pixel_renderer` | 選哪張圖，編號見下方 |
| In | `row[3:0]`, `col[3:0]` | `pixel_renderer` | 圖內第幾列、第幾行（0–15） |
| Out | `color[11:0]` | `pixel_renderer` | `{R,G,B}` 各 4-bit，`12'hF0F` = 透明；**晚 1 個 `clk` 才輸出** |

圖片編號（圖案可取自 demo）：`0–1` 蛋（兩格）、`2` 幼年、`3` 幼年開心、`4` 乖寶寶、`5` 乖寶寶開心、`6` 叛逆、`7` 叛逆開心、`8` 墓碑、`9` 髒污、`10` 驚嘆號

#### `pixel_renderer`：畫面合成

| 方向 | 訊號 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | `rst`, `pix_en` | A 組 | 重置；輸出更新時機 |
| In | `pixel_x`, `pixel_y`, `video_on`, `hsync`, `vsync` | `vga_timing` | 判斷目前在哪一區、要畫什麼 |
| In | `color[11:0]` | `sprite_rom` | 圖片顏色，透明時改畫背景 |
| In | `state`, `bad_care`★, `happy_anim`★ | B 組 | 決定用哪張寵物圖 |
| In | `hunger`, `happy` | `pet_stats` | 狀態條長度（0–10 格），≤ 2 時轉紅閃爍 |
| In | `has_poop` | `pet_stats` | `1` 時畫髒污與閃爍的驚嘆號 |
| In | `menu_idx` | `menu_ctrl` | 選到的方框加亮邊 |
| In | `blink` | `clk_en_gen` | 控制閃爍與蛋的晃動 |
| In | `sleep`★ | `input_ctrl` | `1` 時 RGB 各右移 1 位，畫面變暗 |
| Out | `sprite_id`, `row`, `col` | `sprite_rom` | 要查的圖與位置；寵物放大 8 倍 = 相對座標 `>> 3` |
| Out | `VGA_R[3:0]`, `VGA_G[3:0]`, `VGA_B[3:0]` | 板子 | 最終顏色 |
| Out | `VGA_HS`, `VGA_VS` | 板子 | `hsync`、`vsync` 延遲後輸出，與 RGB 對齊 |

- **畫面分區：** `y 0–79` 狀態條｜`y 80–399` 寵物舞台｜`y 400–479` 選單
- **建議分配：** C1 `vga_timing` + `pixel_renderer`；C2 `sprite_rom`、圖檔與調色盤壓縮
- **完成標準：** 畫面穩定不偏移、去背正確、低數值閃紅

### D 整合與驗證組

**在做什麼：** 檢查 A、B、C 交出的每個模組，再合併成一個能上板的完整系統。D 是進入 `main` 前的最後關卡，**沒通過檢查的模組不合併**。

#### 收到什麼、交出什麼

| 方向 | 項目 | 來源 / 去向 | 說明 |
|---|---|---|---|
| In | RTL 模組 `.v` | A、B、C | 介面需與本文件一致，且能單獨編譯 |
| In | 自測結果 | A、B、C | 交付前先自行模擬，附波形或簡短說明 |
| In | 圖庫初始化檔 | C | `sprite_rom` 使用的 `.mif` 或 `.hex` |
| Out | `ChickOnBoard.v` | 全組 | 頂層，只做串接，不寫遊戲邏輯 |
| Out | `tb_<模組>`、`tb_top` | 全組 | 自動比對，直接印出 PASS / FAIL |
| Out | `tb_vga_ppm` 與 `.ppm` 圖檔 | C 組為主 | 擷取一幀畫面，免上板預覽 |
| Out | 問題回報 | 該模組負責組 | 附重現方式；**由原組修正，D 重新檢查** |
| Out | `.sof` / `.pof` | 全組 | `.sof` 供測試（斷電消失）；`.pof` 供展示與存檔測試 |
| Out | Fitter 與 Timing 報告 | 期末報告 | LE、M9K 用量，圖庫壓縮前後比較 |

#### 工作流程

1. **檢查介面：** 訊號名稱、位寬、方向、脈衝或準位是否與本文件一致
2. **單元測試：** 用 `tb_<模組>` 測正常與邊界情況
3. **依序合併：** 每加一步就重新編譯與測試，出錯才知道是哪一步造成的
   1. `clk_en_gen` + `input_ctrl`：按鍵與時間正常
   2. 加入 C 組，遊戲訊號先給固定值：畫面正常
   3. 加入 B 組與 `hex_display`：**核心可玩**
   4. 逐一加入延伸功能★，`ufm_save` 最後
4. **系統測試與上板：** 跑 `tb_top`，再照下表實機檢查
5. **合併到 `main`：** 全部通過才合併，並保留可用的版本

#### 系統檢查表

| 檢查對象 | 操作 | 預期結果 |
|---|---|---|
| A | 快速連按、長按 `KEY0` | 每按一次只切換一格 |
| A + B | 等 10 秒、再等 30 秒（期間持續照顧） | 蛋 → 幼年 → 成年，七段顯示同步 |
| B | 不照顧寵物 | 數值降到 0 後死亡，不會溢位變成 15 |
| B | 有髒污時不清理，再執行 `Clean` | 數值掉兩倍快，清理後恢復 |
| B + C | 執行 `Feed`、`Play` | 對應狀態條補滿 |
| B + C | 數值降到 2 以下 | 狀態條轉紅並閃爍 |
| C | 觀察各階段畫面 | 無偏移、破圖、閃爍雜點 |
| 全部 | 任何狀態下撥 `SW[9]` | 回到蛋，所有數值重置 |
| A + B + C★ | 撥 `SW[0]` | 數值與年齡暫停，畫面變暗 |
| A + B★ | 撥 `SW[7]`，等 `LEDR[0]` 熄滅後斷電重開 | 還原存檔時的進度 |
| A + B★ | 還原後撥 `SW[9]` | 回到蛋，不會又讀回存檔 |
| D | Quartus 編譯 | 無錯誤、無時序違規，警告都看過（尤其位寬不符、訊號未連接、latch） |

- **建議分配：** D1 頂層合併、Quartus、上板檢查；D2 單元與系統測試、PPM 匯出、資源比較
- **完成標準：** 檢查表全過、時序無違規、`main` 隨時可編譯上板、有壓縮前後的 LE / M9K 數據

## 4. 共用規則

- **時脈：** 全系統只用 `CLOCK_50`，慢速動作一律用致能訊號（`pix_en`、`tick_1hz`），不可拿來當 clock
- **極性：** 內部訊號皆高態有效；`KEY` 與 `HEX` 的低態只在 A 組模組內處理
- **狀態編碼：** `EGG=0`、`BABY=1`、`ADULT=2`、`DEAD=3`
- **選單編碼：** `Feed=0`、`Play=1`、`Clean=2`
- **優先順序：** `rst` > `load_valid` > 一般更新
- **存檔格式（32-bit）：** `{8'hA5, age[11:0], bad_care, has_poop, happy[3:0], hunger[3:0], state[1:0]}`
- **`ufm_save` 不接 `rst`：** 否則重置後會重新讀檔，回不到蛋，也可能中斷抹寫
- **延伸功能未完成時：** 輸入先接 `0`（如 `load_valid`、`sleep`、`fast`），核心照常運作
- **協作：** 一個模組一個檔案，放 `src/`，測試放 `sim/`；各組用自己的分支，改介面先更新本文件

## 5. 時程

| 週次 | A | B | C | D |
|---|---|---|---|---|
| **W1** 12/08–12/15 | 時脈、按鍵上板 | 定義規則與介面 | VGA 測試畫面上板 | 頂層骨架、介面定案 |
| **W2** 12/16–12/22 | 七段顯示器 | FSM、數值、選單 | 圖庫與畫面渲染 | 單元測試、PPM 匯出 |
| **W3** 12/23–12/29 | UFM 存檔★ | 雙結局★ | 動畫、睡眠調暗★ | **核心上板可玩（關鍵檢查點）** |
| **W4** 12/30–展示 | 存檔驗收 | 修正與數值調整 | 調色盤壓縮★ | 資源比較、報告 |

**風險備案：** UFM 來不及就捨棄，不影響核心；開發板不夠用時，以 PPM 在電腦上看畫面。

## 6. W1 待決定

| 問題 | 建議 |
|---|---|
| 各組人員 | 提案書尚未指定，需填入第 2 節 |
| 七段顯示如何切換年齡與字樣 | 用 `SW[1]`（demo 已採用，readme 未列） |
| 數值初始值與遞減速度 | 沿用 demo：初始 8，飽食每 3 秒 −1、快樂每 4 秒 −1，有髒污時 −2 |
| 睡眠時年齡是否暫停 | 沿用 demo：暫停 |
| 髒污出現方式 | 用 LFSR，每秒約 1/8 機率（demo 為 1/9，但除以 9 較耗電路） |
| M9K 圖庫初始化 | 目前 `.qsf` 為 `SINGLE COMP IMAGE`，不支援 ROM 初始化；D 組需改為 `SINGLE COMP IMAGE WITH ERAM` 並編譯確認 |
