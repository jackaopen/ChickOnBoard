// =============================================================
// clk_en_gen (group A) - turns the 50 MHz clock into timing pulses
//   pix_en    pulse every 2 clk (25 MHz pixel rate), ignores rst
//   tick_1hz  pulse every second, twice as often while fast = 1
//   blink     0.5 s on / 0.5 s off, ignores fast and rst
// =============================================================
`default_nettype none

module clk_en_gen #(
    parameter SEC = 50_000_000       // clocks per second
) (
    input  wire clk,
    input  wire rst,
    input  wire fast,
    output reg  pix_en   = 1'b0,
    output reg  tick_1hz = 1'b0,
    output reg  blink    = 1'b0
);

    reg  [25:0] sec_cnt   = 26'd0;
    reg  [25:0] blink_cnt = 26'd0;
    wire [25:0] sec_limit = fast ? SEC/2 - 1 : SEC - 1;

    // >= (not ==): when fast turns on, sec_cnt may already be past the new limit
    wire sec_done   = (sec_cnt >= sec_limit);
    wire blink_done = (blink_cnt >= SEC/2 - 1);

    always @(posedge clk) begin
        pix_en   <= ~pix_en;

        tick_1hz <= !rst && sec_done;
        sec_cnt  <= (rst || sec_done) ? 26'd0 : sec_cnt + 26'd1;

        blink_cnt <= blink_done ? 26'd0 : blink_cnt + 26'd1;
        if (blink_done) blink <= ~blink;
    end

endmodule

`default_nettype wire
