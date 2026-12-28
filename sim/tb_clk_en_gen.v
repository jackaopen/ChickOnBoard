`timescale 1ns/1ps
`default_nettype none

module tb_clk_en_gen;
    localparam SEC = 20;

    reg  clk = 1'b0, rst = 1'b0, fast = 1'b0;
    wire pix_en, tick_1hz, blink;
    integer errors = 0, n, k;

    clk_en_gen #(.SEC(SEC)) dut (
        .clk(clk), .rst(rst), .fast(fast),
        .pix_en(pix_en), .tick_1hz(tick_1hz), .blink(blink));

    always #10 clk = ~clk;

    task check(input integer got, input integer want, input [40*8-1:0] what);
        if (got !== want) begin
            errors = errors + 1;
            $display("FAIL %0s: got %0d, want %0d (t=%0t)", what, got, want, $time);
        end
    endtask

    task to_tick(output integer count);
        begin
            count = 0;
            @(negedge clk); count = 1;
            while (tick_1hz !== 1'b1 && count < 100) begin
                @(negedge clk); count = count + 1;
            end
        end
    endtask

    reg     pix_old, blink_old;
    integer blink_len = 0, blink_flips = 0;
    initial begin
        #1 pix_old = pix_en; blink_old = blink;
        forever begin
            @(negedge clk);
            check(pix_en, !pix_old, "pix_en alternates");
            pix_old   = pix_en;
            blink_len = blink_len + 1;
            if (blink !== blink_old) begin
                check(blink_len, SEC/2, "blink half period");
                blink_old = blink; blink_len = 0; blink_flips = blink_flips + 1;
            end
        end
    end

    initial begin
        #1 check({pix_en, tick_1hz, blink}, 0, "power-up values");

        to_tick(n); check(n, SEC, "first tick");
        for (k = 0; k < 3; k = k + 1) begin
            to_tick(n); check(n, SEC, "normal tick period");
        end

        repeat (15) @(negedge clk);
        fast = 1'b1;
        to_tick(n); check(n, 1, "tick right after fast on");
        for (k = 0; k < 3; k = k + 1) begin
            to_tick(n); check(n, SEC/2, "fast tick period");
        end
        fast = 1'b0;
        to_tick(n); check(n, SEC, "period after fast off");

        repeat (7) @(negedge clk);
        rst = 1'b1;
        for (k = 0; k < 3*SEC; k = k + 1) begin
            @(negedge clk); check(tick_1hz, 0, "no tick during rst");
        end
        rst = 1'b0;
        to_tick(n); check(n, SEC, "first tick after rst");

        check(blink_flips > 10, 1, "blink kept running");
        if (errors == 0) $display("ALL PASS tb_clk_en_gen");
        else             $display("FAIL tb_clk_en_gen: %0d errors", errors);
        $stop;
    end
endmodule

`default_nettype wire
