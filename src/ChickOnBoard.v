// =============================================================
// ChickOnBoard - top level (empty template)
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

    // ---- TODO (group D): instantiate modules here ----
    // Pass the parameters down, e.g. clk_en_gen #(.SEC(SEC)) u_clk ( ... );

    // Safe defaults until real logic is added.
    // Delete the matching assign when a module drives that output.
    assign LEDR  = 10'b0;

    assign HEX0  = 8'hFF;        // all segments off
    assign HEX1  = 8'hFF;
    assign HEX2  = 8'hFF;
    assign HEX3  = 8'hFF;
    assign HEX4  = 8'hFF;
    assign HEX5  = 8'hFF;

    assign VGA_R  = 4'h0;
    assign VGA_G  = 4'h0;
    assign VGA_B  = 4'h0;
    assign VGA_HS = 1'b1;
    assign VGA_VS = 1'b1;

endmodule

`default_nettype wire            // restore default for IP files
