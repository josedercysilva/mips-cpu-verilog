// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Testbench: tb_de10_lite_top
// Descricao: Valida a Fase 2 (Wrapper fisico de producao de10_lite_top):
//            0) Boot automatico com Power-On Reset (POR) sem pressionar KEY[0]
//            1) Preview no Pause (SW[0]=0) e modo BCD zerado (SW[9]=1)
//            2) Modo Passo a Passo (SW[2:1]=2'b00) via KEY[1] (5 ciclos)
//            3) Ordenacao padrao completa (SW[3]=0, 25 MHz): DP de swap,
//               LEDR[7] (stall), LEDR[6] (flush), LEDR[9] (DONE) e BCD
//            4) Modo Aleatorio LFSR (SW[3]=1, 2 rodadas em 2'b10 e 2'b11):
//               intervalo 0..9, ordenacao e preservacao de histograma
// ============================================================================

`timescale 1ns / 1ps

module tb_de10_lite_top;

    reg        MAX10_CLK1_50;
    reg  [1:0] KEY;
    reg  [9:0] SW;
    wire [9:0] LEDR;
    wire [7:0] HEX0;
    wire [7:0] HEX1;
    wire [7:0] HEX2;
    wire [7:0] HEX3;
    wire [7:0] HEX4;
    wire [7:0] HEX5;

    de10_lite_top #(
        .DATA_WIDTH(32),
        .ADDR_WIDTH(32),
        .MEM_DEPTH(256),
        .INIT_FILE("fpga/sort_fpga_soc.bin"),
        .MMIO_BASE_ADDR(32'h000003E0),
        .HALT_WORD(8'd15),
        .SORT_WORD(8'd16),
        .SIM_MODE(1),
        .DEBOUNCE_BITS(20),
        .DIV_WIDTH(23)
    ) dut (
        .MAX10_CLK1_50(MAX10_CLK1_50),
        .KEY(KEY),
        .SW(SW),
        .LEDR(LEDR),
        .HEX0(HEX0),
        .HEX1(HEX1),
        .HEX2(HEX2),
        .HEX3(HEX3),
        .HEX4(HEX4),
        .HEX5(HEX5)
    );

    // 50 MHz (periodo 20 ns)
    always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50;

    integer errors;

    function [3:0] decode_hex;
        input [7:0] seg;
        begin
            case (seg[6:0])
                7'b1000000: decode_hex = 4'd0;
                7'b1111001: decode_hex = 4'd1;
                7'b0100100: decode_hex = 4'd2;
                7'b0110000: decode_hex = 4'd3;
                7'b0011001: decode_hex = 4'd4;
                7'b0010010: decode_hex = 4'd5;
                7'b0000010: decode_hex = 4'd6;
                7'b1111000: decode_hex = 4'd7;
                7'b0000000: decode_hex = 4'd8;
                7'b0010000: decode_hex = 4'd9;
                7'b1111111: decode_hex = 4'hE; // blank
                default:    decode_hex = 4'hF; // invalido
            endcase
        end
    endfunction

    task wait_50m;
        input integer cycles;
        begin
            repeat (cycles) @(posedge MAX10_CLK1_50);
            #1;
        end
    endtask

    task apply_sw;
        input [9:0] sw_val;
        begin
            SW = sw_val;
            wait_50m(12);
        end
    endtask

    task press_reset;
        begin
            KEY[0] = 1'b0;
            wait_50m(12);
            KEY[0] = 1'b1;
            wait_50m(12);
        end
    endtask

    task click_step;
        begin
            KEY[1] = 1'b0;
            wait_50m(12);
            KEY[1] = 1'b1;
            wait_50m(12);
        end
    endtask

    task run_rand_round;
        input integer round_id;
        input [1:0]   speed_bits;
        input integer extra_wait;
        output [23:0] captured_vec;
        reg [3:0] init_d [0:5];
        reg [3:0] final_d [0:5];
        integer   hist_in [0:9];
        integer   hist_out [0:9];
        integer   k;
        integer   ticks;
        begin
            apply_sw({1'b0, 5'd0, 1'b1, speed_bits, 1'b0}); // Pause + SW[3]=1
            wait_50m(extra_wait);
            press_reset();

            init_d[0] = decode_hex(HEX5);
            init_d[1] = decode_hex(HEX4);
            init_d[2] = decode_hex(HEX3);
            init_d[3] = decode_hex(HEX2);
            init_d[4] = decode_hex(HEX1);
            init_d[5] = decode_hex(HEX0);
            captured_vec = {init_d[0], init_d[1], init_d[2], init_d[3], init_d[4], init_d[5]};

            for (k = 0; k < 6; k = k + 1) begin
                if (init_d[k] > 4'd9) begin
                    $display("[FALHA LFSR R%0d] Digito inicial invalido no display: d[%0d]=%0h",
                             round_id, k, init_d[k]);
                    errors = errors + 1;
                end
            end

            // Libera execucao (SW[0]=1)
            apply_sw({1'b0, 5'd0, 1'b1, speed_bits, 1'b1});

            ticks = 0;
            while (!LEDR[9] && (ticks < 15000)) begin
                @(posedge MAX10_CLK1_50);
                #1;
                ticks = ticks + 1;
            end

            if (!LEDR[9]) begin
                $display("[FALHA LFSR R%0d] Timeout antes de LEDR[9] (DONE)", round_id);
                errors = errors + 1;
            end

            wait_50m(10);
            final_d[0] = decode_hex(HEX5);
            final_d[1] = decode_hex(HEX4);
            final_d[2] = decode_hex(HEX3);
            final_d[3] = decode_hex(HEX2);
            final_d[4] = decode_hex(HEX1);
            final_d[5] = decode_hex(HEX0);

            for (k = 0; k < 10; k = k + 1) begin
                hist_in[k]  = 0;
                hist_out[k] = 0;
            end

            for (k = 0; k < 6; k = k + 1) begin
                if (init_d[k] <= 4'd9) hist_in[init_d[k]] = hist_in[init_d[k]] + 1;
                if (final_d[k] <= 4'd9) hist_out[final_d[k]] = hist_out[final_d[k]] + 1;
                else begin
                    $display("[FALHA LFSR R%0d] Digito final invalido: d[%0d]=%0h",
                             round_id, k, final_d[k]);
                    errors = errors + 1;
                end
            end

            for (k = 0; k < 5; k = k + 1) begin
                if (final_d[k] > final_d[k + 1]) begin
                    $display("[FALHA LFSR R%0d] Vetor nao ordenado: %0d > %0d",
                             round_id, final_d[k], final_d[k + 1]);
                    errors = errors + 1;
                end
            end

            for (k = 0; k < 10; k = k + 1) begin
                if (hist_in[k] !== hist_out[k]) begin
                    $display("[FALHA LFSR R%0d] Histograma divergente digito %0d (%0d vs %0d)",
                             round_id, k, hist_in[k], hist_out[k]);
                    errors = errors + 1;
                end
            end

            $display("  [C4 R%0d | speed=%b] [%0d %0d %0d %0d %0d %0d] -> [%0d %0d %0d %0d %0d %0d] (50MHz ticks=%0d)",
                     round_id, speed_bits,
                     init_d[0], init_d[1], init_d[2], init_d[3], init_d[4], init_d[5],
                     final_d[0], final_d[1], final_d[2], final_d[3], final_d[4], final_d[5],
                     ticks);
        end
    endtask

    integer ticks;
    integer total_bcd;
    reg     dp_seen;
    reg     stall_seen;
    reg     flush_seen;
    reg [23:0] rand_v1;
    reg [23:0] rand_v2;

    initial begin
        $dumpfile("fpga/tb_de10_lite_top.vcd");
        $dumpvars(0, tb_de10_lite_top);

        MAX10_CLK1_50 = 1'b0;
        KEY           = 2'b11;
        SW            = 10'd0;
        errors        = 0;

        $display("============================================================================");
        $display("  FASE 2 — Validacao Wrapper Fisico DE10-Lite (de10_lite_top, SIM_MODE=1)  ");
        $display("============================================================================");

        // --------------------------------------------------------------------
        // Cenario 0: Boot POR automatico sem apertar KEY[0]
        // --------------------------------------------------------------------
        wait_50m(25);
        if (dut.por_rst !== 1'b0) begin
            $display("[FALHA C0] por_rst nao baixou apos 25 ciclos: %b", dut.por_rst);
            errors = errors + 1;
        end
        if (dut.soc_inst.reg_file_inst.registers[29] !== 32'd256) begin
            $display("[FALHA C0] $sp nao inicializado via POR: %0d (esperado 256)",
                     dut.soc_inst.reg_file_inst.registers[29]);
            errors = errors + 1;
        end
        if (dut.soc_inst.pc !== 32'd0) begin
            $display("[FALHA C0] pc nao zerado via POR: 0x%08h", dut.soc_inst.pc);
            errors = errors + 1;
        end
        if ({decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
             decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0)} !== 24'h958271) begin
            $display("[FALHA C0] Displays no boot POR incorretos: %0h%0h%0h%0h%0h%0h",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0));
            errors = errors + 1;
        end
        if (LEDR[9] !== 1'b0) begin
            $display("[FALHA C0] LEDR[9] esperado 0 no boot POR");
            errors = errors + 1;
        end
        $display("  [C0 | BOOT POR     ] Sem KEY[0]: $sp=256, pc=0, HEX=[9 5 8 2 7 1] OK");

        // --------------------------------------------------------------------
        // Cenario 1: Preview no Pause (SW[0]=0, SW[3]=0) e BCD zerado (SW[9]=1)
        // --------------------------------------------------------------------
        apply_sw(10'b00_0000_0000);
        press_reset();

        if ({decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
             decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0)} !== 24'h958271) begin
            $display("[FALHA C1] Preview no Pause incorreto: %0h%0h%0h%0h%0h%0h",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0));
            errors = errors + 1;
        end
        if (LEDR[9] !== 1'b0 || LEDR[5] !== 1'b0) begin
            $display("[FALHA C1] LEDR[9]=%b LEDR[5]=%b esperados 0 em Pause", LEDR[9], LEDR[5]);
            errors = errors + 1;
        end

        apply_sw(10'b10_0000_0000); // SW[9]=1 (BCD)
        if ({decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
             decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0)} !== 24'hEEEEE0) begin
            $display("[FALHA C1] BCD zerado incorreto: %0h%0h%0h%0h%0h%0h",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0));
            errors = errors + 1;
        end
        $display("  [C1 | PREVIEW PAUSE] HEX=[9 5 8 2 7 1] e BCD=0 OK");

        // --------------------------------------------------------------------
        // Cenario 2: Passo a Passo (SW[0]=1, SW[2:1]=2'b00, 5 cliques KEY[1])
        // --------------------------------------------------------------------
        apply_sw(10'b10_0000_0001); // SW[9]=1, SW[2:1]=00, SW[0]=1
        repeat (5) click_step();
        if ({decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
             decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0)} !== 24'hEEEEE5) begin
            $display("[FALHA C2] Passo a passo 5 cliques esperava BCD=5, obteve %0h%0h%0h%0h%0h%0h",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0));
            errors = errors + 1;
        end
        $display("  [C2 | STEP KEY[1]  ] 5 cliques -> BCD=5 OK");

        // --------------------------------------------------------------------
        // Cenario 3: Ordenacao Padrao Completa (SW[3]=0, SW[2:1]=2'b11)
        // --------------------------------------------------------------------
        apply_sw(10'b00_0000_0000);
        press_reset();
        apply_sw(10'b00_0000_0111); // SW[2:1]=11, SW[0]=1

        dp_seen    = 1'b0;
        stall_seen = 1'b0;
        flush_seen = 1'b0;
        ticks      = 0;

        while (!LEDR[9] && (ticks < 4000)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            ticks = ticks + 1;
            if ((~HEX5[7]) || (~HEX4[7]) || (~HEX3[7]) ||
                (~HEX2[7]) || (~HEX1[7]) || (~HEX0[7])) dp_seen = 1'b1;
            if (LEDR[7]) stall_seen = 1'b1;
            if (LEDR[6]) flush_seen = 1'b1;
        end

        if (!LEDR[9]) begin
            $display("[FALHA C3] Timeout antes de LEDR[9] (DONE)");
            errors = errors + 1;
        end
        if (!dp_seen) begin
            $display("[FALHA C3] DP de destaque de swap nao acendeu");
            errors = errors + 1;
        end
        if (!stall_seen || !flush_seen) begin
            $display("[FALHA C3] Telemetria ausente: stall_seen=%b flush_seen=%b", stall_seen, flush_seen);
            errors = errors + 1;
        end

        wait_50m(12);
        if ({decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
             decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0)} !== 24'h125789) begin
            $display("[FALHA C3] Vetor final esperado [1 2 5 7 8 9], obteve %0h%0h%0h%0h%0h%0h",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0));
            errors = errors + 1;
        end

        // Confere contagem BCD em SW[9]=1
        apply_sw(10'b10_0000_0111);
        total_bcd = (dut.bcd5 * 100000) + (dut.bcd4 * 10000) + (dut.bcd3 * 1000) +
                    (dut.bcd2 * 100)    + (dut.bcd1 * 10)    + dut.bcd0;

        if ((total_bcd < 300) || (total_bcd > 600)) begin
            $display("[FALHA C3] Contagem de ciclos fora da faixa esperada: %0d", total_bcd);
            errors = errors + 1;
        end
        if ((decode_hex(HEX5) !== 4'hE) || (decode_hex(HEX4) !== 4'hE) ||
            (decode_hex(HEX3) !== 4'hE) || (decode_hex(HEX2) !== dut.bcd2) ||
            (decode_hex(HEX1) !== dut.bcd1) || (decode_hex(HEX0) !== dut.bcd0)) begin
            $display("[FALHA C3] Exibicao BCD inconsistente: HEX=%0h%0h%0h%0h%0h%0h vs bcd=%0d%0d%0d",
                     decode_hex(HEX5), decode_hex(HEX4), decode_hex(HEX3),
                     decode_hex(HEX2), decode_hex(HEX1), decode_hex(HEX0),
                     dut.bcd2, dut.bcd1, dut.bcd0);
            errors = errors + 1;
        end
        $display("  [C3 | PADRAO 25MHz ] [9 5 8 2 7 1] -> [1 2 5 7 8 9] | ciclos_BCD=%0d | dp=%b stall=%b flush=%b",
                 total_bcd, dp_seen, stall_seen, flush_seen);

        // --------------------------------------------------------------------
        // Cenario 4: Modo Aleatorio LFSR (SW[3]=1, 2 rodadas em 2'b10 e 2'b11)
        // --------------------------------------------------------------------
        run_rand_round(1, 2'b10, 19, rand_v1);
        run_rand_round(2, 2'b11, 37, rand_v2);

        if ((rand_v1 === rand_v2) && (rand_v1 === 24'h958271)) begin
            $display("[FALHA C4] Rodadas aleatorias nao variaram em relacao ao padrao");
            errors = errors + 1;
        end

        $display("============================================================================");
        if (errors == 0) begin
            $display("[APROVADO] Todos os 5 cenarios da Fase 2 (de10_lite_top) passaram!");
            $finish;
        end else begin
            $display("[REPROVADO] Encontrados %0d erros.", errors);
            $finish(1);
        end
    end

endmodule
