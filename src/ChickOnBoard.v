// =============================================================
// ChickOnBoard - top level
// Board : DE10-Lite (MAX 10 10M50DAF484C7G)
//
// Port usage plan (see readme.md):
//   KEY[0]  menu select     KEY[1]  confirm action
//   SW[0]   sleep (lights off)
//   SW[7]   manual save (UFM)   SW[8] demo speed-up   SW[9] reset
//   HEX5-0  age (seconds)       LEDR[0] UFM busy
//   VGA     640x480 @ 60 Hz, 12-bit colour
// =============================================================
`default_nettype none            // undeclared wire = compile error

module ChickOnBoard #(
    // Board values. tb_top overrides them with small numbers.
    parameter SEC      = 50_000_000,   // clocks per second -> clk_en_gen, menu_ctrl
    parameter DEBOUNCE = 500_000       // 10 ms             -> input_ctrl
) (
    input  wire        CLOCK_50,

    input  wire [1:0]  KEY,      // active low
    input  wire [9:0]  SW,

    output wire [9:0]  LEDR,

    output wire [7:0]  HEX0,     // active low, [7] = DP
    output wire [7:0]  HEX1,
    output wire [7:0]  HEX2,
    output wire [7:0]  HEX3,
    output wire [7:0]  HEX4,
    output wire [7:0]  HEX5,

    output wire [3:0]  VGA_R,
    output wire [3:0]  VGA_G,
    output wire [3:0]  VGA_B,
    output wire        VGA_HS,
    output wire        VGA_VS
);

    // =========================================================
    // Shared wires (names / widths: see framework.md section 2)
    // Each wire is driven by exactly ONE module. (*) = extension
    // =========================================================

    // ---- Group A: clk_en_gen ----
    wire        pix_en;          // pulse, 25 MHz pixel enable
    wire        tick_1hz;        // pulse, game time
    wire        blink;           // 1 Hz square wave

    // ---- Group A: input_ctrl ----
    wire        key_sel;         // pulse, KEY[0]
    wire        key_ok;          // pulse, KEY[1]
    wire        rst;             // SW[9], active high
    wire        sleep;           // SW[0] (*)
    wire        fast;            // SW[8] (*)
    wire        save_req;        // pulse, SW[7] rising edge (*)

    // ---- Group A: ufm_save (*) ----
    // Until ufm_save exists, connect 0 to the load_* inputs of group B.
    wire        load_valid;      // pulse, load_* are valid
    wire [1:0]  load_state;
    wire [11:0] load_age;
    wire        load_bad_care;
    wire [3:0]  load_hunger;
    wire [3:0]  load_happy;
    wire        load_poop;
    wire        ufm_busy;        // to LEDR[0]

    // ---- Group B: pet_fsm ----
    wire [1:0]  state;           // 0 EGG, 1 BABY, 2 ADULT, 3 DEAD
    wire [11:0] age;             // seconds
    wire        bad_care;        // (*)

    // ---- Group B: pet_stats ----
    wire [3:0]  hunger;          // 0-10, 10 = full
    wire [3:0]  happy;           // 0-10
    wire        has_poop;

    // ---- Group B: menu_ctrl ----
    wire [1:0]  menu_idx;        // 0 Feed, 1 Play, 2 Clean
    wire        act_feed;        // pulse
    wire        act_play;        // pulse
    wire        act_clean;       // pulse
    wire        happy_anim;      // (*)

    // ---- Group C: vga_timing ----
    wire [9:0]  pixel_x;
    wire [9:0]  pixel_y;
    wire        video_on;
    wire        hsync;           // active low
    wire        vsync;           // active low

    // ---- Group C: pixel_renderer <-> sprite_rom ----
    wire [3:0]  sprite_id;
    wire [3:0]  row;
    wire [3:0]  col;
    wire [11:0] color;           // {R,G,B}, 12'hF0F = transparent

    // =========================================================
    // Module instances
    // =========================================================

    // ---- Group A: timing, inputs, 7-segment ----
    clk_en_gen #(.SEC(SEC)) u_clk (
        .clk(CLOCK_50), .rst(rst), .fast(fast),
        .pix_en(pix_en), .tick_1hz(tick_1hz), .blink(blink)
    );

    input_ctrl #(.DEBOUNCE(DEBOUNCE)) u_input (
        .clk(CLOCK_50), .KEY(KEY), .SW(SW),
        .key_sel(key_sel), .key_ok(key_ok), .rst(rst),
        .sleep(sleep), .fast(fast), .save_req(save_req)
    );

    hex_display u_hex (
        .clk(CLOCK_50), .age(age),
        .HEX0(HEX0), .HEX1(HEX1), .HEX2(HEX2),
        .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5)
    );

    // ---- Group B: game rules ----
    menu_ctrl #(.SEC(SEC)) u_menu (
        .clk(CLOCK_50), .rst(rst), .key_sel(key_sel), .key_ok(key_ok),
        .state(state), .sleep(sleep), .menu_idx(menu_idx),
        .act_feed(act_feed), .act_play(act_play), .act_clean(act_clean),
        .happy_anim(happy_anim)
    );

    pet_stats u_stats (
        .clk(CLOCK_50), .rst(rst), .tick_1hz(tick_1hz), .sleep(sleep),
        .state(state),
        .act_feed(act_feed), .act_play(act_play), .act_clean(act_clean),
        .load_valid(load_valid), .load_hunger(load_hunger),
        .load_happy(load_happy), .load_poop(load_poop),
        .hunger(hunger), .happy(happy), .has_poop(has_poop)
    );

    pet_fsm u_fsm (
        .clk(CLOCK_50), .rst(rst), .tick_1hz(tick_1hz), .sleep(sleep),
        .hunger(hunger), .happy(happy),
        .load_valid(load_valid), .load_state(load_state),
        .load_age(load_age), .load_bad_care(load_bad_care),
        .state(state), .age(age), .bad_care(bad_care)
    );

    // ---- Group C: picture. No rst, so the screen keeps scanning ----
    vga_timing u_vga (
        .clk(CLOCK_50), .pix_en(pix_en),
        .pixel_x(pixel_x), .pixel_y(pixel_y),
        .video_on(video_on), .hsync(hsync), .vsync(vsync)
    );

    sprite_rom u_rom (
        .clk(CLOCK_50), .sprite_id(sprite_id),
        .row(row), .col(col), .color(color)
    );

    pixel_renderer u_render (
        .clk(CLOCK_50), .pix_en(pix_en), .blink(blink), .sleep(sleep),
        .pixel_x(pixel_x), .pixel_y(pixel_y), .video_on(video_on),
        .hsync(hsync), .vsync(vsync),
        .state(state), .hunger(hunger), .happy(happy),
        .has_poop(has_poop), .bad_care(bad_care),
        .happy_anim(happy_anim), .menu_idx(menu_idx),
        .color(color), .sprite_id(sprite_id), .row(row), .col(col),
        .VGA_R(VGA_R), .VGA_G(VGA_G), .VGA_B(VGA_B),
        .VGA_HS(VGA_HS), .VGA_VS(VGA_VS)
    );

    // ---- Stand-ins for ufm_save (*): delete when it is connected ----
    assign load_valid    = 1'b0;
    assign load_state    = 2'd0;
    assign load_age      = 12'd0;
    assign load_bad_care = 1'b0;
    assign load_hunger   = 4'd0;
    assign load_happy    = 4'd0;
    assign load_poop     = 1'b0;
    assign ufm_busy      = 1'b0;

    assign LEDR = {9'b0, ufm_busy};

endmodule

`default_nettype wire            // restore default for IP files
