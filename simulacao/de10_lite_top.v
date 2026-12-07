// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Modulo: de10_lite_top
// Descricao: Wrapper para a placa Terasic DE10-Lite (Intel MAX 10) instanciando
//            o processador MIPS Pipeline real (src/mips_pipeline_top.v).
//            Exibe o vetor de 6 digitos (0..9) em tempo real nos 6 displays
//            HEX5..HEX0 (ou a contagem de ciclos quando SW[9] == 1) e expoe
//            telemetria de perigos/fluxo nos 10 LEDs LEDR[9:0].
// ============================================================================

`timescale 1ns / 1ps

module de10_lite_top #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter MEM_DEPTH  = 256,
    parameter INIT_FILE  = "notas/simulacao/sort_fpga.bin",
    parameter HALT_PC    = 32'h0000003C,
    parameter SORT_PC    = 32'h00000040,
    parameter SIM_MODE   = 1
) (
    input  wire       MAX10_CLK1_50,
    input  wire [1:0] KEY,
    input  wire [9:0] SW,
    output wire [9:0] LEDR,
    output wire [7:0] HEX0,
    output wire [7:0] HEX1,
    output wire [7:0] HEX2,
    output wire [7:0] HEX3,
    output wire [7:0] HEX4,
    output wire [7:0] HEX5
);

    // KEY[0] e KEY[1] na DE10-Lite sao ativo-baixo
    wire rst_btn = ~KEY[0];
    wire step_btn = ~KEY[1];
    wire run_en = SW[0];
    wire [1:0] speed_sel = SW[2:1];
    wire show_cycles = SW[9];

    // Estado de conclusao e contador de ciclos do processador
    reg        done;
    reg [19:0] cycle_count;
    reg        in_sort_phase;

    // Divisor de clock para operacao visual na placa fisica (SIM_MODE == 0)
    reg [23:0] div_cnt;
    reg        step_prev;
    wire       step_pulse = step_btn & ~step_prev;

    always @(posedge MAX10_CLK1_50 or posedge rst_btn) begin
        if (rst_btn) begin
            div_cnt   <= 24'd0;
            step_prev <= 1'b0;
        end else begin
            div_cnt   <= div_cnt + 24'd1;
            step_prev <= step_btn;
        end
    end

    reg slow_clk_en;
    always @(*) begin
        case (speed_sel)
            2'b00:   slow_clk_en = step_pulse;
            2'b01:   slow_clk_en = (div_cnt == 24'd0);         // ~3 Hz em 50 MHz
            2'b10:   slow_clk_en = (div_cnt[20:0] == 21'd0);   // ~24 Hz em 50 MHz
            default: slow_clk_en = 1'b1;                       // 50 MHz cheio
        endcase
    end

    wire raw_gate_cond = (SIM_MODE != 0) ?
        (run_en && !done && (speed_sel != 2'b00 || step_btn)) :
        (run_en && !done && slow_clk_en);

    reg clk_gate;
    always @(negedge MAX10_CLK1_50 or posedge rst_btn) begin
        if (rst_btn) begin
            clk_gate <= 1'b0;
        end else begin
            clk_gate <= raw_gate_cond;
        end
    end

    wire cpu_clk = (SIM_MODE != 0 && speed_sel == 2'b11 && run_en && !done) ?
                   MAX10_CLK1_50 : (MAX10_CLK1_50 & clk_gate);

    // Sinais do nucleo MIPS Pipeline
    wire [ADDR_WIDTH-1:0] pc;
    wire [DATA_WIDTH-1:0] instr;
    wire [DATA_WIDTH-1:0] alu_result;
    wire [DATA_WIDTH-1:0] dmem_data;
    wire                  dmem_write_enable;

    mips_pipeline_top #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(INIT_FILE)
    ) cpu_inst (
        .clk(cpu_clk),
        .reset(rst_btn),
        .pc(pc),
        .instr(instr),
        .alu_result(alu_result),
        .dmem_data(dmem_data),
        .dmem_write_enable(dmem_write_enable)
    );

    // Espelho do vetor vec[0..5] e telemetria de fluxo
    reg [3:0] vec [0:5];
    reg [5:0] dp_mask;
    reg [2:0] dp_hold [0:5];
    reg [ADDR_WIDTH-1:0] prev_pc;
    reg       pc_stalled;
    reg       pc_jumped;

    wire is_vec_write = dmem_write_enable &&
                        (alu_result[31:5] == 27'd0) &&
                        (alu_result[1:0] == 2'b00) &&
                        (alu_result[4:2] < 3'd6);

    wire [2:0] wr_idx = alu_result[4:2];

    integer k;
    always @(posedge cpu_clk or posedge rst_btn) begin
        if (rst_btn) begin
            done          <= 1'b0;
            cycle_count   <= 20'd0;
            in_sort_phase <= 1'b0;
            dp_mask       <= 6'b000000;
            prev_pc       <= 32'd0;
            pc_stalled    <= 1'b0;
            pc_jumped     <= 1'b0;
            for (k = 0; k < 6; k = k + 1) begin
                vec[k]     <= 4'd0;
                dp_hold[k] <= 3'd0;
            end
        end else begin
            if (!done) begin
                cycle_count <= cycle_count + 20'd1;
            end

            if (pc == SORT_PC) begin
                in_sort_phase <= 1'b1;
            end

            if (in_sort_phase && (pc == HALT_PC)) begin
                done <= 1'b1;
            end

            prev_pc    <= pc;
            pc_stalled <= (pc == prev_pc) && !done;
            pc_jumped  <= (pc != (prev_pc + 32'd4)) && (pc != prev_pc) && !done;

            // Atualiza temporizadores do ponto decimal (hold de 4 ciclos)
            for (k = 0; k < 6; k = k + 1) begin
                if (dp_hold[k] > 3'd0) begin
                    dp_hold[k] <= dp_hold[k] - 3'd1;
                    if (dp_hold[k] == 3'd1) begin
                        dp_mask[k] <= 1'b0;
                    end
                end
            end

            // Espelha escritas em ram[0..5]
            if (is_vec_write) begin
                vec[wr_idx] <= dmem_data[3:0];
                if (in_sort_phase) begin
                    case (wr_idx)
                        3'd0: begin dp_mask[5] <= 1'b1; dp_hold[5] <= 3'd4; end
                        3'd1: begin dp_mask[4] <= 1'b1; dp_hold[4] <= 3'd4; end
                        3'd2: begin dp_mask[3] <= 1'b1; dp_hold[3] <= 3'd4; end
                        3'd3: begin dp_mask[2] <= 1'b1; dp_hold[2] <= 3'd4; end
                        3'd4: begin dp_mask[1] <= 1'b1; dp_hold[1] <= 3'd4; end
                        3'd5: begin dp_mask[0] <= 1'b1; dp_hold[0] <= 3'd4; end
                        default: ;
                    endcase
                end
            end
        end
    end

    // Conversao decimal de cycle_count para exibicao quando SW[9] == 1
    wire [19:0] cyc_d0 = cycle_count % 20'd10;
    wire [19:0] cyc_d1 = (cycle_count / 20'd10) % 20'd10;
    wire [19:0] cyc_d2 = (cycle_count / 20'd100) % 20'd10;
    wire [19:0] cyc_d3 = (cycle_count / 20'd1000) % 20'd10;
    wire [19:0] cyc_d4 = (cycle_count / 20'd10000) % 20'd10;
    wire [19:0] cyc_d5 = (cycle_count / 20'd100000) % 20'd10;

    wire [3:0] disp5 = show_cycles ? cyc_d5[3:0] : vec[0];
    wire [3:0] disp4 = show_cycles ? cyc_d4[3:0] : vec[1];
    wire [3:0] disp3 = show_cycles ? cyc_d3[3:0] : vec[2];
    wire [3:0] disp2 = show_cycles ? cyc_d2[3:0] : vec[3];
    wire [3:0] disp1 = show_cycles ? cyc_d1[3:0] : vec[4];
    wire [3:0] disp0 = show_cycles ? cyc_d0[3:0] : vec[5];

    wire [5:0] disp_dp = show_cycles ? 6'b000000 : dp_mask;

    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex5 (
        .digit(disp5), .dp_on(disp_dp[5]), .blank(1'b0), .seg(HEX5)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex4 (
        .digit(disp4), .dp_on(disp_dp[4]), .blank(1'b0), .seg(HEX4)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex3 (
        .digit(disp3), .dp_on(disp_dp[3]), .blank(1'b0), .seg(HEX3)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex2 (
        .digit(disp2), .dp_on(disp_dp[2]), .blank(1'b0), .seg(HEX2)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex1 (
        .digit(disp1), .dp_on(disp_dp[1]), .blank(1'b0), .seg(HEX1)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex0 (
        .digit(disp0), .dp_on(disp_dp[0]), .blank(1'b0), .seg(HEX0)
    );

    // Mapeamento dos 10 LEDs vermelhos da DE10-Lite
    assign LEDR[9]   = done;
    assign LEDR[8]   = dmem_write_enable;
    assign LEDR[7]   = pc_stalled;
    assign LEDR[6]   = pc_jumped;
    assign LEDR[5]   = run_en && !done;
    assign LEDR[4:0] = pc[6:2];

endmodule
