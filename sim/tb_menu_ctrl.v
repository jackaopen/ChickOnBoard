`timescale 1ns/1ps
`default_nettype none
module tb_menu_ctrl;
    reg clk = 0;
    reg rst = 0, key_sel = 0, key_ok = 0, sleep = 0;
    reg [1:0] state = 0;
    wire [1:0] menu_idx;
    wire act_feed, act_play, act_clean, happy_anim;
    integer errors = 0, checks = 0;

    always #10 clk = ~clk;
    menu_ctrl #(.SEC(5)) dut (.clk(clk), .rst(rst), .key_sel(key_sel),
        .key_ok(key_ok), .state(state), .sleep(sleep),
        .menu_idx(menu_idx), .act_feed(act_feed), .act_play(act_play),
        .act_clean(act_clean), .happy_anim(happy_anim));

    task check;
        input [8*64-1:0] name;
        input [1:0] expected_menu;
        input [2:0] expected_action;
        begin
            checks = checks + 1;
            if (menu_idx !== expected_menu ||
                {act_feed, act_play, act_clean} !== expected_action) begin
                errors = errors + 1;
                $display("FAIL %0s menu=%0d action=%b expected=%0d,%b",
                    name, menu_idx, {act_feed, act_play, act_clean},
                    expected_menu, expected_action);
            end else
                $display("PASS %0s", name);
        end
    endtask

    task select_next;
        begin
            key_sel = 1;
            @(negedge clk);
            key_sel = 0;
        end
    endtask

    task confirm;
        input [8*64-1:0] name;
        input [1:0] expected_menu;
        input [2:0] expected_action;
        begin
            key_ok = 1;
            @(negedge clk);
            key_ok = 0;
            check(name, expected_menu, expected_action);
            @(negedge clk);
            check("action cleared on next clock", expected_menu, 3'b000);
        end
    endtask

    task check_anim;
        input [8*64-1:0] name;
        input expected;
        begin
            checks = checks + 1;
            if (happy_anim !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s happy_anim=%b expected=%b", name, happy_anim, expected);
            end else
                $display("PASS %0s", name);
        end
    endtask

    initial begin
        @(negedge clk);
        check("power-on feed", 0, 3'b000);
        confirm("egg ignores confirm", 0, 3'b000);
        select_next;
        check("egg can select", 1, 3'b000);
        rst = 1;
        @(negedge clk);
        rst = 0;
        check("reset selects feed", 0, 3'b000);
        state = 1;
        confirm("baby feed", 0, 3'b100);
        select_next;
        check("select play", 1, 3'b000);
        confirm("baby play", 1, 3'b010);
        select_next;
        check("select clean", 2, 3'b000);
        confirm("baby clean", 2, 3'b001);
        select_next;
        check("wrap to feed", 0, 3'b000);
        repeat (4) @(negedge clk);
        check("selection held without pulse", 0, 3'b000);
        state = 2;
        confirm("adult feed", 0, 3'b100);
        sleep = 1;
        confirm("sleep ignores confirm", 0, 3'b000);
        sleep = 0;
        state = 3;
        confirm("dead ignores confirm", 0, 3'b000);
        state = 2;
        key_sel = 1;
        key_ok = 1;
        @(negedge clk);
        key_sel = 0;
        key_ok = 0;
        check("both keys confirm previous choice", 1, 3'b100);
        @(negedge clk);
        check("simultaneous pulse cleared", 1, 3'b000);
        rst = 1;
        key_sel = 1;
        key_ok = 1;
        @(negedge clk);
        check("reset overrides both keys", 0, 3'b000);

        rst = 0;
        key_sel = 0;
        key_ok = 0;
        check_anim("reset clears animation", 0);
        state = 1;
        confirm("feed does not animate", 0, 3'b100);
        check_anim("feed animation off", 0);
        select_next;
        sleep = 1;
        confirm("sleep play blocked", 1, 3'b000);
        check_anim("blocked play animation off", 0);
        sleep = 0;
        key_ok = 1;
        @(negedge clk);
        key_ok = 0;
        check_anim("play starts animation", 1);
        repeat (4) @(negedge clk);
        check_anim("animation high for SEC clocks", 1);
        @(negedge clk);
        check_anim("animation expires", 0);
        key_ok = 1;
        @(negedge clk);
        key_ok = 0;
        repeat (3) @(negedge clk);
        key_ok = 1;
        @(negedge clk);
        key_ok = 0;
        repeat (4) @(negedge clk);
        check_anim("repeated play restarts timer", 1);
        @(negedge clk);
        check_anim("restarted timer expires", 0);
        key_ok = 1;
        @(negedge clk);
        key_ok = 0;
        rst = 1;
        @(negedge clk);
        check_anim("reset interrupts animation", 0);

        if (errors == 0)
            $display("ALL PASS: %0d checks", checks);
        else
            $display("FAIL: %0d errors of %0d checks", errors, checks);
        $finish;
    end
endmodule
`default_nettype wire
