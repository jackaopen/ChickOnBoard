`timescale 1ns/1ps
`default_nettype none

module tb_ufm_save;
    reg         clk = 1'b0, on_b = 1'b0, on_c = 1'b0, save_req = 1'b0;
    reg  [1:0]  state = 2'd0;
    reg  [11:0] age = 12'd0;
    reg         bad_care = 1'b0, has_poop = 1'b0;
    reg  [3:0]  hunger = 4'd8, happy = 4'd8;
    integer     errors = 0, n_a = 0, n_b = 0, n_c = 0;

    wire        valid_a, valid_b, valid_c, busy_a, busy_b, busy_c;
    wire [1:0]  l_state;
    wire [11:0] l_age;
    wire        l_bad, l_poop;
    wire [3:0]  l_hunger, l_happy;

    ufm_save a (.clk(clk), .save_req(save_req), .state(state), .age(age),
        .bad_care(bad_care), .hunger(hunger), .happy(happy), .has_poop(has_poop),
        .load_valid(valid_a), .load_state(), .load_age(), .load_bad_care(),
        .load_hunger(), .load_happy(), .load_poop(), .ufm_busy(busy_a));

    ufm_save b (.clk(clk & on_b), .save_req(1'b0), .state(state), .age(age),
        .bad_care(bad_care), .hunger(hunger), .happy(happy), .has_poop(has_poop),
        .load_valid(valid_b), .load_state(l_state), .load_age(l_age),
        .load_bad_care(l_bad), .load_hunger(l_hunger), .load_happy(l_happy),
        .load_poop(l_poop), .ufm_busy(busy_b));

    ufm_save c (.clk(clk & on_c), .save_req(1'b0), .state(state), .age(age),
        .bad_care(bad_care), .hunger(hunger), .happy(happy), .has_poop(has_poop),
        .load_valid(valid_c), .load_state(), .load_age(), .load_bad_care(),
        .load_hunger(), .load_happy(), .load_poop(), .ufm_busy(busy_c));

    always #10 clk = ~clk;

    always @(negedge clk) begin
        if (valid_a !== 1'b0) n_a = n_a + 1;
        if (valid_c !== 1'b0) n_c = n_c + 1;
        if (valid_b !== 1'b0) begin
            n_b = n_b + 1;
            check({l_state, l_age, l_bad, l_poop, l_happy, l_hunger},
                  {2'd1, 12'hABC, 1'b1, 1'b1, 4'd9, 4'd3}, "restored values");
        end
    end

    task check(input [31:0] got, input [31:0] want, input [40*8-1:0] what);
        if (got !== want) begin
            errors = errors + 1;
            $display("FAIL %0s: got %h, want %h (t=%0t)", what, got, want, $time);
        end
    endtask

    task set(input [1:0] s, input [11:0] a_, input bad, input poop,
             input [3:0] hap, input [3:0] hun);
        begin state = s; age = a_; bad_care = bad; has_poop = poop;
              happy = hap; hunger = hun; end
    endtask

    task press_save;
        begin
            save_req = 1'b1; @(negedge clk); save_req = 1'b0;
        end
    endtask

    task wait_saved;
        integer t;
        begin
            check(busy_a, 1, "busy during save");
            t = 0;
            while (busy_a !== 1'b0 && t < 1000) begin @(negedge clk); t = t + 1; end
            check(busy_a, 0, "save finishes");
        end
    endtask

    initial begin
        repeat (100) @(negedge clk);
        check(n_a, 0, "blank flash gives no load_valid");
        check(busy_a, 0, "not busy after power-up");

        set(2'd2, 12'd40, 1'b0, 1'b0, 4'd8, 4'd8);
        press_save;
        set(2'd1, 12'hABC, 1'b1, 1'b1, 4'd9, 4'd3);
        repeat (20) @(negedge clk);
        press_save;
        wait_saved;
        check(a.u_flash.word, 32'hA502_8222, "saved word");
        check(a.u_flash.log, 32'h1234, "unlock, erase, write, lock");
        repeat (200) @(negedge clk);
        check(a.u_flash.log, 32'h1234, "save while busy is ignored");

        press_save;
        wait_saved;
        check(a.u_flash.word, 32'hA5AB_CE4D, "second saved word");
        check(a.u_flash.log, 32'h1234_1234, "second save order");

        b.u_flash.word = a.u_flash.word;
        on_b = 1'b1;
        repeat (200) @(negedge clk);
        check(n_b, 1, "one load_valid pulse");
        check(b.u_flash.log, 0, "restoring does not save");

        c.u_flash.word = 32'h5A02_8222;
        on_c = 1'b1;
        repeat (200) @(negedge clk);
        check(n_c, 0, "bad marker gives no load_valid");

        a.u_flash.fail_erase = 1'b1;
        a.u_flash.log = 32'd0;
        press_save;
        wait_saved;
        check(a.u_flash.log, 32'h124, "failed erase skips the write");

        check(n_a, 0, "saving gives no load_valid");
        check(a.u_flash.misuse, 0, "flash used correctly");
        if (errors == 0) $display("ALL PASS tb_ufm_save");
        else             $display("FAIL tb_ufm_save: %0d errors", errors);
        $stop;
    end
endmodule

`default_nettype wire
