`default_nettype none

module hex_display (
    input  wire        clk,
    input  wire [11:0] age,
    output reg  [7:0]  HEX0 = 8'hFF,
    output reg  [7:0]  HEX1 = 8'hFF,
    output reg  [7:0]  HEX2 = 8'hFF,
    output reg  [7:0]  HEX3 = 8'hFF,
    output reg  [7:0]  HEX4 = 8'hFF,
    output reg  [7:0]  HEX5 = 8'hFF
);

    reg [15:0] bcd;
    integer i;

    always @* begin
        bcd = 16'd0;
        for (i = 11; i >= 0; i = i - 1) begin
            if (bcd[3:0]   >= 4'd5) bcd[3:0]   = bcd[3:0]   + 4'd3;
            if (bcd[7:4]   >= 4'd5) bcd[7:4]   = bcd[7:4]   + 4'd3;
            if (bcd[11:8]  >= 4'd5) bcd[11:8]  = bcd[11:8]  + 4'd3;
            if (bcd[15:12] >= 4'd5) bcd[15:12] = bcd[15:12] + 4'd3;
            bcd = {bcd[14:0], age[i]};
        end
    end

    function [7:0] seg7(input [3:0] digit);
        case (digit)
            4'd0:    seg7 = 8'b1100_0000;
            4'd1:    seg7 = 8'b1111_1001;
            4'd2:    seg7 = 8'b1010_0100;
            4'd3:    seg7 = 8'b1011_0000;
            4'd4:    seg7 = 8'b1001_1001;
            4'd5:    seg7 = 8'b1001_0010;
            4'd6:    seg7 = 8'b1000_0010;
            4'd7:    seg7 = 8'b1111_1000;
            4'd8:    seg7 = 8'b1000_0000;
            4'd9:    seg7 = 8'b1001_0000;
            default: seg7 = 8'b1111_1111;
        endcase
    endfunction

    always @(posedge clk) begin
        HEX0 <= seg7(bcd[3:0]);
        HEX1 <= seg7(bcd[7:4]);
        HEX2 <= seg7(bcd[11:8]);
        HEX3 <= seg7(bcd[15:12]);
        HEX4 <= seg7(4'd0);
        HEX5 <= seg7(4'd0);
    end

endmodule

`default_nettype wire
