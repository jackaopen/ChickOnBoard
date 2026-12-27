`timescale 1ns/1ps
`default_nettype none

// 單獨測 pixel_renderer，不需要 vga_timing、sprite_rom 和 sprites.hex。
// iverilog -g2001 -Wall -o tb.out sim/tb_pixel_renderer.v src/pixel_renderer.v
// vvp tb.out
module tb_pixel_renderer;

    localparam EGG = 2'd0, BABY = 2'd1, ADULT = 2'd2, DEAD = 2'd3;

    // 背景顏色
    localparam TOP = 12'h124, LINE = 12'h358, SKY = 12'hBEF,
               EDGE = 12'h383, GRASS = 12'h5B5, BOTTOM = 12'h123;
    // 長條顏色
    localparam FRAME = 12'h345, EMPTY = 12'h112, GREEN = 12'h2D4,
               RED = 12'hF22, DARK_RED = 12'h511;

    reg clk = 0, pix_en = 0;
    always #10 clk = ~clk;
    always @(posedge clk) pix_en <= ~pix_en;

    reg blink = 1, sleep = 0;
    reg [9:0] pixel_x = 0, pixel_y = 0;
    reg video_on = 1, hsync = 1, vsync = 1;
    reg [1:0] state = BABY, menu_idx = 0;
    reg [3:0] hunger = 10, happy = 10;
    reg has_poop = 1, bad_care = 0, happy_anim = 0;

    wire [3:0] sprite_id, row, col;
    wire [3:0] VGA_R, VGA_G, VGA_B;
    wire VGA_HS, VGA_VS;

    // 假的 ROM：顏色 = 位址，並且和真的一樣晚 1 個 clk
    reg transparent = 0;
    reg [11:0] color = 0;
    always @(posedge clk)
        color <= transparent ? 12'hF0F : {sprite_id, row, col};

    pixel_renderer dut (
        .clk(clk), .pix_en(pix_en), .blink(blink), .sleep(sleep),
        .pixel_x(pixel_x), .pixel_y(pixel_y), .video_on(video_on),
        .hsync(hsync), .vsync(vsync), .state(state),
        .hunger(hunger), .happy(happy), .has_poop(has_poop),
        .bad_care(bad_care), .happy_anim(happy_anim), .menu_idx(menu_idx),
        .color(color), .sprite_id(sprite_id), .row(row), .col(col),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS)
    );

    integer checks = 0, errors = 0;
    integer i, k, n;
    reg blank = 0;              // 1 = 強制 video_on = 0
    reg [13:0] before;
    reg [3:0] expected_id;

    task fail;
        input [8*12-1:0] name;
        input [13:0] expected;
        begin
            errors = errors + 1;
            if (errors <= 20)   // 錯太多時只印前 20 筆
                $display("FAIL %0s: x=%0d y=%0d {HS,VS}=%b%b RGB=%h, expected %b RGB=%h",
                         name, pixel_x, pixel_y, VGA_HS, VGA_VS,
                         {VGA_R, VGA_G, VGA_B}, expected[13:12], expected[11:0]);
        end
    endtask

    // 送一個像素進去，照 P0 -> P1 -> P2 的順序檢查輸出
    task check;
        input [8*12-1:0] name;
        input integer x;
        input integer y;
        input [11:0] expected;
        begin
            @(negedge clk);
            while (!pix_en) @(negedge clk);

            @(posedge clk); #1;                 // P0：換到新的像素
            pixel_x  = x;
            pixel_y  = y;
            video_on = (x < 640) && (y < 480) && !blank;
            hsync    = checks[0];               // 每個像素都不同，才看得出有沒有對齊
            vsync    = checks[1];
            before   = {VGA_HS, VGA_VS, VGA_R, VGA_G, VGA_B};

            @(posedge clk); #1;                 // P1：pix_en = 0，輸出不能變
            if ({VGA_HS, VGA_VS, VGA_R, VGA_G, VGA_B} !== before)
                fail("HOLD", before);

            @(posedge clk); #1;                 // P2：輸出這個像素
            if ({VGA_HS, VGA_VS, VGA_R, VGA_G, VGA_B} !== {hsync, vsync, expected})
                fail(name, {hsync, vsync, expected});
            checks = checks + 1;
        end
    endtask

    // 掃過整張圖，再看上下左右各多一個像素的地方
    task check_sprite;
        input [8*12-1:0] name;
        input integer x0;
        input integer y0;
        input integer scale;
        input [3:0] id;
        input [11:0] bg;                        // 上、左、右的背景
        input [11:0] bg_below;                  // 下方的背景
        integer dx, dy, size;
        reg [3:0] r, c;
        begin
            size = 16 * scale;
            for (dy = 0; dy < size; dy = dy + 1)
                for (dx = 0; dx < size; dx = dx + 1) begin
                    r = dy / scale;
                    c = dx / scale;
                    // id=15, row=0, col=15 的位址剛好是 F0F，會被當成透明
                    check(name, x0 + dx, y0 + dy,
                          ({id, r, c} == 12'hF0F) ? bg : {id, r, c});
                end
            check(name, x0 - 1,    y0,        bg);
            check(name, x0 + size, y0,        bg);
            check(name, x0,        y0 - 1,    bg);
            check(name, x0,        y0 + size, bg_below);
        end
    endtask

    // 檢查一條長條的 10 格
    task check_bar;
        input [8*12-1:0] name;
        input integer x0;
        input integer value;
        input [11:0] lit;
        integer g, gx;
        begin
            for (g = 0; g < 10; g = g + 1) begin
                gx = x0 + g * 24;
                check(name, gx,      36, FRAME);                    // 外框左上角
                check(name, gx + 19, 57, FRAME);                    // 外框右下角
                check(name, gx + 1,  45, FRAME);
                check(name, gx + 18, 45, FRAME);
                check(name, gx + 2,  38, (g < value) ? lit : EMPTY); // 內部左上角
                check(name, gx + 17, 55, (g < value) ? lit : EMPTY); // 內部右下角
                check(name, gx + 20, 45, TOP);                      // 空隙
                check(name, gx + 23, 45, TOP);
                check(name, gx,      35, TOP);
                check(name, gx,      58, TOP);
            end
            check(name, x0 - 1, 45, TOP);
        end
    endtask

    initial begin
        // A. 圖片的位置、放大、row / col、sprite_id
        menu_idx = 3;                           // 都不選，三個框內部同色
        check_sprite("A pet",    256, 214, 8, 4'd2,  SKY,   GRASS);
        check_sprite("A poop",   446, 282, 4, 4'd9,  SKY,   GRASS);
        check_sprite("A bang",   446, 186, 4, 4'd10, SKY,   SKY);
        check_sprite("A feed",   108, 424, 2, 4'd11, EMPTY, EMPTY);
        check_sprite("A play",   304, 424, 2, 4'd12, EMPTY, EMPTY);
        check_sprite("A clean",  500, 424, 2, 4'd13, EMPTY, EMPTY);
        check_sprite("A hunger", 32,  2,   2, 4'd14, TOP,   TOP);
        check_sprite("A happy",  368, 2,   2, 4'd15, TOP,   TOP);

        // B. 寵物在每種狀態用哪張圖（32 種組合全試）
        for (i = 0; i < 32; i = i + 1) begin
            {state, bad_care, happy_anim, blink} = i;
            case (state)
                EGG:     expected_id = blink ? 4'd0 : 4'd1;
                BABY:    expected_id = happy_anim ? 4'd3 : 4'd2;
                ADULT:   expected_id = 4'd4 + (bad_care ? 4'd2 : 4'd0)
                                            + (happy_anim ? 4'd1 : 4'd0);
                default: expected_id = 4'd8;
            endcase
            check("B pet_id", 300, 230, {expected_id, 4'd2, 4'd5});
        end
        state = BABY; bad_care = 0; happy_anim = 0; blink = 1;

        // C. 髒污只看 has_poop；驚嘆號還要 blink
        for (i = 0; i < 4; i = i + 1) begin
            {has_poop, blink} = i;
            check("C poop", 450, 290, has_poop            ? 12'h921 : SKY);
            check("C bang", 450, 194, (has_poop && blink) ? 12'hA21 : SKY);
        end
        has_poop = 1; blink = 1;

        // D. 去背：ROM 給 F0F 時要露出後面的背景
        transparent = 1;
        check("D clear", 300, 230, SKY);
        check("D clear", 300, 338, EDGE);
        check("D clear", 110, 430, EMPTY);
        check("D clear", 40,  10,  TOP);
        transparent = 0;

        // E. 長條：0–10 每個數值都試，兩條給不同的值，避免接反
        for (k = 0; k < 2; k = k + 1) begin
            blink = k;
            for (n = 0; n <= 10; n = n + 1) begin
                hunger = n;
                happy  = 10 - n;
                check_bar("E hunger", 32,  n,
                          (n > 2)      ? GREEN : blink ? RED : DARK_RED);
                check_bar("E happy",  368, 10 - n,
                          (10 - n > 2) ? GREEN : blink ? RED : DARK_RED);
            end
        end
        state = EGG; hunger = 2; happy = 1;     // 蛋不警告
        check_bar("E egg", 32,  2, GREEN);
        check_bar("E egg", 368, 1, GREEN);
        state = BABY; hunger = 10; happy = 10; blink = 1;

        // F. 選單框：選到的才是黃框
        for (n = 0; n < 4; n = n + 1) begin
            menu_idx = n;
            for (k = 0; k < 3; k = k + 1) begin
                i = 38 + k * 196;
                check("F border", i,       416, (k == n) ? 12'hFD2 : 12'h456);
                check("F border", i + 171, 463, (k == n) ? 12'hFD2 : 12'h456);
                check("F border", i + 3,   440, (k == n) ? 12'hFD2 : 12'h456);
                check("F border", i + 168, 440, (k == n) ? 12'hFD2 : 12'h456);
                check("F inside", i + 4,   420, (k == n) ? 12'h247 : EMPTY);
                check("F inside", i + 167, 459, (k == n) ? 12'h247 : EMPTY);
                check("F outside", i - 1,   440, BOTTOM);
                check("F outside", i + 172, 440, BOTTOM);
                check("F outside", i,       415, BOTTOM);
                check("F outside", i,       464, BOTTOM);
            end
        end

        // G. 背景每一段的頭尾
        check("G bg", 0,   0,   TOP);
        check("G bg", 639, 77,  TOP);
        check("G bg", 0,   78,  LINE);
        check("G bg", 639, 79,  LINE);
        check("G bg", 0,   80,  SKY);
        check("G bg", 639, 335, SKY);
        check("G bg", 0,   336, EDGE);
        check("G bg", 639, 341, EDGE);
        check("G bg", 0,   342, GRASS);
        check("G bg", 639, 399, GRASS);
        check("G bg", 0,   400, LINE);
        check("G bg", 639, 401, LINE);
        check("G bg", 0,   402, BOTTOM);
        check("G bg", 639, 479, BOTTOM);

        // H. 不可視區域要全黑
        check("H blank", 640, 0,   12'h000);
        check("H blank", 799, 300, 12'h000);
        check("H blank", 0,   480, 12'h000);
        check("H blank", 799, 524, 12'h000);
        blank = 1;                              // 就算在圖片上也要黑
        check("H blank", 300, 230, 12'h000);
        blank = 0;

        // I. 睡覺：RGB 各自減半，圖片和背景都要
        sleep = 1;
        check("I sleep", 300, 230, 12'h112);    // 225 -> 112
        check("I sleep", 0,   100, 12'h577);    // BEF -> 577
        check("I sleep", 0,   350, 12'h252);    // 5B5 -> 252
        sleep = 0;

        $display("%0d pixels checked", checks);
        if (errors == 0) $display("ALL PASS");
        else             $display("FAIL: %0d errors", errors);
        $finish;
    end

endmodule

`default_nettype wire
