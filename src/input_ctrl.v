`default_nettype none

module input_ctrl #(
    parameter DEBOUNCE = 500_000
) (
    input  wire       clk,
    input  wire [1:0] KEY,
    input  wire [9:0] SW,
    output reg        key_sel  = 1'b0,
    output reg        key_ok   = 1'b0,
    output reg        rst      = 1'b0,
    output reg        sleep    = 1'b0,
    output reg        fast     = 1'b0,
    output reg        save_req = 1'b0
);

    reg [2:0] sw_meta = 3'b000;

    always @(posedge clk) begin
        sw_meta            <= {SW[9], SW[8], SW[0]};
        {rst, fast, sleep} <= sw_meta;
    end

    reg [2:0]  meta = 3'b111;
    reg [2:0]  sync = 3'b111;
    reg [2:0]  now  = 3'b111;
    reg [2:0]  old  = 3'b111;
    reg [19:0] cnt [0:2];

    integer i;
    initial for (i = 0; i < 3; i = i + 1) cnt[i] = 20'd0;

    always @(posedge clk) begin
        meta <= {SW[7], ~KEY[1], ~KEY[0]};
        sync <= meta;

        for (i = 0; i < 3; i = i + 1) begin
            if (sync[i] == now[i])
                cnt[i] <= 20'd0;
            else if (cnt[i] >= DEBOUNCE - 1) begin
                cnt[i] <= 20'd0;
                now[i] <= sync[i];
            end else
                cnt[i] <= cnt[i] + 20'd1;
        end

        old <= now;
        {save_req, key_ok, key_sel} <= now & ~old;
    end

endmodule

`default_nettype wire
