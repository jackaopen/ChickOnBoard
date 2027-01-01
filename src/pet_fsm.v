`default_nettype none

module pet_fsm #(
    parameter HATCH_TIME = 10,
    parameter ADULT_TIME = 145
)(
    input wire clk,
    input wire rst,
    input wire tick_1hz,
    input wire sleep,
    input wire [3:0] hunger,
    input wire [3:0] happy,
    input wire load_valid,
    input wire [1:0] load_state,
    input wire [11:0] load_age,
    input wire load_bad_care,
    output reg [1:0] state = 2'd0,
    output reg [11:0] age = 12'd0,
    output reg bad_care = 1'b0
);
    localparam EGG = 2'd0, BABY = 2'd1, ADULT = 2'd2, DEAD = 2'd3;
    wire depleted;
    assign depleted = (hunger == 0 || happy == 0);

    reg [2:0] care_count = 3'd0;
    wire low_stats = (hunger <= 4'd2 || happy <= 4'd2);

    always @(posedge clk) begin
        if (rst) begin
            bad_care <= 1'b0;
            care_count <= 3'd0;
        end else if (load_valid) begin
            bad_care <= load_bad_care;
            care_count <= 3'd0;
        end else if (state != BABY || depleted || !low_stats) begin
            care_count <= 3'd0;
        end else if (tick_1hz && !sleep && !bad_care) begin
            if (care_count == 3'd4) begin
                bad_care <= 1'b1;
                care_count <= 3'd0;
            end else
                care_count <= care_count + 3'd1;
        end
    end

    // Age changes only on a game-time tick.
    always @(posedge clk) begin
        if (rst)
            age <= 12'd0;
        else if (load_valid)
            age <= load_age;
        else if (tick_1hz && !sleep && state != DEAD) begin
            if ((state == EGG || !depleted) && age < 12'd4095)
                age <= age + 12'd1;
        end
    end

    // Lifecycle. Compare the pre-increment age to avoid a one-tick delay.
    always @(posedge clk) begin
        if (rst)
            state <= EGG;
        else if (load_valid)
            state <= load_state;
        else begin
            case (state)
                EGG: if (tick_1hz && !sleep && age >= HATCH_TIME - 1)
                    state <= BABY;
                BABY: if (depleted)
                    state <= DEAD;
                else if (tick_1hz && !sleep && age >= ADULT_TIME - 1)
                    state <= ADULT;
                ADULT: if (depleted)
                    state <= DEAD;
                DEAD: state <= DEAD;
                default: state <= EGG;
            endcase
        end
    end
endmodule

`default_nettype wire
