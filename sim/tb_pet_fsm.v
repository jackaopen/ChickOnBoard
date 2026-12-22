`timescale 1ns/1ps
`default_nettype none
module tb_pet_fsm;
    reg clk = 0;
    reg rst = 0, tick_1hz = 0, sleep = 0;
    reg [3:0] hunger = 8, happy = 8;
    reg load_valid = 0;
    reg [1:0] load_state = 0;
    reg [11:0] load_age = 0;
    wire [1:0] state;
    wire [11:0] age;
    wire bad_care;
    integer errors = 0, checks = 0;

    always #10 clk = ~clk;
    pet_fsm dut (.clk(clk), .rst(rst), .tick_1hz(tick_1hz),
        .sleep(sleep), .hunger(hunger), .happy(happy),
        .load_valid(load_valid), .load_state(load_state),
        .load_age(load_age), .load_bad_care(1'b0),
        .state(state), .age(age), .bad_care(bad_care));

    task tick;
        begin
            tick_1hz = 1;
            @(negedge clk);
            tick_1hz = 0;
            @(negedge clk);
        end
    endtask

    task check;
        input [8*64-1:0] name;
        input [1:0] expected_state;
        input [11:0] expected_age;
        begin
            checks = checks + 1;
            if (state !== expected_state || age !== expected_age ||
                bad_care !== 1'b0) begin
                errors = errors + 1;
                $display("FAIL %0s state=%0d age=%0d expected=%0d,%0d",
                    name, state, age, expected_state, expected_age);
            end else
                $display("PASS %0s", name);
        end
    endtask

    initial begin
        @(negedge clk);
        check("power-on egg", 0, 0);
        repeat (5) @(negedge clk);
        check("no tick no aging", 0, 0);

        hunger = 0;
        tick;
        check("egg does not die from low stats", 0, 1);
        hunger = 8;
        repeat (8) tick;
        check("second 9 egg", 0, 9);
        sleep = 1;
        repeat (3) tick;
        check("sleep before hatch", 0, 9);
        sleep = 0;
        tick;
        check("second 10 baby", 1, 10);
        sleep = 1;
        repeat (5) tick;
        check("sleep pauses age", 1, 10);
        sleep = 0;
        repeat (29) tick;
        check("second 39 baby", 1, 39);
        tick;
        check("second 40 adult", 2, 40);

        hunger = 0;
        @(negedge clk);
        check("adult hunger zero dies", 3, 40);
        hunger = 8;
        repeat (5) tick;
        check("dead stays dead and age frozen", 3, 40);

        rst = 1;
        @(negedge clk);
        rst = 0;
        check("reset after death", 0, 0);
        repeat (10) tick;
        happy = 0;
        @(negedge clk);
        check("baby happy zero dies", 3, 10);

        happy = 8;
        rst = 1;
        @(negedge clk);
        rst = 0;
        repeat (39) tick;
        hunger = 0;
        tick;
        check("death before growth on same tick", 3, 39);
        hunger = 8;

        rst = 1;
        @(negedge clk);
        rst = 0;
        load_valid = 1;
        load_state = 2;
        load_age = 4094;
        tick_1hz = 1;
        @(negedge clk);
        load_valid = 0;
        tick_1hz = 0;
        check("load priority over tick", 2, 4094);
        repeat (3) tick;
        check("age saturation 4095", 2, 4095);

        rst = 1;
        load_valid = 1;
        tick_1hz = 1;
        @(negedge clk);
        check("reset priority over load and tick", 0, 0);

        if (errors == 0)
            $display("ALL PASS: %0d checks", checks);
        else
            $display("FAIL: %0d errors of %0d checks", errors, checks);
        $finish;
    end
endmodule
`default_nettype wire
