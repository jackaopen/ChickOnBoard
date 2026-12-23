//讓 FPGA 讀取圖庫

`default_nettype none
module sprite_rom(
    input wire clk,
    input wire [3:0] sprite_id,
    input wire [3:0] row,
    input wire [3:0] col,
    
    

    output reg [11:0] color
    
);
    wire [11:0] addr;
    assign addr = {sprite_id, row, col};

    // ROM memory
    reg [11:0] rom [0:4095];

    // Load memory data
    initial begin
        $readmemh("assets/sprites.hex", rom);
    end

    // Synchronous ROM read
    always @(posedge clk) begin
        color <= rom[addr];
    end

endmodule

`default_nettype wire