`timescale 1ns/1ps
`default_nettype none

module tb_hex_display;
    reg         clk = 1'b0;
    reg  [11:0] age = 12'd0;
    wire [7:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;
    integer     errors = 0, k;

    hex_display dut (.clk(clk), .age(age), .HEX0(HEX0), .HEX1(HEX1),
                     .HEX2(HEX2), .HEX3(HEX3), .HEX4(HEX4), .HEX5(HEX5));

    always #10 clk = ~clk;

    reg [6:0] lit [0:9];
    initial begin
        lit[0] = 7'h3F; lit[1] = 7'h06; lit[2] = 7'h5B; lit[3] = 7'h4F;
        lit[4] = 7'h66; lit[5] = 7'h6D; lit[6] = 7'h7D; lit[7] = 7'h07;
        lit[8] = 7'h7F; lit[9] = 7'h6F;
    end

    task check(input [47:0] want);
        if ({HEX5, HEX4, HEX3, HEX2, HEX1, HEX0} !== want) begin
            errors = errors + 1;
            if (errors <= 10)
                $display("FAIL age=%0d: got %h, want %h", age,
                         {HEX5, HEX4, HEX3, HEX2, HEX1, HEX0}, want);
        end
    endtask

    initial begin
        #1 check(48'hFFFF_FFFF_FFFF);
        for (k = 0; k < 4096; k = k + 1) begin
            @(negedge clk) age = k;
            @(negedge clk) check({8'hC0, 8'hC0,
                {1'b1, ~lit[k / 1000]},     {1'b1, ~lit[k / 100 % 10]},
                {1'b1, ~lit[k / 10 % 10]},  {1'b1, ~lit[k % 10]}});
        end
        if (errors == 0) $display("ALL PASS tb_hex_display");
        else             $display("FAIL tb_hex_display: %0d errors", errors);
        $stop;
    end
endmodule

`default_nettype wire
