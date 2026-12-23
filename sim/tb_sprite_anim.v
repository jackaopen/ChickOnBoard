`timescale 1ns/1ps
`default_nettype none

module tb_sprite_anim;

    reg clk;
    reg [3:0] sprite_id;
    reg [3:0] row;
    reg [3:0] col;
    wire [11:0] color;

    reg [11:0] expected [0:4095];
    integer i;
    integer pair;
    integer errors;

    sprite_rom dut (
        .clk(clk),
        .sprite_id(sprite_id),
        .row(row),
        .col(col),
        .color(color)
    );

    initial clk=0;
    always #10 clk=~clk;

    initial begin
        $readmemh("assets/sprites.hex", expected);

        errors=0;
        row=4;
        col=5;

        for (pair=0;pair < 4;pair =pair+1) begin
            for (i=0;i<10;i=i+1) begin

                sprite_id = pair*2 +(i%2);

                @(posedge clk);
                #1;

                if ((color !==expected[{sprite_id, row, col}])
                    || (^color===1'bx)) begin
                    errors = errors+1;
                    $display("Sprite %d: FAIL", sprite_id);
                end
                else begin
                    $display("Sprite %d: PASS, Color = %h",
                             sprite_id, color);
                end
            end
        end

        $display("Total reads tested: %0d", 40);
        $display("Total errors: %0d", errors);

        if (errors == 0)
            $display("ANIMATION TEST PASS");
        else
            $display("ANIMATION TEST FAIL");

        $finish;
    end

endmodule

`default_nettype wire