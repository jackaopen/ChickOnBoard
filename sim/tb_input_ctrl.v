`timescale 1ns/1ps
`default_nettype none

module tb_input_ctrl;
    localparam DEBOUNCE = 5;

    reg        clk = 1'b0;
    reg  [1:0] KEY = 2'b11;            
    reg  [9:0] SW  = 10'b00_1000_0000;
    wire       key_sel, key_ok, rst, sleep, fast, save_req;
    integer    errors = 0, k;

    input_ctrl #(.DEBOUNCE(DEBOUNCE)) dut (
        .clk(clk), .KEY(KEY), .SW(SW), .key_sel(key_sel), .key_ok(key_ok),
        .rst(rst), .sleep(sleep), .fast(fast), .save_req(save_req));

    always #10 clk = ~clk;

    integer n_sel = 0, n_ok = 0, n_save = 0;
    always @(negedge clk) begin
        if (key_sel  !== 1'b0) n_sel  = n_sel  + 1;
        if (key_ok   !== 1'b0) n_ok   = n_ok   + 1;
        if (save_req !== 1'b0) n_save = n_save + 1;
    end

    task expect_pulses(input integer sel, input integer ok, input integer save,
                       input [40*8-1:0] what);
        begin
            repeat (30) @(negedge clk);
            #1;
            if (n_sel !== sel || n_ok !== ok || n_save !== save) begin
                errors = errors + 1;
                $display("FAIL %0s: sel/ok/save got %0d/%0d/%0d, want %0d/%0d/%0d",
                         what, n_sel, n_ok, n_save, sel, ok, save);
            end
            n_sel = 0; n_ok = 0; n_save = 0;
        end
    endtask

    task expect_levels(input r, input f, input s, input [40*8-1:0] what);
        begin
            repeat (2) @(negedge clk);
            if ({rst, fast, sleep} !== {r, f, s}) begin
                errors = errors + 1;
                $display("FAIL %0s: rst/fast/sleep = %b%b%b", what, rst, fast, sleep);
            end
        end
    endtask

    initial begin
        expect_pulses(0, 0, 0, "SW7 on at power-up");
        SW[7] = 1'b0; expect_pulses(0, 0, 0, "SW7 off");
        SW[7] = 1'b1; expect_pulses(0, 0, 1, "SW7 on");
        
        for (k = 0; k < 6; k = k + 1) begin @(negedge clk); SW[7] = k[0]; end
        SW[7] = 1'b0; expect_pulses(0, 0, 0, "SW7 off with bounce");

        for (k = 0; k < 8; k = k + 1) begin
            KEY[0] = k[0]; repeat (1 + k % 3) @(negedge clk);
        end
        KEY[0] = 1'b0; expect_pulses(1, 0, 0, "KEY0 bouncy press");
        repeat (200) @(negedge clk);
        expect_pulses(0, 0, 0, "KEY0 long hold");
        for (k = 0; k < 8; k = k + 1) begin
            KEY[0] = ~k[0]; repeat (1 + k % 3) @(negedge clk);
        end
        KEY[0] = 1'b1; expect_pulses(0, 0, 0, "KEY0 bouncy release");

        KEY[1] = 1'b0; repeat (DEBOUNCE - 1) @(negedge clk);
        KEY[1] = 1'b1; expect_pulses(0, 0, 0, "KEY1 short noise");
        KEY[1] = 1'b0; repeat (DEBOUNCE) @(negedge clk);
        KEY[1] = 1'b1; expect_pulses(0, 1, 0, "KEY1 shortest press");

        for (k = 0; k < 3; k = k + 1) begin
            KEY[1] = 1'b0; repeat (10) @(negedge clk);
            KEY[1] = 1'b1; repeat (10) @(negedge clk);
        end
        expect_pulses(0, 3, 0, "KEY1 pressed 3 times");
        KEY = 2'b00; expect_pulses(1, 1, 0, "both keys");
        KEY = 2'b11; expect_pulses(0, 0, 0, "both released");

        expect_levels(0, 0, 0, "all off");
        SW[9] = 1'b1; expect_levels(1, 0, 0, "SW9 = rst");
        SW[9] = 1'b0; SW[8] = 1'b1; expect_levels(0, 1, 0, "SW8 = fast");
        SW[8] = 1'b0; SW[0] = 1'b1; expect_levels(0, 0, 1, "SW0 = sleep");
        SW[0] = 1'b0; expect_levels(0, 0, 0, "all off again");
        expect_pulses(0, 0, 0, "switches give no pulses");

        if (errors == 0) $display("ALL PASS tb_input_ctrl");
        else             $display("FAIL tb_input_ctrl: %0d errors", errors);
        $stop;
    end
endmodule

`default_nettype wire
