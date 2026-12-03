// =============================================================
// ChickOnBoard - top level (empty template)
// Board : DE10-Lite (MAX 10 10M50DAF484C7G)
//
// Port usage plan (see readme.md):
//   KEY[0]  menu select     KEY[1]  confirm action
//   SW[0]   sleep (lights off)
//   SW[7]   manual save (UFM)   SW[8] demo speed-up   SW[9] reset
//   HEX5-0  age / status text   LEDR[0] UFM busy
//   VGA     640x480 @ 60 Hz, 12-bit colour
// =============================================================
module ChickOnBoard (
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

    // ---- TODO: instantiate clock divider / FSM / VGA / UFM modules here ----

    // Safe defaults until real logic is added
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
