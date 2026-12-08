# ChickOnBoard 架構與分工

DE10-Lite 電子雞，純 Verilog。玩法見 [readme.md](readme.md)，畫面參考 [demo.html](assets/game_demo/demo.html)。
模組切分、訊號名稱與數值為建議稿，W1 全組定案。★ = 延伸功能，核心完成後才做。

## 1. 分工總覽

```
KEY/SW ─▶ A 輸入與時間 ─▶ B 遊戲規則 ─▶ C 畫面 ─▶ VGA
                            └─▶ A 七段顯示、存檔★
          D 檢查 A、B、C，合併成完整系統
```

| 組別 | 人員 | 目標 | 第 1 人 | 第 2 人 |
|---|---|---|---|---|
| **A 底層與 I/O** | 待填 ×2 | 提供乾淨的按鍵與時間訊號 | `clk_en_gen`、`input_ctrl` | `hex_display`、`ufm_save`★ |
| **B 遊戲邏輯** | 待填 ×2 | 決定寵物的狀態與數值 | `pet_fsm`、`menu_ctrl` | `pet_stats` |
| **C VGA 顯示** | 待填 ×2 | 把狀態畫到螢幕上 | `vga_timing`、`pixel_renderer` | `sprite_rom`、圖檔 |
| **D 整合與驗證** | 待填 ×2 | 檢查並合併所有模組 | 頂層、Quartus、上板 | 複查、系統測試、資源比較 |

**每個人都要測自己的模組：** A、B、C 交出模組時，要附上通過的 `tb_<模組>.v`；D 負責複查和系統測試，不代寫。

## 2. 各組模組

每組有兩張表：**模組**（輸入、怎麼運作）和**輸出**（格式、意思、誰讀）。輸入的意思，查產生它的那一組。
所有模組都有 `clk`（50 MHz），表中省略。

| 格式 | 怎麼解讀二進位 |
|---|---|
| **脈衝** | 平常 `0`，事件發生時只有 1 個 `clk` 為 `1` |
| **開關** | 持續維持，`1` = 是 / 開，`0` = 否 / 關 |
| **數字** | 無號二進位，由右到左是 1、2、4、8…；`0101` = 4 + 1 = 5 |
| **代號** | 每個值代表一個項目，不是大小，要查表 |

**如何共享資料：** 每個暫存器只有一個模組能寫，其他模組用線（`wire`）直接讀。想改別人的暫存器，就送脈衝請對方改。

### A 底層與 I/O

| 模組 | Input | 怎麼運作 |
|---|---|---|
| `clk_en_gen` | `rst`, `fast`★ | 用計數器除頻：`tick_1hz` 數 50,000,000 個 `clk`，`fast` 時數 25,000,000。用 `>=` 比較，切換速度時才不會數過頭。`rst` 只清 `tick_1hz` 的計數 |
| `input_ctrl` | `KEY`, `SW` | 先過 2 級暫存器同步；`KEY` 再去彈跳（穩定 10 ms，即 500,000 個 `clk`），最後偵測按下的瞬間 |
| `hex_display` | `age` | 只顯示年齡：`age` 轉成十進位，靠右、前面補 0，例如 `000040` |
| `ufm_save`★ | `save_req`, `state`, `age`, `bad_care`, `hunger`, `happy`, `has_poop` | 用 Quartus 的 **On-Chip Flash IP** 讀寫 Flash。上電讀一次，開頭是 `A5` 才還原。存檔：鎖住當下數值 → 解除保護 → 抹除 → 寫入 → 上鎖；忙碌時忽略 `save_req` |

| 輸出（初始值皆 0） | 格式 | 意思 | 誰讀 |
|---|---|---|---|
| `pix_en` | 1-bit 脈衝 | 每 2 個 `clk` 一次，前進一個像素 | C `vga_timing`、`pixel_renderer` |
| `tick_1hz` | 1-bit 脈衝 | 每秒一次，遊戲時間；`fast` 時快 2 倍 | B `pet_fsm`、`pet_stats` |
| `blink` | 1-bit 開關 | 亮 0.5 秒、暗 0.5 秒，不受 `fast` 影響 | C `pixel_renderer` |
| `key_sel` / `key_ok` | 各 1-bit 脈衝 | 按一下 `KEY0` / `KEY1` 出一次：切換 / 確認 | B `menu_ctrl` |
| `rst` | 1-bit 開關 | `SW[9]`，重置回蛋；**不接 C**，螢幕才不會斷訊 | A `clk_en_gen`、B 全部 |
| `sleep`★ | 1-bit 開關 | `SW[0]`，睡覺 | B 全部、C `pixel_renderer` |
| `fast`★ | 1-bit 開關 | `SW[8]`，加速 | A `clk_en_gen` |
| `save_req`★ | 1-bit 脈衝 | `SW[7]` 由 `0` 變 `1` 時出一次；開機時已經是 `1` 不算，要先撥回 `0` | A `ufm_save` |
| `load_valid`★ | 1-bit 脈衝 | 讀到有效存檔，此時 `load_*` 可用 | B `pet_fsm`、`pet_stats` |
| `load_state`, `load_age`, `load_bad_care`★ | 同 B 組原訊號 | 還原值，由 B 自己寫入 | B `pet_fsm` |
| `load_hunger`, `load_happy`, `load_poop`★ | 同 B 組原訊號 | 還原值，由 B 自己寫入 | B `pet_stats` |
| `ufm_busy`★ | 1-bit 開關 | 存檔中，不可斷電 | `LEDR[0]` |
| `HEX0`–`HEX5` | 各 8-bit，`0` = 亮 | `[7]` 小數點，`[6:0]` 為 gfedcba；`1100_0000` 顯示「0」 | 板子（初始全 `1`，不亮） |

**時間脈衝怎麼產生和使用：** 每個 `posedge clk` 計數加 1，數滿就出一個脈衝並歸零；使用的模組也在 `posedge clk` 檢查它。

```verilog
// clk_en_gen.v：產生（A）
reg  [25:0] cnt = 26'd0;
wire [25:0] limit = fast ? SEC/2 - 1 : SEC - 1;   // parameter SEC = 50_000_000
always @(posedge clk) begin
    tick_1hz <= !rst && (cnt >= limit);           // 數滿時只有 1 個 clk 為 1
    cnt      <= (rst || cnt >= limit) ? 26'd0 : cnt + 26'd1;
    pix_en   <= ~pix_en;                          // 每 2 個 clk 一次，不受 rst 影響
end

// 其他模組：使用（以 pet_fsm 的年齡為例，簡化）
always @(posedge clk)
    if (tick_1hz) age <= age + 12'd1;             // 不可寫 always @(posedge tick_1hz)
```

```verilog
// input_ctrl.v：按下的瞬間，key_ok 只有 1 個 clk 為 1
output reg key_ok = 1'b0;
always @(posedge clk) key_ok <= key1_now & ~key1_old;   // 去彈跳後，按下 = 1
```

**完成標準：** 核心模組的 `tb_` 都通過（有做存檔★再加 `ufm_save`）；按一下只有一個脈衝；七段顯示正確；★斷電後可還原。

### B 遊戲邏輯

| 模組 | Input | 怎麼運作 |
|---|---|---|
| `pet_fsm` | `rst`, `tick_1hz`, `sleep`★, `hunger`, `happy`, `load_*`★ | 每個 `tick_1hz` 年齡 +1，睡覺或死亡時暫停。`age` 滿 10 → 幼年，滿 40 → 成年；幼年或成年時任一數值為 0 → 死亡，只能靠 `rst` 離開 |
| `pet_stats` | `rst`, `tick_1hz`, `sleep`★, `state`, `act_*`, `load_*`★ | 只在幼年、成年且沒睡覺時扣：飽食每 3 秒、快樂每 4 秒扣 1，有髒污改扣 2，扣到 0 為止。沒髒污時，每秒約 1/8 機率出現：LFSR 每個 `clk` 更新，`tick_1hz` 時看結果；種子不可為 0，也不受 `rst` 重置 |
| `menu_ctrl` | `rst`, `key_sel`, `key_ok`, `state`, `sleep`★ | `key_sel` 依序切換 Feed → Play → Clean → Feed；`key_ok` 送出對應的 `act_*`，蛋、死亡、睡覺時不送 |

（`load_*` 含 `load_valid`）

| 輸出 | 格式 | 初始值 | 意思 | 誰讀 |
|---|---|---|---|---|
| `state` | 2-bit 代號 | 0 | `00` 蛋、`01` 幼年、`10` 成年、`11` 死亡 | B `pet_stats`、`menu_ctrl`；C；A `ufm_save`★ |
| `age` | 12-bit 數字，0–4095 | 0 | 存活秒數，到 4095 停住；`0000_0010_1000` = 40 | A `hex_display`、`ufm_save`★ |
| `bad_care`★ | 1-bit 開關 | 0 | 幼年期任一數值曾 ≤ 2 就鎖定為 `1`，成年變叛逆版 | C；A `ufm_save` |
| `hunger` / `happy` | 各 4-bit 數字，0–10 | 8 | 飽食 / 快樂，`1010` = 10（滿）；不可出現 11–15 | B `pet_fsm`；C；A `ufm_save`★ |
| `has_poop` | 1-bit 開關 | 0 | `1` = 有髒污 | C；A `ufm_save`★ |
| `menu_idx` | 2-bit 代號 | 0 | `00` Feed、`01` Play、`10` Clean；`11` 不使用 | C |
| `act_feed` / `act_play` / `act_clean` | 各 1-bit 脈衝 | 0 | 飽食補到 10 / 快樂補到 10 / 清除髒污 | B `pet_stats` |
| `happy_anim`★ | 1-bit 開關 | 0 | `Play` 後維持 `1` 約 1 秒，不受 `fast` 影響 | C |

（C 都是指 `pixel_renderer`）

**餵食的資料流：** `key_ok`（第 0 個 `clk`）→ `act_feed`（第 1 個）→ `hunger = 10`（第 2 個）→ C 下次掃描時畫出來。

```verilog
// pet_stats.v：只有這裡能寫 hunger
output reg [3:0] hunger = 4'd8;
always @(posedge clk) begin
    if (rst)             hunger <= 4'd8;
    else if (load_valid) hunger <= load_hunger;
    else if (act_feed)   hunger <= 4'd10;
    else if (hunger_dec) hunger <= (hunger > drain) ? hunger - drain : 4'd0;
end   // hunger_dec（該扣了）、drain[3:0]（扣 1 或 2）是內部訊號，不共享
```

**完成標準：** 三個模組的 `tb_` 都通過；成長與死亡正確；數值不超出 0–10；重置回蛋。

### C VGA 顯示

**單向讀取：** C 只讀取 B 的狀態來畫圖，不會改變遊戲；B 也不控制畫面。

| 模組 | Input | 怎麼運作 |
|---|---|---|
| `vga_timing` | `pix_en` | 每個 `pix_en` 前進一點，每行 800 點、每頁 525 行。`hsync` 在 x = 656–751 為 `0`，`vsync` 在 y = 490–491 為 `0` |
| `sprite_rom` | `sprite_id`, `row`, `col` | M9K ROM，位址 `{sprite_id, row, col}`，共 4096 格 × 12-bit，給位址後晚 1 個 `clk` 輸出 |
| `pixel_renderer` | `pix_en`, `blink`, `sleep`★, `vga_timing` 全部輸出, `color`, B 的 `state`, `hunger`, `happy`, `has_poop`, `menu_idx`, `bad_care`★, `happy_anim`★ | 依座標判斷在哪一區，選出顏色；圖片透明處畫背景；睡覺時 RGB 各 `>> 1` 變暗。RGB 與 `VGA_HS/VS` 都在 `if (pix_en)` 時一起存入暫存器，才會對齊 |

| 輸出（只有 C 自己和螢幕使用） | 格式 | 意思 |
|---|---|---|
| `pixel_x` / `pixel_y` | 各 10-bit 數字，0–799 / 0–524 | 掃描座標，左上角為 (0,0)；看得到的只有 0–639 / 0–479 |
| `video_on` | 1-bit 開關 | `1` = 可視範圍；`0` 時 RGB 必須為 0 |
| `hsync` / `vsync` | 各 1-bit，`0` = 有效 | 換行 / 換頁訊號 |
| `sprite_id` | 4-bit 代號，0–15 | `0` `1` 蛋（依 `blink` 輪流，看起來會晃動）、`2` 幼年、`3` 幼年開心、`4` 乖、`5` 乖開心、`6` 叛逆、`7` 叛逆開心、`8` 墓碑、`9` 髒污、`10` 驚嘆號、`11` 餵食、`12` 玩耍、`13` 清理、`14` 飽食、`15` 快樂 |
| `row` / `col` | 各 4-bit 數字，0–15 | 圖內的列 / 行；和 `sprite_id` 都用 `assign`，**不可用 `reg`**，否則圖會偏一個像素 |
| `color` | 12-bit，`[11:8]` 紅、`[7:4]` 綠、`[3:0]` 藍 | `1111_0000_0000` = 紅，`12'hF0F` = 透明 |
| `VGA_R` / `VGA_G` / `VGA_B` | 各 4-bit 數字，0–15 | 亮度，15 最亮 |
| `VGA_HS` / `VGA_VS` | 各 1-bit，`0` = 有效 | `hsync` / `vsync` 延遲後輸出，與 RGB 對齊 |

| 畫面元素 | 左上角 (x, y) | 大小與規則 |
|---|---|---|
| 飽食 / 快樂條 | (32, 36) / (368, 36) | 各 10 格，每格 20×22，間隔 24；≤ 2 轉紅並閃爍 |
| 寵物 | (256, 214) | 放大 8 倍成 128×128，圖內座標 = 相對座標 `>> 3` |
| 髒污 / 驚嘆號 | (446, 282) / (446, 186) | 放大 4 倍成 64×64（`>> 2`）；驚嘆號閃爍 |
| 飽食 / 快樂圖示 | (32, 2) / (368, 2) | 放大 2 倍成 32×32（`>> 1`），在長條上方 |
| 選單 Feed / Play / Clean | x = 38 / 234 / 430，y = 416 | 各 172×48，選到的加亮邊框 |
| 選單圖示 | x = 108 / 304 / 500，y = 424 | 放大 2 倍成 32×32，在方框中央 |

選單和長條用圖示，不另外做文字。圖片之間不可重疊，因為 ROM 一次只能查一張圖。
16 張圖案都可取自 demo 的 `SPRITES`，由 C 組第 2 人依編號轉成 `sprites.hex`。

```verilog
// pixel_renderer.v：hunger 是 input，只能讀
input wire [3:0] hunger;
wire bar_on = in_hunger_bar && (bar_index < hunger);   // 飽食幾格就亮幾格
```

**完成標準：** 三個模組的 `tb_` 都通過；畫面不偏移、去背正確、警示會閃。

### D 整合與驗證

**收到：** A、B、C 的 `.v` 與通過的 `tb_<模組>.v`、C 的圖庫檔。
**交出：** 頂層 `ChickOnBoard.v`、`tb_top.v`、`.sof`（測試用，斷電消失）、`.pof`（展示用，斷電保留）、資源與時序報告。

**1. 檢查：** 介面與本文件一致，重跑各組的 `tb_` 並補邊界情況。沒附 `tb_` 或沒通過就退回原組，不合併。

**2. 合併：** 通過一個接一個，不要等全部完成。

| 順序 | 接上 | 應該看到 |
|---|---|---|
| 1 | `clk_en_gen`、`input_ctrl` | 用 LED 確認按鍵和時間。脈衝只有 20 ns 看不到，要讓 LED 每收到一次就反轉 |
| 2 | C 三個模組，B 的訊號先用 `assign` 給固定值 | 寵物、狀態條、選單 |
| 3 | B 三個模組、`hex_display` | **核心可玩** |
| 4 | 延伸功能★，`ufm_save` 最後 | 存檔、睡覺、加速等 |

每一步：接線 → 刪掉對應的暫時 `assign` → 新檔案加進 `.qsf` → 編譯，看警告和 slack → 跑 `tb_top` → 上板。

```verilog
// ChickOnBoard.v：wire 已宣告好，D 只負責接線
pet_stats      u_stats  (.clk(CLOCK_50), .hunger(hunger));  // 寫（其他腳位省略）
pixel_renderer u_render (.clk(CLOCK_50), .hunger(hunger));  // 讀（其他腳位省略）
```

**3. 上板：** 下表全過才併入 `main`。接線錯由 D 修，模組錯退回原組。

| 操作 | 預期結果 |
|---|---|
| 上電後不按重置 | 從蛋開始，飽食與快樂為 8 |
| 連按、長按 `KEY0` | 每按一次只切換一格 |
| 持續照顧 40 秒 | 蛋 → 幼年 → 成年，七段顯示正確秒數 |
| 不照顧 | 閃紅警示，數值歸零後死亡 |
| `Feed` / `Play` / `Clean` | 補滿飽食 / 補滿快樂 / 清除髒污 |
| 任何時候撥 `SW[9]` | 回到蛋，螢幕不斷訊 |
| ★ 撥 `SW[0]` | 遊戲暫停，畫面變暗 |
| ★ 存檔後 `SW[7]` 不撥回，斷電重開，再撥 `SW[9]` | 先還原進度且不會重新存檔，重置後回到蛋 |
| Quartus 編譯 | 無錯誤，Setup / Hold slack ≥ 0；接上 `sprite_rom` 後 M9K 為 6 個，不是 0 |

**完成標準：** 上表全過；`main` 隨時可編譯上板。

## 3. Testbench

在電腦上自動測試模組的 Verilog，不會燒進板子。輸入可以假裝，所以各組不必等別人完成。

| 種類 | 檔案 | 誰寫 | 測什麼 |
|---|---|---|---|
| **單元測試** | `sim/tb_<模組>.v` | **寫該模組的人**；D 複查、補邊界情況 | 單一模組 |
| **系統測試** | `sim/tb_top.v` | D | 全部接起來，從 `KEY` / `SW` 到 `HEX` / VGA |

| 組別 | 假裝給的輸入 | 正常情況 | 邊界情況 |
|---|---|---|---|
| A | 會彈跳的 `KEY` | 按一下只有一個脈衝 | 長按不重複；太短的雜訊不算；★開機時 `SW[7]` 為 `1` 不存檔 |
| B | `tick_1hz`、`key_ok` | 第 10、40 秒成長 | 數值 1 扣 2 停在 0；餵食與扣數值同時發生時補滿 |
| C | 固定的 `hunger = 5` 等 | 狀態條亮 5 格、每行 800 點 | 數值 0 和 10；可視範圍外 RGB 為 0 |

**寫法：** 接上待測模組 → 產生 `clk` → 給輸入 → 用 `!==` 比對答案 → 印出 `ALL PASS` 或 `FAIL`。

- 在 `negedge clk` 改輸入、看輸出，避開模組更新的 `posedge`
- 預期答案照本文件的規則寫，不要照自己的程式碼推
- 時間設成 `parameter`，模擬時改小，不必等 5000 萬個 `clk`：`SEC`（`clk_en_gen`、`menu_ctrl`）、`DEBOUNCE`（`input_ctrl`）
- `tb_top` 從頂層改：`ChickOnBoard #(.SEC(1000), .DEBOUNCE(5)) dut ( ... );`，D 接線時要把參數傳給各模組

## 4. 時序分析

Testbench 檢查**功能對不對**，時序分析檢查**電路夠不夠快**：訊號要在一個 `clk`（20 ns）內，從一個暫存器走到下一個。由 Quartus 自動計算，標準寫在 `quartus/ChickOnBoard.sdc`。

| 看什麼 | 意思 | 通過 |
|---|---|---|
| **Setup slack** | 訊號會不會太慢到達 | ≥ 0 |
| **Hold slack** | 訊號會不會太快改變 | ≥ 0 |

- **怎麼看：** 完整編譯 → Compilation Report → Timing Analyzer → 每個 Model 的 Setup / Hold Summary
- **誰做：** D 每合併一步就看一次；負數就依報告的路徑，退回該模組的組別
- **怎麼修：** 把太長的計算切成兩段，中間加一個暫存器；結果會晚 1 個 `clk`，相關訊號要一起延遲
- **特別注意：** `pixel_renderer`（判斷多）、用到 `/` 或 `%` 的地方（如 `hex_display`）

## 5. 共用規則

- 只用 `posedge clk`；`tick_1hz`、`pix_en` 寫在 `if` 裡，不可當 clock
- 內部訊號 `1` = 有效（`hsync` / `vsync` 除外）；`KEY`、`HEX` 的反相由 A 組處理
- 跨組共享的輸出用 `output reg`（C 組的 `sprite_id`、`row`、`col` 例外），只在一個 `always @(posedge clk)` 裡以 `<=` 寫入
- 初始值寫兩處：宣告時（上電用）與 `rst` 時，沒接 `rst` 的模組只寫宣告；漏了宣告，`hunger` 上電為 0，蛋一孵化就死亡
- 優先順序：`rst` > `load_valid` > 玩家動作 > 數值遞減
- `rst` 不接 C 組和 `ufm_save`：`SW[9]` 撥著時螢幕要繼續掃描；存檔模組若被重置，會又讀回存檔
- IP（Quartus 現成模組）只有 `ufm_save`★ 需要，其他模組都自己寫；`sprite_rom` 用 `$readmemh` 載入圖檔，不用 ROM IP，也不用 PLL
- 延伸功能未完成前，相關輸入先接 `0`
- 每個檔案開頭加 `` `default_nettype none ``（漏宣告會報錯），結尾改回 `wire`
- 存檔格式共 32-bit：`[31:24]` 固定 `A5`、`[23:12]` `age`、`[11]` `bad_care`、`[10]` `has_poop`、`[9:6]` `happy`、`[5:2]` `hunger`、`[1:0]` `state`
  例：`32'hA5028222` = 40 秒、乖寶寶、無髒污、快樂 8、飽食 8、成年
- 一個模組一個檔案，放 `src/`，測試放 `sim/`；改介面前先改本文件和頂層的 `wire`

## 6. 時程

| 週次 | A | B | C | D |
|---|---|---|---|---|
| **W1** 12/08–12/15 | 時脈、按鍵 | 規則定案 | VGA 測試畫面 | 頂層骨架 |
| **W2** 12/16–12/22 | 七段顯示＋自測 | 三個模組＋自測 | 圖庫與畫面＋自測 | 複查、`tb_top`、模擬畫面匯出 |
| **W3** 12/23–12/29 | 存檔★ | 雙結局★ | 動畫、調暗★ | **核心上板可玩** |
| **W4** 12/30–展示 | 修正 | 修正 | 圖庫壓縮★ | 資源比較、報告 |

存檔若來不及就捨棄，不影響核心。

## 7. W1 待決定

- **人員：** 填入第 1 節
- **遊戲數值：** 初始 8、扣減速度、髒污機率是否照第 2 節
- **睡覺：** 年齡是否也暫停（本文件採用暫停）
