`default_nettype none

module pet_stats (
    input  wire       clk,
    input  wire       rst,
    input  wire       tick_1hz,
    input  wire       sleep,
    input  wire [1:0] state,
    input  wire       act_feed,
    input  wire       act_play,
    input  wire       act_clean,
    input  wire       load_valid,
    input  wire [3:0] load_hunger,
    input  wire [3:0] load_happy,
    input  wire       load_poop,

    output reg  [3:0] hunger   = 4'd8,
    output reg  [3:0] happy    = 4'd8,
    output reg        has_poop = 1'b0
);
    localparam BABY = 2'd1, ADULT = 2'd2;

    // Count game-time ticks, not 50 MHz clock cycles.
    reg [4:0] hunger_cnt = 5'd0;
    reg [4:0] happy_cnt  = 5'd0;

    // A non-zero seed; keep running even during reset, sleep and death.
    // Same 16-bit feedback taps as the HTML reference demo.
    reg [15:0] lfsr = 16'hACE1;
    always @(posedge clk)
        lfsr <= {lfsr[0] ^ lfsr[2] ^ lfsr[3] ^ lfsr[5], lfsr[15:1]};

    // Freeze during egg, sleep and death. A zero stat also prevents an
    // action in the one-clock interval before pet_fsm enters DEAD.
    wire active = !sleep && (state == BABY || state == ADULT)
                  && (hunger != 4'd0) && (happy != 4'd0);
    // One low-rate counter per stat; maturation keeps elapsed ticks.
    wire [4:0] hunger_limit = (state == ADULT) ? 5'd15 : 5'd11;
    wire [4:0] happy_limit  = (state == ADULT) ? 5'd19 : 5'd15;
    wire hunger_dec = tick_1hz && (hunger_cnt >= hunger_limit);
    wire happy_dec  = tick_1hz && (happy_cnt  >= happy_limit);
    wire [3:0] drain = has_poop ? 4'd2 : 4'd1;

    always @(posedge clk) begin
        // Priority: reset > load > player actions > timed changes.
        if (rst) begin
            hunger     <= 4'd8;
            happy      <= 4'd8;
            has_poop   <= 1'b0;
            hunger_cnt <= 5'd0;
            happy_cnt  <= 5'd0;
        end else if (load_valid) begin
            // The save word does not store the two partial intervals.
            // Restart them on load and clamp malformed saved stats.
            hunger     <= (load_hunger > 4'd10) ? 4'd10 : load_hunger;
            happy      <= (load_happy  > 4'd10) ? 4'd10 : load_happy;
            has_poop   <= load_poop;
            hunger_cnt <= 5'd0;
            happy_cnt  <= 5'd0;
        end else if (active) begin
            if (tick_1hz) begin
                hunger_cnt <= hunger_dec ? 5'd0 : hunger_cnt + 5'd1;
                happy_cnt  <= happy_dec  ? 5'd0 : happy_cnt  + 5'd1;
            end

            // Feed and Play restore up to three points, saturating at ten.
            // They do not restart the periodic decay counters.
            if (act_feed)
                hunger <= (hunger >= 4'd7) ? 4'd10 : hunger + 4'd3;
            else if (hunger_dec)
                hunger <= (hunger > drain) ? hunger - drain : 4'd0;

            if (act_play)
                happy <= (happy >= 4'd7) ? 4'd10 : happy + 4'd3;
            else if (happy_dec)
                happy <= (happy > drain) ? happy - drain : 4'd0;

            // One poop at a time, with approximately 1/8 chance per
            // game tick. Clean wins over a simultaneous spawn.
            // Decay on this edge uses the pre-edge value of has_poop.
            if (act_clean)
                has_poop <= 1'b0;
            else if (tick_1hz && !has_poop && lfsr[2:0] == 3'b000)
                has_poop <= 1'b1;
        end
    end
endmodule

`default_nettype wire
