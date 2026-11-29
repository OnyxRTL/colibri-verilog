// Original Work:
// @title Single Clock FIFO
// @file fifo.vhdl
// @author Alberto Perro (alberto.perro at cern.ch)
// @date 14-11-2023
// @date 13-05-2024
// @version 0.2
//
// @details
// 0.2 add first word fall through (lookahead, streaming)
// 0.1 initial release
//
// SPDX-FileCopyrightText: 2026 CERN
// SPDX-License-Identifier: CERN-OHL-W-2.0
//===============================================================================
// Translated / Ported to Verilog by:
// Copyright (c) 2026 MrAbhi19
// @date 29-11-2026 Ported to Verilog
// @note Ported from the upstream Colibri commit: 3fa784121ccea86d9e65b2e0dc08d2a3327f5f2f
// Derived work under CERN-OHL-W-2.0
//===============================================================================

module fifo #(
    // numberof words to store
    parameter g_NUM_WORDS = 4,
    // size of input words in bits
    parameter g_INPUT_WIDTH = 8,
    // size of output words in bits
    parameter g_OUTPUT_WIDTH = g_INPUT_WIDTH,
    // enable first word fall through (or looahead, or streamin)
    parameter g_ENABLE_FWFT = 0
)(
    input                          clk_i,   // common clock
    input                          reset_i, // reset
    input  [g_INPUT_WIDTH-1:0]     data_i,  // input data
    input                          wrreq_i, // write request
    input                          rdreq_i, // read request
    output [g_OUTPUT_WIDTH-1:0]    q_o,     // output data
    output [$clog2(g_NUM_WORDS):0] usedw_o, // used words
    output                         empty_o, // empty signal
    output                         full_o   // full signal
);

    // Width in bits of the words stored in the FIFO
    localparam c_FIFO_WIDTH = g_INPUT_WIDTH > g_OUTPUT_WIDTH ? g_INPUT_WIDTH : g_OUTPUT_WIDTH;

    // FIFO memory storage
    reg [c_FIFO_WIDTH-1:0] v_memory [0:g_NUM_WORDS-1];

    // write interface signals
    wire [c_FIFO_WIDTH-1:0] data_in;
    wire                    wrreq;
    wire                    full;

    // read interface signals
    reg [c_FIFO_WIDTH-1:0] data_out;
    wire                   rdreq;
    wire                   empty;

    // memory pointers
    reg [$clog2(g_NUM_WORDS)-1:0] wr_ptr    = 0;
    reg [$clog2(g_NUM_WORDS)-1:0] rd_ptr    = 0;
    reg [$clog2(g_NUM_WORDS):0]   int_usedw = 0;

    // internal signals (used in generate)
    wire int_rdreq;
    wire int_empty;

    // internal request with overflow safety
    wire wr_safe;
    wire rd_safe;

//=====================================================================
//  Input width conversion
//=====================================================================

    generate
        if (g_INPUT_WIDTH < g_OUTPUT_WIDTH) begin : gen_up_conversion
            wire gbx_ready;

            gearbox #(
                .g_INPUT_WIDTH  (g_INPUT_WIDTH),
                .g_OUTPUT_WIDTH (g_OUTPUT_WIDTH)
            ) gearbox_inst (
                .clk_i       (clk_i),
                .reset_i     (reset_i),
                .snk_data_i  (data_i),
                .snk_valid_i (wrreq_i),
                .snk_ready_o (gbx_ready),
                .src_data_o  (data_in),
                .src_valid_o (wrreq),
                .src_ready_i (~full)
            );

            assign full_o = ~gbx_ready;
        end else begin : gen_no_up_conversion
            assign data_in = data_i;
            assign wrreq   = wrreq_i;
            assign full_o  = full;
        end
    endgenerate

//=====================================================================
//  FIFO logic
//=====================================================================

    // overflow safety
    assign wr_safe = wrreq & ~full;

    // keep count of used words
    always @(posedge clk_i) begin : proc_used_words
        if (reset_i) begin
            int_usedw <= 0;
        end else begin
            if (wr_safe && ~rd_safe) begin
                int_usedw <= int_usedw + 1;
            end else if (~wr_safe && rd_safe) begin
                int_usedw <= int_usedw - 1;
            end
        end
    end

    // drive full and empty signals
    assign full      = (int_usedw == g_NUM_WORDS) ? 1'b1 : 1'b0;
    assign int_empty = (int_usedw == 0)           ? 1'b1 : 1'b0;
    assign usedw_o   = int_usedw;

    // write pointer logic
    always @(posedge clk_i) begin: proc_write_ptr
        if (reset_i) begin
            wr_ptr <= 0;
        end else begin
            if (wr_safe) begin
                if (wr_ptr == g_NUM_WORDS - 1) begin
                    wr_ptr <= 0;
                end else begin
                    wr_ptr <= wr_ptr + 1;
                end
            end
        end
    end

    // read pointer logic
    always @(posedge clk_i) begin: proc_read_ptr
        if (reset_i) begin
            rd_ptr <= 0;
        end else begin
            if (rd_safe) begin
                if (rd_ptr == g_NUM_WORDS - 1) begin
                    rd_ptr <= 0;
                end else begin
                    rd_ptr <= rd_ptr + 1;
                end
            end
        end
    end

    // read from and write to the FIFO memory
    always @(posedge clk_i) begin : proc_memory
        if (~reset_i && wr_safe) begin
            v_memory[wr_ptr] <= data_in;
        end

        if (~reset_i && rd_safe) begin
            if (wr_safe && (wr_ptr == rd_ptr)) begin
                data_out <= data_in;
            end else begin
                data_out <= v_memory[rd_ptr];
            end
        end
    end

//=====================================================================
//  First word fall through logic (enabled also in case of output width conversion)
//=====================================================================

    reg reg_valid;
    reg cmb_valid;
    reg cmb_rdreq;

    generate
        if (g_ENABLE_FWFT || (g_INPUT_WIDTH > g_OUTPUT_WIDTH)) begin : gen_stream_fifo

            always @(*) begin : proc_fifo_stream_cmb
                reg v_valid;

                v_valid = reg_valid;

                if (rdreq && reg_valid) begin
                    v_valid = 1'b0;
                end

                if ((~int_empty | wrreq) && ~v_valid) begin
                    cmb_rdreq = 1'b1;
                    v_valid   = 1'b1;
                end else begin
                    cmb_rdreq = 1'b0;
                end

                if (reset_i) begin
                    v_valid = 1'b0;
                end

                cmb_valid = v_valid;
            end

            always @(posedge clk_i) begin
                reg_valid <= cmb_valid;
            end

            assign int_rdreq = cmb_rdreq;
            assign empty     = ~reg_valid;
            assign rd_safe   = int_rdreq;

        end else begin : gen_no_stream_fifo
            assign int_rdreq = rdreq;
            assign empty = int_empty;
            assign rd_safe = int_rdreq & ~int_empty;

        end
    endgenerate

//=====================================================================
//  Output width conversion
//=====================================================================

    generate
        if (g_INPUT_WIDTH > g_OUTPUT_WIDTH) begin: gen_down_conversion
            wire                      gbx_valid;
            wire [g_OUTPUT_WIDTH-1:0] gbx_data_out;

            gearbox #(
                .g_INPUT_WIDTH  (g_INPUT_WIDTH),
                .g_OUTPUT_WIDTH (g_OUTPUT_WIDTH)
            ) gearbox_inst (
                .clk_i       (clk_i),
                .reset_i     (reset_i),
                .snk_data_i  (data_out),
                .snk_valid_i (~empty),
                .snk_ready_o (rdreq),
                .src_data_o  (gbx_data_out),
                .src_valid_o (gbx_valid),
                .src_ready_i (rdreq_i)
            );

            assign empty_o = ~gbx_valid;

            // generate additional output delay in case first word fall through is disbaled
            if (g_ENABLE_FWFT) begin: gen_output_delay
                assign q_o = gbx_data_out;
            end else begin : gen_output_reg
                reg [g_OUTPUT_WIDTH-1:0] q_dly;

                always @(posedge clk_i) begin
                    q_dly <= gbx_data_out;
                end

                assign q_o = q_dly;
            end

        end else begin: gen_no_down_conversion
            assign q_o = data_out;
            assign empty_o = empty;
            assign rdreq = rdreq_i;
        end
    endgenerate

endmodule
