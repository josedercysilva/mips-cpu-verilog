// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Modulo: seven_seg_decoder
// Descricao: Decodificador BCD/Hexadecimal para display de 7 segmentos + DP
//            compativel com a placa Terasic DE10-Lite ({dp, g, f, e, d, c, b, a}).
//            Por padrao ACTIVE_LOW = 1 (0 = segmento aceso, 1 = apagado).
// ============================================================================

`timescale 1ns / 1ps

module seven_seg_decoder #(
    parameter ACTIVE_LOW  = 1,
    parameter DIGIT_WIDTH = 4,
    parameter SEG_WIDTH   = 8
) (
    input  wire [DIGIT_WIDTH-1:0] digit,
    input  wire                   dp_on,
    input  wire                   blank,
    output wire [SEG_WIDTH-1:0]   seg
);

    reg [6:0] seg_raw_low;

    always @(*) begin
        if (blank) begin
            seg_raw_low = 7'b1111111;
        end else begin
            case (digit)
                4'h0: seg_raw_low = 7'b1000000;
                4'h1: seg_raw_low = 7'b1111001;
                4'h2: seg_raw_low = 7'b0100100;
                4'h3: seg_raw_low = 7'b0110000;
                4'h4: seg_raw_low = 7'b0011001;
                4'h5: seg_raw_low = 7'b0010010;
                4'h6: seg_raw_low = 7'b0000010;
                4'h7: seg_raw_low = 7'b1111000;
                4'h8: seg_raw_low = 7'b0000000;
                4'h9: seg_raw_low = 7'b0010000;
                4'hA: seg_raw_low = 7'b0001000;
                4'hB: seg_raw_low = 7'b0000011;
                4'hC: seg_raw_low = 7'b1000110;
                4'hD: seg_raw_low = 7'b0100001;
                4'hE: seg_raw_low = 7'b0000110;
                4'hF: seg_raw_low = 7'b0001110;
                default: seg_raw_low = 7'b1111111;
            endcase
        end
    end

    wire dp_bit_low = blank ? 1'b1 : ~dp_on;
    wire [SEG_WIDTH-1:0] active_low_bus = {dp_bit_low, seg_raw_low};

    assign seg = (ACTIVE_LOW != 0) ? active_low_bus : ~active_low_bus;

endmodule
