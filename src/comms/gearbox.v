// Original Work:
// @title Single Clock Gearbox
// @file gearbox.vhdl
// @author Alberto Perro (alberto.perro at cern.ch)
// @date 12-06-2024
// @version 0.3
//
// @details
// 0.3 reduced use of resources
// 0.2 generalizing the data widths (unify `gearbox_up` and `_down`)
// 0.1 initial release
//
// SPDX-FileCopyrightText: 2026 CERN
// SPDX-License-Identifier: CERN-OHL-W-2.0
//===============================================================================
// Translated / Ported to Verilog by:
// Copyright (c) 2026 MrAbhi19
// @date 28-11-2026 Ported to Verilog
// @note Ported from the upstream Colibri commit: 3fa784121ccea86d9e65b2e0dc08d2a3327f5f2f
// Derived work under CERN-OHL-W-2.0
//===============================================================================

module gearbox #(
    // input data width
    parameter g_INPUT_WIDTH  = 16,
    // output data width
    parameter g_OUTPUT_WIDTH = 16
)(
    input  wire                      clk_i,
    input  wire                      reset_i,

    input  wire [g_INPUT_WIDTH-1:0]  snk_data_i,
    input  wire                      snk_valid_i,
    output wire                      snk_ready_o,

    output wire [g_OUTPUT_WIDTH-1:0] src_data_o,
    output wire                      src_valid_o,
    input  wire                      src_ready_i
);

    // Buffer size in bits (sufficiently big for optimal throughput)
    localparam max        = (g_OUTPUT_WIDTH > g_INPUT_WIDTH) ? g_OUTPUT_WIDTH : g_INPUT_WIDTH;
    localparam min        = (g_OUTPUT_WIDTH > g_INPUT_WIDTH) ? g_INPUT_WIDTH  : g_OUTPUT_WIDTH;
    localparam c_BUF_SIZE = 2 * max + min;

    reg  [c_BUF_SIZE-1:0]     buf_data;
    wire                      empty;
    wire                      full;
    integer                   usedb;
    integer                   v_used;
    integer                   i;

    reg                       cmb_valid;
    reg                       reg_valid;
    reg                       v_valid;
    reg                       int_ready;
    reg  [g_OUTPUT_WIDTH-1:0] int_data;

    assign snk_ready_o = (~full) & (~reset_i);
    assign full        = (usedb > (c_BUF_SIZE - g_INPUT_WIDTH)) ? 1'b1 : 1'b0;
    assign empty       = (usedb < g_OUTPUT_WIDTH)               ? 1'b1 : 1'b0;

    // pointer logic
    always @(posedge clk_i) begin : proc_ptr
        if (reset_i) begin
            usedb <= 0;
        end else begin
            v_used = usedb;
            if (snk_valid_i && ~full) begin
                v_used = v_used + g_INPUT_WIDTH;
            end

            if (~empty && int_ready) begin
                v_used = v_used - g_OUTPUT_WIDTH;
            end
            usedb <= v_used;
        end
    end

    // writing data to buffer
    always @(posedge clk_i) begin : proc_wr_data
        if (~reset_i && snk_valid_i && ~full) begin
            buf_data <= {buf_data[c_BUF_SIZE-1-g_INPUT_WIDTH:0], snk_data_i};
        end
    end

    // reading data from buffer
    always @(posedge clk_i) begin : proc_rd_data
        if (~reset_i && ~empty && int_ready) begin
            for (i = g_OUTPUT_WIDTH; i <= c_BUF_SIZE; i = i + 1) begin
                if (i == usedb) begin
                    int_data <= buf_data[i-1 -: g_OUTPUT_WIDTH];
                end
            end
        end
    end

    // streaming buffer
    always @(*) begin : proc_buffer
        v_valid = reg_valid;

        if (src_ready_i && reg_valid) begin
            v_valid = 1'b0;
        end

        if (~empty && ~v_valid) begin
            int_ready = 1'b1;
            v_valid   = 1'b1;
        end else begin
            int_ready = 1'b0;
        end

        if (reset_i) begin
            v_valid = 1'b0;
        end

        cmb_valid = v_valid;
    end

    always @(posedge clk_i) begin
        if (reset_i) begin
            reg_valid <= 1'b0;
        end else begin
            reg_valid <= cmb_valid;
        end
    end

    assign src_valid_o = reg_valid;
    assign src_data_o  = reg_valid ? int_data : {g_OUTPUT_WIDTH{1'b0}};

endmodule
