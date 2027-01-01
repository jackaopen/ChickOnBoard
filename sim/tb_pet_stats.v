`timescale 1ns/1ps
`default_nettype none

module tb_pet_stats;
    localparam EGG = 2'd0, BABY = 2'd1, ADULT = 2'd2, DEAD = 2'd3;

    reg clk = 0;
    reg rst = 0, tick_1hz = 0, sleep = 0;
    reg [1:0] state = EGG;
    reg act_feed = 0, act_play = 0, act_clean = 0;
    reg load_valid = 0, load_poop = 0;
    reg [3:0] load_hunger = 0, load_happy = 0;

    wire [3:0] hunger, happy;
    wire has_poop;
    integer checks = 0, errors = 0;
    integer i, spawned;
    reg [15:0] previous_lfsr;

    always #10 clk = ~clk;

    pet_stats dut (
        .clk(clk), .rst(rst), .tick_1hz(tick_1hz), .sleep(sleep),
        .state(state), .act_feed(act_feed), .act_play(act_play),
        .act_clean(act_clean), .load_valid(load_valid),
        .load_hunger(load_hunger), .load_happy(load_happy),
        .load_poop(load_poop), .hunger(hunger), .happy(happy),
        .has_poop(has_poop)
    );

    // Change inputs and check outputs away from the rising clock edge.
    // An extra idle cycle keeps the tick/action pulses one clock wide.
    task step;
        input timer_tick;
        input [2:0] actions;
        begin
            tick_1hz = timer_tick;
            {act_feed, act_play, act_clean} = actions;
            @(negedge clk);
            tick_1hz = 0;
            {act_feed, act_play, act_clean} = 3'b000;
            @(negedge clk);
        end
    endtask

    task restore;
        input [3:0] h;
        input [3:0] j;
        input p;
        begin
            load_hunger = h;
            load_happy = j;
            load_poop = p;
            load_valid = 1;
            @(negedge clk);
            load_valid = 0;
        end
    endtask

    task reset_stats;
        begin
            rst = 1;
            @(negedge clk);
            rst = 0;
        end
    endtask

    task check;
        input [8*80-1:0] name;
        input [3:0] expected_hunger;
        input [3:0] expected_happy;
        input expected_poop;
        begin
            checks = checks + 1;
            if (hunger !== expected_hunger || happy !== expected_happy ||
                has_poop !== expected_poop) begin
                errors = errors + 1;
                $display("FAIL %0s: got (%0d,%0d,%b), expected (%0d,%0d,%b)",
                    name, hunger, happy, has_poop,
                    expected_hunger, expected_happy, expected_poop);
            end else
                $display("PASS %0s", name);
        end
    endtask

    task check_true;
        input [8*80-1:0] name;
        input condition;
        begin
            checks = checks + 1;
            if (condition !== 1'b1) begin
                errors = errors + 1;
                $display("FAIL %0s", name);
            end else
                $display("PASS %0s", name);
        end
    endtask

    initial begin
        @(negedge clk);
        check("power-on without reset", 8, 8, 0);
        check_true("LFSR first step from ACE1", dut.lfsr === 16'h5670);
        previous_lfsr = dut.lfsr;
        rst = 1;
        @(negedge clk);
        check_true("LFSR keeps running during reset",
            dut.lfsr !== previous_lfsr && dut.lfsr !== 16'hACE1 &&
            dut.lfsr !== 16'd0);
        rst = 0;
        check("reset", 8, 8, 0);

        // Isolate the stat tests from random poop. A non-zero LFSR
        // sample with low bits != 000 cannot spawn poop.
        force dut.lfsr = 16'h0001;

        repeat (5) step(1, 3'b111);
        check("egg ignores ticks and actions", 8, 8, 0);

        state = BABY;
        repeat (4) step(0, 3'b000);
        check("no tick means no decay", 8, 8, 0);
        repeat (11) step(1, 3'b000);
        check("baby tick 11", 8, 8, 0);
        step(1, 3'b000);
        check("baby hunger tick 12", 7, 8, 0);
        repeat (3) step(1, 3'b000);
        check("baby tick 15", 7, 8, 0);
        step(1, 3'b000);
        check("baby happy tick 16", 7, 7, 0);
        repeat (8) step(1, 3'b000);
        check("baby hunger tick 24", 6, 7, 0);
        repeat (8) step(1, 3'b000);
        check("baby happy tick 32", 6, 6, 0);
        state = ADULT;
        repeat (7) step(1, 3'b000);
        check("maturation retains elapsed hunger ticks", 6, 6, 0);
        step(1, 3'b000);
        check("adult hunger after retained interval", 5, 6, 0);

        reset_stats;
        repeat (15) step(1, 3'b000);
        check("adult tick 15", 8, 8, 0);
        step(0, 3'b100);
        check("feed before scheduled decay", 10, 8, 0);
        step(1, 3'b000);
        check("feed does not restart hunger interval", 9, 8, 0);
        repeat (3) step(1, 3'b000);
        check("adult tick 19", 9, 8, 0);
        step(1, 3'b000);
        check("adult happy tick 20", 9, 7, 0);

        reset_stats;
        repeat (15) step(1, 3'b000);
        step(1, 3'b100);
        check("feed wins simultaneous hunger decay", 10, 8, 0);
        repeat (3) step(1, 3'b000);
        step(1, 3'b010);
        check("play wins simultaneous happy decay", 10, 10, 0);
        repeat (12) step(1, 3'b000);
        check("decay counters continue after actions", 9, 10, 0);

        restore(4, 5, 1);
        check("load restores all three stats", 4, 5, 1);
        step(0, 3'b100);
        check("feed restores full hunger without tick", 10, 5, 1);
        step(0, 3'b010);
        check("play restores full happy without tick", 10, 10, 1);
        step(0, 3'b001);
        check("clean works without tick", 10, 10, 0);
        step(0, 3'b111);
        check("stats cannot exceed ten", 10, 10, 0);
        repeat (2) step(0, 3'b110);
        check("repeated actions stay capped", 10, 10, 0);
        restore(1, 2, 0);
        step(0, 3'b110);
        check("low stats restore to full", 10, 10, 0);

        state = BABY;
        restore(8, 8, 1);
        repeat (11) step(1, 3'b000);
        check("poop does not change decay intervals", 8, 8, 1);
        step(1, 3'b000);
        check("dirty hunger drains two", 6, 8, 1);
        repeat (4) step(1, 3'b000);
        check("dirty happy drains two", 6, 6, 1);
        repeat (7) step(1, 3'b000);
        step(1, 3'b001);
        check("clean on decay edge uses previous poop for that edge", 4, 6, 0);
        repeat (8) step(1, 3'b000);
        check("happy resumes normal drain after cleaning", 4, 5, 0);
        repeat (4) step(1, 3'b000);
        check("hunger resumes normal drain after cleaning", 3, 5, 0);

        restore(1, 8, 1);
        repeat (12) step(1, 3'b000);
        check("hunger 1 minus 2 saturates at zero", 0, 8, 1);
        step(0, 3'b100);
        check("cannot revive during FSM death transition", 0, 8, 1);
        state = DEAD;
        repeat (5) step(1, 3'b111);
        check("death freezes stats and rejects all actions", 0, 8, 1);

        state = BABY;
        restore(8, 1, 1);
        repeat (16) step(1, 3'b000);
        check("happy 1 minus 2 saturates at zero", 6, 0, 1);
        restore(1, 8, 0);
        repeat (12) step(1, 3'b000);
        check("hunger 1 minus 1 reaches zero", 0, 8, 0);

        reset_stats;
        state = ADULT;
        repeat (15) step(1, 3'b000);
        sleep = 1;
        repeat (5) step(1, 3'b111);
        check("sleep freezes counters and rejects actions", 8, 8, 0);
        sleep = 0;
        step(1, 3'b000);
        check("wake resumes partial hunger interval", 7, 8, 0);
        repeat (4) step(1, 3'b000);
        check("wake resumes partial happy interval", 7, 7, 0);

        repeat (2) step(1, 3'b000);
        restore(6, 9, 0);
        repeat (15) step(1, 3'b000);
        check("load restarts both partial intervals", 6, 9, 0);
        step(1, 3'b000);
        check("first hunger decay after load", 5, 9, 0);
        repeat (4) step(1, 3'b000);
        check("first happy decay after load", 5, 8, 0);

        load_hunger = 3;
        load_happy = 4;
        load_poop = 1;
        load_valid = 1;
        tick_1hz = 1;
        {act_feed, act_play, act_clean} = 3'b111;
        @(negedge clk);
        check("load overrides actions and timer", 3, 4, 1);
        load_valid = 0;
        tick_1hz = 0;
        {act_feed, act_play, act_clean} = 3'b000;
        restore(15, 11, 0);
        check("invalid saved stats clamp to ten", 10, 10, 0);

        load_valid = 1;
        rst = 1;
        tick_1hz = 1;
        {act_feed, act_play, act_clean} = 3'b111;
        @(negedge clk);
        check("reset overrides load, actions and timer", 8, 8, 0);
        rst = 0;
        load_valid = 0;
        tick_1hz = 0;
        {act_feed, act_play, act_clean} = 3'b000;
        repeat (16) step(1, 3'b000);
        check("reset restarts decay intervals", 7, 8, 0);

        // Force a qualifying random sample (non-zero, low 3 bits = 0).
        // This explicitly tests the random event and its priority.
        release dut.lfsr;
        force dut.lfsr = 16'h0008;
        reset_stats;
        state = EGG;
        step(1, 3'b000);
        check("egg cannot generate poop", 8, 8, 0);
        state = DEAD;
        step(1, 3'b000);
        check("dead cannot generate poop", 8, 8, 0);
        state = BABY;
        sleep = 1;
        step(1, 3'b000);
        check("sleep cannot generate poop", 8, 8, 0);
        sleep = 0;
        step(0, 3'b000);
        check("qualifying random sample without tick cannot spawn", 8, 8, 0);
        step(1, 3'b000);
        check("qualifying random sample on tick generates poop", 8, 8, 1);
        step(1, 3'b000);
        check("poop remains a one-bit flag", 8, 8, 1);
        step(1, 3'b001);
        check("clean overrides a simultaneous random event", 8, 8, 0);
        step(1, 3'b000);
        check("fresh poop can appear after cleaning", 8, 8, 1);
        step(0, 3'b001);
        check("clear poop before collision", 8, 8, 0);
        step(1, 3'b001);
        check("clean prevents spawn when initially clean", 8, 8, 0);
        step(1, 3'b000);
        check("spawn resumes", 8, 8, 1);
        repeat (6) step(1, 3'b000);
        check("random poop doubles drain at tick 12", 6, 8, 1);

        // Actual free-running LFSR: keep both stats full, clean before
        // each trial and verify that spawn/no-spawn both occur.
        release dut.lfsr;
        reset_stats;
        spawned = 0;
        for (i = 0; i < 256; i = i + 1) begin
            step(0, 3'b001);
            step(1, 3'b110);
            if (has_poop === 1'b1)
                spawned = spawned + 1;
        end
        check_true("free-running LFSR generates both outcomes",
            spawned > 0 && spawned < 256);
        check_true("LFSR never locks at zero", dut.lfsr !== 16'd0 &&
            (^dut.lfsr !== 1'bx));
        check_true("fed/played stats remain full", hunger === 4'd10 &&
            happy === 4'd10);
        $display("Random trial: %0d spawns in 256 eligible ticks", spawned);

        if (errors == 0)
            $display("ALL PASS: %0d checks", checks);
        else
            $display("FAIL: %0d errors of %0d checks", errors, checks);
        $finish;
    end
endmodule

`default_nettype wire