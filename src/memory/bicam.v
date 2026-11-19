// SPDX-FileCopyrightText: 2026 CERN
// SPDX-License-Identifier: CERN-OHL-W-2.0
//
// Original Work:
// @title Binary Content Addressable Memory
// @file bicam.vhdl
// @author Alberto Perro (alberto.perro at cern.ch)
// @date 15-10-2024
// @version 0.1
//
// Translated / Ported to (System)Verilog by:
// Copyright (c) 2026 MrAbhi19
// @date 10-11-2026 Ported to Verilog
// @note Ported from the upstream Colibri commit: 3fa784121ccea86d9e65b2e0dc08d2a3327f5f2f
// Derived work under CERN-OHL-W-2.0
//=================================================================================
//
// @details
// This entity implements a simple binary content addressable memory.
// Write: when `wrreq` is asserted and the cam is not `full`, `data` is sampled and written onto the cam.
//        Writing takes one clock cycle, busy is asserted and no input is sampled.
// Clear: same as a write operation, but the `clear` signal is also asserted with `wrreq`.
//        The matched word is deleted and in the next clock cycle the old address is put in the `addr` line.
// Read: when `rdreq` is asserted, `data` is sampled and the cam is searched for a match.
//       If a match is found, the address is put on `addr` and `match` is asserted in the next clock cycle.
//=======================================================================================

module bicam #(
    // words
    parameter g_N_WORDS = 10,
    // data word size
    parameter g_DATA_WIDTH = 8
)(
    input  logic clk_i,     // clock
    input  logic reset_i,   // reset
    input  logic rdreq_i,   // read request
    input  logic wrreq_i,   // write request
    input  logic clear_i,   // clear word

    input  logic [g_DATA_WIDTH-1:0]      data_i,    // data to write/search
    output logic                         full_o,    // cam address space is full
    output logic                         busy_o,    // cam is busy writing
    output logic                         match_o,   // match data
    output logic [$clog2(g_N_WORDS)-1:0] addr_o     // address written or read
);

    logic [g_DATA_WIDTH-1:0] cam[0:g_N_WORDS-1];

    typedef struct packed {
        logic [g_N_WORDS-1:0] used_vec;
        logic [$clog2(g_N_WORDS)-1:0] addr;
        logic [g_DATA_WIDTH-1:0] data;
        logic match;
        logic write;
    } sig_t;

    localparam sig_t c_SIG_INIT = '{
        used_vec : '0,
        addr     : '0,
        data     : '0,
        match    : 1'b0,
        write    : 1'b0
    };

    sig_t rreg;
    sig_t rcmb;

    function automatic int unsigned find_first(
        input int unsigned        len,
        input logic [g_N_WORDS-1:0] vec
    );
        for (int i = 0; i < len; i++) begin
            if (vec[i] == 1'b0)
                return i;
        end
        return 0;
    endfunction

    always_ff @(posedge clk_i) begin
        rreg <= rcmb;
    end

    always_comb begin
        automatic sig_t v_int;
        v_int = rreg;

        v_int.match = 1'b0;
        v_int.addr  = '0;
        v_int.write = 1'b0;

        if (reset_i) begin
            v_int.used_vec = '0;
            v_int.data     = '0;
        end else begin

            if (rreg.write) begin
                v_int.write = 1'b0;
                v_int.addr  = '0;
                v_int.used_vec[rreg.addr] = 1'b1;
            end else if (wrreq_i && clear_i) begin
                for (int i = 0; i < g_N_WORDS; i = i + 1) begin
                    if (rreg.used_vec[i] && cam[i] == data_i) begin
                        v_int.match = 1'b1;
                        v_int.used_vec[i] = 1'b0;
                        v_int.addr = i;
                    end
                end
            end else if (wrreq_i && !full_o) begin
                if (rreg.used_vec == '0) begin
                    v_int.addr = '0;
                end else begin
                    v_int.addr = find_first(g_N_WORDS, rreg.used_vec);
                end

                v_int.data = data_i;
                v_int.write = 1'b1;

            end else if (rdreq_i) begin
                for (int i = 0; i < g_N_WORDS; i = i + 1) begin
                    if (rreg.used_vec[i] && cam[i] == data_i) begin
                        v_int.match = 1'b1;
                        v_int.addr = i;
                    end
                end
            end
        end

        rcmb = v_int;
    end

    assign full_o = &rreg.used_vec;
    assign addr_o = rreg.addr;
    assign busy_o = rreg.write;
    assign match_o = rreg.match;

    always_ff @(posedge clk_i) begin
        if (rreg.write) begin
            cam[rreg.addr] <= rreg.data;
        end
    end

endmodule





