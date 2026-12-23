`timescale 1ns/1ps
`default_nettype none

module tb_sprite_rom;

    reg clk;
    reg [3:0] sprite_id;
    reg [3:0] row;
    reg [3:0] col;
    wire [11:0] color;

    reg [11:0] expected [0:4095];
    integer i;
    integer errors;

        sprite_rom dut (
        .clk(clk),
        .sprite_id(sprite_id),
        .row(row),
        .col(col),
        .color(color)
    );

initial clk = 0;
always #10 clk = ~clk;

initial begin
    $readmemh("assets/sprites.hex", expected);
    
    errors = 0;

    for (i = 0; i < 4096; i = i + 1) begin
        sprite_id = i[11:8];
        row = i[7:4];
        col = i[3:0];

        @(posedge clk);
        #1;
    

    

        if ((color !== expected[i]) || (^color === 1'bx)) begin
            errors = errors + 1;
            $display("FAIL: Address=%h, Expected=%h, Got=%h",
                 i[11:0], expected[i], color);
        end
    end

    

    $display("Total pixels tested: %0d", i);
    $display("Errors: %0d", errors);

    if (errors == 0)
        $display("ALL PASS");
    else
        $display("TEST FAILED");

    $finish;
end

endmodule

`default_nettype wire