`timescale 1ns/1ps
`default_nettype none

module ufm_flash (
    input  wire        clk_clk,
    input  wire        reset_reset_n,
    input  wire        csr_address,
    input  wire        csr_read,
    input  wire [31:0] csr_writedata,
    input  wire        csr_write,
    output wire [31:0] csr_readdata,
    input  wire [13:0] data_address,
    input  wire        data_read,
    input  wire [31:0] data_writedata,
    input  wire        data_write,
    output reg  [31:0] data_readdata      = 32'hFFFF_FFFF,
    output wire        data_waitrequest,
    output reg         data_readdatavalid = 1'b0,
    input  wire [1:0]  data_burstcount
);
    reg [31:0] word       = 32'hFFFF_FFFF;
    reg        fail_erase = 1'b0;
    reg [31:0] log        = 32'd0;
    integer    misuse     = 0;

    reg        locked = 1'b1, erase_ok = 1'b0, write_ok = 1'b0;
    reg [1:0]  status = 2'd0;
    integer    erase_t = 0, data_t = 0, valid_t = 0;
    reg [31:0] first_data;

    reg csr_was_control = 1'b0;
    assign csr_readdata = csr_was_control ? 32'hFFFF_FFFF
                        : {27'h7FF_FFFF, erase_ok, write_ok, 1'b1, status};
    assign data_waitrequest = (data_read || data_write) && data_t != 1;

    always @(posedge clk_clk) begin
        if (csr_read) csr_was_control <= csr_address;

        if (csr_write && csr_address) begin
            locked <= csr_writedata[23];
            if (csr_writedata[22:0] != 23'h7F_FFFF) begin
                log <= {log[27:0], 4'd2};
                erase_t <= 50;
                if (locked || status != 0 || csr_writedata[22:20] != 3'd1)
                    misuse = misuse + 1;
            end else
                log <= {log[27:0], csr_writedata[23] ? 4'd4 : 4'd1};
        end

        if (erase_t != 0) begin
            erase_t <= erase_t - 1;
            if (erase_t == 48) status <= 2'd1;
            if (erase_t == 1) begin
                status   <= 2'd0;
                erase_ok <= !fail_erase;
                if (!fail_erase) word <= 32'hFFFF_FFFF;
            end
        end

        data_readdatavalid <= (valid_t == 1);
        if (valid_t != 0) valid_t <= valid_t - 1;
        if (data_read || data_write) begin
            if (data_address != 0 || data_burstcount != 1 || erase_t != 0)
                misuse = misuse + 1;
            if (data_t == 0) begin
                data_t     <= 20;
                first_data <= data_writedata;
                status     <= data_write ? 2'd2 : 2'd3;
            end else begin
                data_t <= data_t - 1;
                if (data_write && data_writedata !== first_data) misuse = misuse + 1;
                if (data_t == 1) begin
                    status <= 2'd0;
                    if (data_read) begin
                        data_readdata <= word;
                        valid_t       <= 4;
                    end else begin
                        log      <= {log[27:0], 4'd3};
                        write_ok <= !locked;
                        if (locked) misuse = misuse + 1;
                        else        word <= word & data_writedata;
                    end
                end
            end
        end
    end
endmodule

`default_nettype wire
