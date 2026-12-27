`default_nettype none

module pixel_renderer(
    input wire clk,
    input wire pix_en,
    input wire blink,
    input wire sleep,
    input wire [9:0] pixel_x, 
    input wire [9:0] pixel_y, 
    input wire video_on, 
    input wire hsync, 
    input wire vsync,
    input wire [1:0] state,
    input wire [3:0] hunger,
    input wire [3:0] happy,
    input wire has_poop,
    input wire bad_care,
    input wire happy_anim,
    input wire [1:0] menu_idx,
    input wire [11:0] color,
    output wire [3:0] sprite_id,
    output wire [3:0] row,
    output wire [3:0] col,
    output reg [3:0] VGA_R,
    output reg [3:0] VGA_G,
    output reg [3:0] VGA_B,
    output reg VGA_HS,
    output reg VGA_VS
);


wire in_pet = (pixel_x >= 256) && (pixel_x < 384) &&
              (pixel_y >= 214) && (pixel_y < 342);  
wire [9:0] pet_dx = pixel_x - 10'd256;
wire [9:0] pet_dy = pixel_y - 10'd214;
wire [3:0] pet_col = pet_dx[6:3];   // 等於 pet_dx >> 3
wire [3:0] pet_row = pet_dy[6:3];

wire in_poop = (pixel_x >= 446) && (pixel_x < 510) &&
              (pixel_y >= 282) && (pixel_y < 346);  
wire [9:0] poop_dx = pixel_x - 10'd446;   
wire [9:0] poop_dy = pixel_y - 10'd282;   
wire [3:0] poop_col = poop_dx[5:2];   // 等於 poop_dx >> 2
wire [3:0] poop_row = poop_dy[5:2];

wire in_exclamation = (pixel_x >= 446) && (pixel_x < 510) &&
              (pixel_y >= 186) && (pixel_y < 250);  
wire [9:0] exclamation_dx = pixel_x - 10'd446;   
wire [9:0] exclamation_dy = pixel_y - 10'd186;   
wire [3:0] exclamation_col = exclamation_dx[5:2];   // 等於 exclamation_dx >> 2
wire [3:0] exclamation_row = exclamation_dy[5:2];

wire in_hunger = (pixel_x >= 32) && (pixel_x < 64) &&
              (pixel_y >= 2) && (pixel_y < 34);  
wire [9:0] hunger_dx = pixel_x - 10'd32;  
wire [9:0] hunger_dy = pixel_y - 10'd2;   
wire [3:0] hunger_col = hunger_dx[4:1];   // 等於 hunger_dx >> 1
wire [3:0] hunger_row = hunger_dy[4:1];

wire in_happy = (pixel_x >= 368) && (pixel_x < 400) &&
              (pixel_y >= 2) && (pixel_y < 34);  
wire [9:0] happy_dx = pixel_x - 10'd368; 
wire [9:0] happy_dy = pixel_y - 10'd2;   
wire [3:0] happy_col = happy_dx[4:1];   // 等於 happy_dx >> 1
wire [3:0] happy_row = happy_dy[4:1];

wire in_feed = (pixel_x >= 108) && (pixel_x < 140) &&
              (pixel_y >= 424) && (pixel_y < 456);  
wire [9:0] feed_dx = pixel_x - 10'd108; 
wire [9:0] feed_dy = pixel_y - 10'd424;   
wire [3:0] feed_col = feed_dx[4:1];   // 等於 feed_dx >> 1
wire [3:0] feed_row = feed_dy[4:1];

wire in_play = (pixel_x >= 304) && (pixel_x < 336) &&
              (pixel_y >= 424) && (pixel_y < 456);  
wire [9:0] play_dx = pixel_x - 10'd304; 
wire [9:0] play_dy = pixel_y - 10'd424;   
wire [3:0] play_col = play_dx[4:1];   // 等於 play_dx >> 1
wire [3:0] play_row = play_dy[4:1];

wire in_clean = (pixel_x >= 500) && (pixel_x < 532) &&
              (pixel_y >= 424) && (pixel_y < 456);  
wire [9:0] clean_dx = pixel_x - 10'd500; 
wire [9:0] clean_dy = pixel_y - 10'd424;   
wire [3:0] clean_col = clean_dx[4:1];   // 等於 clean_dx >> 1
wire [3:0] clean_row = clean_dy[4:1];


assign col = in_pet  ? pet_col  :
             in_poop ? poop_col :
             in_exclamation ?  exclamation_col :
             in_hunger ? hunger_col :
             in_happy ? happy_col :
             in_feed ? feed_col :
             in_play ? play_col :
             in_clean ? clean_col : 4'd0;
assign row = in_pet  ? pet_row  :
             in_poop ? poop_row :
             in_exclamation ?  exclamation_row :
             in_hunger ? hunger_row :
             in_happy ? happy_row :
             in_feed ? feed_row :
             in_play ? play_row :
             in_clean ? clean_row : 4'd0;

wire [3:0] pet_id =
    (state == 2'd0) ? (blink ? 4'd0 : 4'd1) :
    (state == 2'd1) ? (happy_anim ? 4'd3 : 4'd2) :
    (state == 2'd2) ? (bad_care ? (happy_anim ? 4'd7 : 4'd6)
                                : (happy_anim ? 4'd5 : 4'd4))
                    : 4'd8;

assign sprite_id = in_pet           ? pet_id :
                   in_poop          ? 4'd9   :
                   in_exclamation   ? 4'd10  :
                   in_feed   ? 4'd11  :
                   in_play   ? 4'd12  :
                   in_clean  ? 4'd13  :
                   in_hunger    ? 4'd14  :
                   in_happy     ? 4'd15  :
                               4'd0;

wire show_sprite = in_pet
                || (in_poop && has_poop)
                || (in_exclamation && has_poop && blink)
                || in_feed || in_play || in_clean
                || in_hunger || in_happy;

wire use_rom = show_sprite && (color != 12'hF0F);   

wire in_hunger_bar = (pixel_x >= 32)  && (pixel_x < 272) &&
                     (pixel_y >= 36)  && (pixel_y < 58);
wire in_happy_bar  = (pixel_x >= 368) && (pixel_x < 608) &&
                     (pixel_y >= 36)  && (pixel_y < 58);

// hunger / happy bar 
wire [9:0] bar_dx  = in_happy_bar ? pixel_x - 10'd368 : pixel_x - 10'd32;
wire [9:0] bar_dy  = pixel_y - 10'd36;
wire [3:0] bar_val = in_happy_bar ? happy : hunger;

wire [3:0] bar_index = bar_dx[7:0] / 24;   // 第幾格 (0–9)
wire [4:0] cell_x    = bar_dx[7:0] % 24;   // 格內位置 0–23

wire in_cell    = (in_hunger_bar || in_happy_bar) && (cell_x < 20);  // 20–23 是空隙
wire cell_inner = (cell_x >= 2) && (cell_x < 18) &&
                  (bar_dy >= 2) && (bar_dy < 20);                    // 扣掉 2 像素外框
wire bar_on     = (bar_index < bar_val);                 // 數值是幾就亮幾格
wire bar_low    = (bar_val <= 2) && (state != 2'd0);     // 蛋不警告

wire [11:0] bar_color = !cell_inner ? 12'h345 :             // 外框
                        !bar_on     ? 12'h112 :             // 沒亮的格子
                        !bar_low    ? 12'h2D4 :             // 綠
                        blink       ? 12'hF22 : 12'h511;    // 紅色閃爍

wire in_menu_y = (pixel_y >= 416) && (pixel_y < 464);
wire in_box0 = in_menu_y && (pixel_x >= 38)  && (pixel_x < 210);
wire in_box1 = in_menu_y && (pixel_x >= 234) && (pixel_x < 406);
wire in_box2 = in_menu_y && (pixel_x >= 430) && (pixel_x < 602);
wire in_box  = in_box0 || in_box1 || in_box2;

wire [9:0] box_dx = in_box0 ? pixel_x - 10'd38  :
                    in_box1 ? pixel_x - 10'd234 :
                              pixel_x - 10'd430;
wire box_inner = (box_dx >= 4) && (box_dx < 168) &&
                 (pixel_y >= 420) && (pixel_y < 460);    // 扣掉 4 像素邊框
wire box_sel   = (in_box0 && menu_idx == 2'd0) ||
                 (in_box1 && menu_idx == 2'd1) ||
                 (in_box2 && menu_idx == 2'd2);

wire [11:0] box_color = box_inner ? (box_sel ? 12'h247 : 12'h112)
                                  : (box_sel ? 12'hFD2 : 12'h456);  // 選到的是黃框

wire [11:0] bg_color =
    in_cell         ? bar_color :
    in_box          ? box_color :
    (pixel_y < 78)  ? 12'h124 :   // 上方深藍
    (pixel_y < 80)  ? 12'h358 :   // 分隔線
    (pixel_y < 336) ? 12'hBEF :   // 天空
    (pixel_y < 342) ? 12'h383 :   // 草地邊緣
    (pixel_y < 400) ? 12'h5B5 :   // 草地
    (pixel_y < 402) ? 12'h358 :   // 分隔線
                      12'h123 ;   // 下方選單底色

wire [11:0] rgb = !video_on ? 12'h000 :            // 看不到的區域 blaaaack :D
                  use_rom   ? color   : bg_color;

always @(posedge clk) begin
    if (pix_en) begin
        VGA_HS <= hsync;
        VGA_VS <= vsync;
        VGA_R  <= sleep ? rgb[11:8] >> 1 : rgb[11:8];   // sleeeeep tiiimeeee
        VGA_G  <= sleep ? rgb[7:4]  >> 1 : rgb[7:4];
        VGA_B  <= sleep ? rgb[3:0]  >> 1 : rgb[3:0];
    end
end

endmodule

`default_nettype wire
