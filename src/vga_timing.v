`default_nettype none

module vga_timing(clk, pix_en, pixel_x, pixel_y, video_on, hsync, vsync);

input wire clk, pix_en;
output reg [9:0] pixel_x = 0, pixel_y = 0;
output wire video_on, hsync, vsync;

localparam H_VISIBLE = 640, H_SYNC_START = 656, H_SYNC_END = 751, H_TOTAL = 800;
localparam V_VISIBLE = 480, V_SYNC_START = 490, V_SYNC_END = 491, V_TOTAL = 525;

always @(posedge clk) begin
    if(pix_en) begin
        if(pixel_x == H_TOTAL - 1) begin
            pixel_x <= 0;
            pixel_y <= (pixel_y == V_TOTAL - 1)? 0 : pixel_y + 1;
        end
        else
            pixel_x <= pixel_x + 1;
    end
end

assign video_on = (pixel_x < H_VISIBLE && pixel_y < V_VISIBLE)? 1 : 0;
assign hsync = (pixel_x >= H_SYNC_START && pixel_x <= H_SYNC_END)? 0 : 1;   //active low
assign vsync = (pixel_y >= V_SYNC_START && pixel_y <= V_SYNC_END)? 0 : 1;   //active low

endmodule

`default_nettype wire