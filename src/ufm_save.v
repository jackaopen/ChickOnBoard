`default_nettype none

module ufm_save (
    input  wire        clk,
    input  wire        save_req,
    input  wire [1:0]  state,
    input  wire [11:0] age,
    input  wire        bad_care,
    input  wire [3:0]  hunger,
    input  wire [3:0]  happy,
    input  wire        has_poop,
    output reg         load_valid    = 1'b0,
    output reg  [1:0]  load_state    = 2'd0,
    output reg  [11:0] load_age      = 12'd0,
    output reg         load_bad_care = 1'b0,
    output reg  [3:0]  load_hunger   = 4'd0,
    output reg  [3:0]  load_happy    = 4'd0,
    output reg         load_poop     = 1'b0,
    output reg         ufm_busy      = 1'b0
);

    localparam [7:0] MAGIC = 8'hA5;

    localparam [31:0] CMD_UNLOCK = 32'hFF7F_FFFF,
                      CMD_ERASE  = 32'hFF1F_FFFF,
                      CMD_LOCK   = 32'hFFFF_FFFF;

    localparam [3:0] S_READ        = 4'd0,
                     S_READ_WAIT   = 4'd1,
                     S_IDLE        = 4'd2,
                     S_UNLOCK      = 4'd3,
                     S_ERASE       = 4'd4,
                     S_ERASE_BEGIN = 4'd5,
                     S_ERASE_WAIT  = 4'd6,
                     S_WRITE       = 4'd7,
                     S_WRITE_WAIT  = 4'd8,
                     S_LOCK        = 4'd9;

    reg  [3:0]  step = S_READ;
    reg  [31:0] word = 32'd0;

    wire [31:0] csr_readdata, data_readdata;
    wire        data_waitrequest, data_readdatavalid;
    wire [1:0]  flash_busy = csr_readdata[1:0];
    wire        erase_ok   = csr_readdata[4];

    wire        csr_write = (step == S_UNLOCK) || (step == S_ERASE) || (step == S_LOCK);
    wire [31:0] csr_cmd   = (step == S_UNLOCK) ? CMD_UNLOCK :
                            (step == S_ERASE)  ? CMD_ERASE  : CMD_LOCK;

    ufm_flash u_flash (
        .clk_clk(clk), .reset_reset_n(1'b1),
        .csr_address(csr_write),
        .csr_read(!csr_write), .csr_readdata(csr_readdata),
        .csr_write(csr_write), .csr_writedata(csr_cmd),
        .data_address(14'd0), .data_burstcount(2'd1),
        .data_read(step == S_READ), .data_readdata(data_readdata),
        .data_write(step == S_WRITE), .data_writedata(word),
        .data_waitrequest(data_waitrequest), .data_readdatavalid(data_readdatavalid));

    always @(posedge clk) begin
        load_valid <= 1'b0;

        case (step)
            S_READ:      if (!data_waitrequest) step <= S_READ_WAIT;
            S_READ_WAIT: if (data_readdatavalid) begin
                if (data_readdata[31:24] == MAGIC) begin
                    load_valid <= 1'b1;
                    {load_age, load_bad_care, load_poop,
                     load_happy, load_hunger, load_state} <= data_readdata[23:0];
                end
                step <= S_IDLE;
            end

            S_IDLE: if (save_req) begin
                word     <= {MAGIC, age, bad_care, has_poop, happy, hunger, state};
                ufm_busy <= 1'b1;
                step     <= S_UNLOCK;
            end
            S_UNLOCK:      step <= S_ERASE;
            S_ERASE:       step <= S_ERASE_BEGIN;
            S_ERASE_BEGIN: if (flash_busy == 2'd1) step <= S_ERASE_WAIT;
            S_ERASE_WAIT:  if (flash_busy == 2'd0) step <= erase_ok ? S_WRITE : S_LOCK;
            S_WRITE:       if (!data_waitrequest)  step <= S_WRITE_WAIT;
            S_WRITE_WAIT:  if (flash_busy == 2'd0) step <= S_LOCK;
            S_LOCK: begin
                ufm_busy <= 1'b0;
                step     <= S_IDLE;
            end
            default: step <= S_IDLE;
        endcase
    end

endmodule

`default_nettype wire
