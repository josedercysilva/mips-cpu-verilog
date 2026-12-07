// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Modulo: lfsr_vec_gen
// Descricao: Gerador pseudo-aleatorio baseado em LFSR de 32 bits @ 50 MHz.
//            Sorteia 6 digitos validos (0..9) enquanto rst_capture esta ativo
//            quando rand_mode == 1, ou entrega DEFAULT_VEC quando rand_mode == 0.
// ============================================================================

`timescale 1ns / 1ps

module lfsr_vec_gen #(
    parameter LFSR_WIDTH  = 32,
    parameter [LFSR_WIDTH-1:0] SEED = 32'hACE1_BEEF,
    parameter [23:0] DEFAULT_VEC    = {4'd9, 4'd5, 4'd8, 4'd2, 4'd7, 4'd1}
) (
    input  wire        clk_fast,
    input  wire        rst_capture,
    input  wire        rand_mode,
    output reg  [23:0] vec_bus
);

    reg [LFSR_WIDTH-1:0] lfsr;

    initial begin
        lfsr    = SEED;
        vec_bus = DEFAULT_VEC;
    end

    wire feedback = lfsr[31] ^ lfsr[21] ^ lfsr[1] ^ lfsr[0];

    function [3:0] to_digit;
        input [3:0] n;
        begin
            to_digit = (n >= 4'd10) ? (n - 4'd10) : n;
        end
    endfunction

    wire [3:0] d0 = to_digit(lfsr[3:0]);
    wire [3:0] d1 = to_digit(lfsr[9:6]);
    wire [3:0] d2 = to_digit(lfsr[15:12]);
    wire [3:0] d3 = to_digit(lfsr[21:18]);
    wire [3:0] d4 = to_digit(lfsr[27:24]);
    wire [3:0] d5 = to_digit(lfsr[31:28]);

    always @(posedge clk_fast) begin
        if (lfsr == {LFSR_WIDTH{1'b0}}) begin
            lfsr <= SEED;
        end else begin
            lfsr <= {lfsr[LFSR_WIDTH-2:0], feedback};
        end

        if (rst_capture) begin
            vec_bus <= rand_mode ? {d0, d1, d2, d3, d4, d5} : DEFAULT_VEC;
        end
    end

endmodule
