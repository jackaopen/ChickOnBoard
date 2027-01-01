`default_nettype none

module menu_ctrl #(
    parameter SEC = 50_000_000
)(
    input wire clk,
    input wire rst,
    input wire key_sel,
    input wire key_ok,
    input wire [1:0] state,
    input wire sleep,
    output reg [1:0] menu_idx = 2'd0,
    output reg act_feed = 1'b0,
    output reg act_play = 1'b0,
    output reg act_clean = 1'b0,
    output wire happy_anim
);
    localparam FEED = 2'd0, PLAY = 2'd1, CLEAN = 2'd2;
    localparam BABY = 2'd1, ADULT = 2'd2;
    wire can_act;
    assign can_act = !sleep && (state == BABY || state == ADULT);

    localparam ANIM_WIDTH = (SEC <= 1) ? 1 : $clog2(SEC + 1);
    reg [ANIM_WIDTH-1:0] anim_count = 0;
    assign happy_anim = (anim_count != 0);

    always @(posedge clk) begin
        if (rst)
            anim_count <= 0;
        else if (key_ok && can_act && menu_idx == PLAY)
            anim_count <= SEC;
        else if (anim_count != 0)
            anim_count <= anim_count - 1'b1;
    end

    always @(posedge clk) begin
        if (rst)
            menu_idx <= FEED;
        else if (key_sel) begin
            case (menu_idx)
                FEED: menu_idx <= PLAY;
                PLAY: menu_idx <= CLEAN;
                CLEAN: menu_idx <= FEED;
                default: menu_idx <= FEED;
            endcase
        end
    end

    // A registered action pulse lasts one clock cycle.
    // If both keys arrive together, confirm the previous selection.
    always @(posedge clk) begin
        act_feed <= 1'b0;
        act_play <= 1'b0;
        act_clean <= 1'b0;
        if (!rst && key_ok && can_act) begin
            case (menu_idx)
                FEED: act_feed <= 1'b1;
                PLAY: act_play <= 1'b1;
                CLEAN: act_clean <= 1'b1;
                default: act_feed <= 1'b0;
            endcase
        end
    end
endmodule

`default_nettype wire
