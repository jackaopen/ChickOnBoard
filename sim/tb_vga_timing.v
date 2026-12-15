`default_nettype none
module tb_vga_timing();



reg clk=0, pix_en=0;
wire [9:0] pixel_x, pixel_y;


wire video_on, hsync, vsync;
localparam H_VISIBLE = 640, H_SYNC_START = 656, H_SYNC_END = 751, H_TOTAL = 800;
localparam V_VISIBLE = 480, V_SYNC_START = 490, V_SYNC_END = 491, V_TOTAL = 525;

always #10 clk = ~clk;
always @(posedge clk) pix_en <= ~pix_en;
    
vga_timing dut(
    .clk        (clk), 
    .pix_en     (pix_en),
    .pixel_x    (pixel_x),
    .pixel_y    (pixel_y),
    .video_on   (video_on),
    .hsync      (hsync),
    .vsync      (vsync)
    );

integer errors = 0;
reg e_video_on, e_hsync, e_vsync;
reg [9:0] prev_x=0, prev_y=0;
reg prev_en=0;

integer pix_cnt=1, row_cnt=1, hsync_cnt=0, vsync_cnt=0, frame_cnt=0;
reg line_started=0, frame_started=0, hsync_flag=0, vsync_flag=0;

always @(negedge clk) begin

    // group A
    e_hsync = ~(pixel_x >= H_SYNC_START && pixel_x <= H_SYNC_END);
    e_vsync = ~(pixel_y >= V_SYNC_START && pixel_y <= V_SYNC_END);
    e_video_on = (pixel_x < H_VISIBLE) && (pixel_y < V_VISIBLE);

    //A1
    if(hsync !== e_hsync) begin
        errors = errors + 1;
        $display("FAIL A1: x=%0d y=%0d hsync=%b expected %b", pixel_x, pixel_y, hsync, e_hsync);
    end
    //A2
    if(vsync !== e_vsync) begin
        errors = errors + 1;
        $display("FAIL A2: x=%0d y=%0d vsync=%b expected %b", pixel_x, pixel_y, vsync, e_vsync);
    end
    //A3
    if(video_on !== e_video_on) begin
        errors = errors + 1;
        $display("FAIL A3: x=%0d y=%0d video_on=%b expected %b", pixel_x, pixel_y, video_on, e_video_on);
    end
    //A4
    if(!(pixel_x <= H_TOTAL-1 && pixel_y <= V_TOTAL-1)) begin
        errors = errors + 1;
        $display("FAIL A4: x=%0d y=%0d expected to be lower than (%0d, %0d)", pixel_x, pixel_y, H_TOTAL, V_TOTAL);
    end

    // group B
    if(prev_en == 0) begin
        if(pixel_x !== prev_x || pixel_y !== prev_y) begin
            errors = errors + 1;
            $display("FAIL B1: x=%0d y=%0d prev_x=%0d prev_y=%0d", pixel_x, pixel_y, prev_x, prev_y);
        end
    end else if(prev_en == 1 && prev_x < H_TOTAL - 1) begin
        if(pixel_x !== prev_x + 1 || pixel_y !== prev_y) begin
            errors = errors + 1;
            $display("FAIL B2: (%0d,%0d) -> (%0d,%0d), expected (%0d,%0d)", prev_x, prev_y, pixel_x, pixel_y, prev_x + 1, prev_y);
        end
    end else if(prev_en == 1 && prev_x == H_TOTAL - 1 && prev_y < V_TOTAL - 1) begin
        if(pixel_x !== 0 || pixel_y !== prev_y + 1) begin
            errors = errors + 1;
            $display("FAIL B3: (%0d,%0d) -> (%0d,%0d), expected (0,%0d)", prev_x, prev_y, pixel_x, pixel_y, prev_y + 1);
        end
    end else if(prev_en == 1 && prev_x == H_TOTAL - 1 && prev_y == V_TOTAL - 1) begin
        if(pixel_x !== 0 || pixel_y !== 0) begin
            errors = errors + 1;
            $display("FAIL B4: (%0d,%0d) -> (%0d,%0d), expected (0,0)", prev_x, prev_y, pixel_x, pixel_y);
        end
        frame_cnt = frame_cnt + 1;
    end

    prev_en = pix_en;
    prev_x = pixel_x;
    prev_y = pixel_y;

    // group C
    if(pix_en) begin
        if (pixel_x == 0) begin
            // C1：上一行數了幾個像素
            if (line_started && pix_cnt !== H_TOTAL) begin
                errors = errors + 1;
                $display("FAIL C1: line before y=%0d has %0d pixels, expected %0d", pixel_y, pix_cnt, H_TOTAL);
            end
            pix_cnt = 0;
            line_started = 1;

            // C2：上一頁數了幾行
            if (pixel_y == 0) begin
                if (frame_started && row_cnt !== V_TOTAL) begin
                    errors = errors + 1;
                    $display("FAIL C2: frame has %0d lines, expected %0d", row_cnt, V_TOTAL);
                end
                row_cnt = 0;
                frame_started = 1;
            end
            row_cnt = row_cnt + 1;
        end
        pix_cnt = pix_cnt + 1;

        if(hsync == 0) hsync_flag = 1;
        if(vsync == 0) vsync_flag = 1;
        if(hsync_flag) begin
            if(hsync == 1) begin
                if(hsync_cnt !== 96) begin
                    errors = errors + 1;
                    $display("FAIL C3: hsync low for %0d pixels (ended at x=%0d y=%0d), expected 96", hsync_cnt, pixel_x, pixel_y);
                end
                hsync_cnt = 0;
                hsync_flag = 0;
            end
            else hsync_cnt = hsync_cnt + 1;
        end
        if(vsync_flag) begin
            if(vsync == 1) begin
                if(vsync_cnt !== 2) begin
                    errors = errors + 1;
                    $display("FAIL C4: vsync low for %0d lines (ended at y=%0d), expected 2", vsync_cnt, pixel_y);
                end
                vsync_cnt = 0;
                vsync_flag = 0;
            end
            else if(pixel_x == 0) vsync_cnt = vsync_cnt + 1;
        end
    
    end
    


end

initial begin
    // group D
    //D1
    @(negedge clk);
    if (pixel_x !== 0 || pixel_y !== 0) begin
        errors = errors + 1;
        $display("FAIL D1: initial x=%0d y=%0d, expected 0 0", pixel_x, pixel_y);
    end

    //D2
    //跑 2 整頁多一點：800 × 525 × 2 個像素，每個像素 2 個 clk
    repeat (H_TOTAL * V_TOTAL * 2 * 2 + 10) @(posedge clk);
    if (frame_cnt < 2) begin
        errors = errors + 1;
        $display("FAIL D2: only %0d frames simulated", frame_cnt);
    end
    if (errors == 0) $display("ALL PASS");
    else             $display("FAIL: %0d errors", errors);
    $finish;
end
    
    









endmodule
`default_nettype wire