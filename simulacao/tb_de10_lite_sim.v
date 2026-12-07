// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Testbench: tb_de10_lite_sim
// Descricao: Simula o wrapper fisico REAL da placa (fpga/de10_lite_top.v)
//            com mips_pipeline_soc, lfsr_vec_gen, POR e sort_fpga_soc.bin,
//            exportando o trace ciclo a ciclo (trace_raw.csv) e formas de
//            onda (de10_lite_sim.vcd) para o simulador web/terminal.
// ============================================================================

`timescale 1ns / 1ps

module tb_de10_lite_sim #(
    parameter [23:0]  DEFAULT_VEC = {4'd9, 4'd5, 4'd8, 4'd2, 4'd7, 4'd1},
    parameter integer USE_LFSR    = 0,
    parameter integer LFSR_TICKS  = 17
);

    reg        MAX10_CLK1_50;
    reg  [1:0] KEY;
    reg  [9:0] SW;
    wire [9:0] LEDR;
    wire [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;

    de10_lite_top #(
        .DATA_WIDTH(32),
        .ADDR_WIDTH(32),
        .MEM_DEPTH(256),
        .INIT_FILE("fpga/sort_fpga_soc.bin"),
        .DEFAULT_VEC(DEFAULT_VEC),
        .SIM_MODE(1)
    ) uut (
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

    // Clock base da placa DE10-Lite: 50 MHz (periodo = 20 ns)
    always #10 MAX10_CLK1_50 = ~MAX10_CLK1_50;

    function [6:0] seg7_expected;
        input [3:0] d;
        begin
            case (d)
                4'd0: seg7_expected = 7'b1000000;
                4'd1: seg7_expected = 7'b1111001;
                4'd2: seg7_expected = 7'b0100100;
                4'd3: seg7_expected = 7'b0110000;
                4'd4: seg7_expected = 7'b0011001;
                4'd5: seg7_expected = 7'b0010010;
                4'd6: seg7_expected = 7'b0000010;
                4'd7: seg7_expected = 7'b1111000;
                4'd8: seg7_expected = 7'b0000000;
                4'd9: seg7_expected = 7'b0010000;
                default: seg7_expected = 7'b1111111;
            endcase
        end
    endfunction

    integer fd;
    integer cycle;
    integer ticks_50;
    integer errors;
    integer i;
    integer bcd_val;
    reg     prev_cpu_clk;

    task write_csv_row;
        begin
            bcd_val = (uut.bcd5 * 100000) + (uut.bcd4 * 10000) +
                      (uut.bcd3 * 1000)   + (uut.bcd2 * 100)   +
                      (uut.bcd1 * 10)     + uut.bcd0;
            $fwrite(fd, "%0d,%0d,0x%08h,0x%08h,%02h,%02h,%02h,%02h,%02h,%02h,%0d,%0d,%0d,%0d,%0d,%0d,%03h,%0d,0x%08h,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n",
                cycle,
                bcd_val,
                uut.pc,
                uut.soc_inst.id_instr,
                HEX5, HEX4, HEX3, HEX2, HEX1, HEX0,
                uut.view_vec0, uut.view_vec1, uut.view_vec2,
                uut.view_vec3, uut.view_vec4, uut.view_vec5,
                LEDR,
                uut.dmem_write_enable,
                uut.alu_result,
                uut.dmem_data,
                uut.soc_inst.control_mux_sel,
                uut.soc_inst.if_id_flush,
                uut.soc_inst.id_ex_flush,
                uut.soc_inst.forward_a,
                uut.soc_inst.forward_b,
                LEDR[9],
                SW[3]
            );
        end
    endtask

    initial begin
        $dumpfile("simulacao/de10_lite_sim.vcd");
        $dumpvars(0, tb_de10_lite_sim);

        fd = $fopen("simulacao/trace_raw.csv", "w");
        if (fd == 0) begin
            $display("[ERRO] Nao foi possivel abrir simulacao/trace_raw.csv");
            $finish(1);
        end

        $fwrite(fd, "cycle,bcd,pc,id_instr,hex5,hex4,hex3,hex2,hex1,hex0,v0,v1,v2,v3,v4,v5,ledr,ram_wr,wr_addr,wr_val,stall,if_id_flush,id_ex_flush,fwd_a,fwd_b,done,sw3\n");

        MAX10_CLK1_50 = 1'b0;
        KEY           = 2'b11; // Sem pressionar KEY[0]: valida POR automatico no boot
        SW            = (USE_LFSR != 0) ? 10'b0000001110 : 10'b0000000110; // Pause, 25 MHz, SW[3]
        cycle         = 0;
        ticks_50      = 0;
        errors        = 0;
        prev_cpu_clk  = 1'b0;

        if (USE_LFSR == 0) begin
            // Aguarda Power-On Reset (por_rst) + debounce com SW[0]=0 (Pause preview)
            repeat (30) @(posedge MAX10_CLK1_50);
            #1;
        end else begin
            // Aguarda boot + avanca LFSR e pulsa KEY[0] para capturar vetor aleatorio
            repeat (30 + LFSR_TICKS) @(posedge MAX10_CLK1_50);
            @(negedge MAX10_CLK1_50);
            KEY[0] = 1'b0;
            repeat (10) @(posedge MAX10_CLK1_50);
            @(negedge MAX10_CLK1_50);
            KEY[0] = 1'b1;
            repeat (10) @(posedge MAX10_CLK1_50);
            #1;
        end

        // Frame 0: preview inicial em Pause (SW[0]=0, BCD=0)
        write_csv_row();
        cycle = cycle + 1;

        // Inicia execucao (SW[0]=1 -> Run)
        @(negedge MAX10_CLK1_50);
        SW[0] = 1'b1;
        prev_cpu_clk = uut.cpu_clk;

        // Amostra cada borda de subida de cpu_clk ate LEDR[9] (done) ou watchdog
        while ((LEDR[9] !== 1'b1) && (ticks_50 < 8000)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            ticks_50 = ticks_50 + 1;
            if (!prev_cpu_clk && uut.cpu_clk) begin
                write_csv_row();
                cycle = cycle + 1;
            end
            prev_cpu_clk = uut.cpu_clk;
        end

        // Aguarda sincronizacao final (done_sync1 desliga cpu_clk e LEDR[5])
        repeat (6) @(posedge MAX10_CLK1_50);
        #1;
        write_csv_row();

        $fclose(fd);

        // Verificacoes automaticas equivalentes ao hardware real
        if (LEDR[9] !== 1'b1) begin
            $display("[FALHA] Timeout: LEDR[9] (done) nao acendeu em %0d ticks 50 MHz.", ticks_50);
            errors = errors + 1;
        end

        for (i = 0; i < 6; i = i + 1) begin
            if (uut.vec[i] > 4'd9) begin
                $display("[FALHA] Digito fora de 0..9 em vec[%0d]=%0d", i, uut.vec[i]);
                errors = errors + 1;
            end
            if (uut.soc_inst.data_mem_inst.ram[i][3:0] !== uut.vec[i]) begin
                $display("[FALHA] Divergencia ram[%0d]=%0d vs vec[%0d]=%0d",
                    i, uut.soc_inst.data_mem_inst.ram[i], i, uut.vec[i]);
                errors = errors + 1;
            end
        end

        for (i = 0; i < 5; i = i + 1) begin
            if (uut.soc_inst.data_mem_inst.ram[i] > uut.soc_inst.data_mem_inst.ram[i + 1]) begin
                $display("[FALHA] Vetor nao esta ordenado: ram[%0d]=%0d > ram[%0d]=%0d",
                    i, uut.soc_inst.data_mem_inst.ram[i], i + 1, uut.soc_inst.data_mem_inst.ram[i + 1]);
                errors = errors + 1;
            end
        end

        if (HEX5[6:0] !== seg7_expected(uut.vec[0])) errors = errors + 1;
        if (HEX4[6:0] !== seg7_expected(uut.vec[1])) errors = errors + 1;
        if (HEX3[6:0] !== seg7_expected(uut.vec[2])) errors = errors + 1;
        if (HEX2[6:0] !== seg7_expected(uut.vec[3])) errors = errors + 1;
        if (HEX1[6:0] !== seg7_expected(uut.vec[4])) errors = errors + 1;
        if (HEX0[6:0] !== seg7_expected(uut.vec[5])) errors = errors + 1;

        bcd_val = (uut.bcd5 * 100000) + (uut.bcd4 * 10000) +
                  (uut.bcd3 * 1000)   + (uut.bcd2 * 100)   +
                  (uut.bcd1 * 10)     + uut.bcd0;

        $display("======================================================================");
        $display("  Simulacao DE10-Lite REAL concluida | BCD=%0d ciclos | LEDR[9]=%b", bcd_val, LEDR[9]);
        $display("  Vetor final (HEX5..HEX0): [ %0d  %0d  %0d  %0d  %0d  %0d ]",
            uut.vec[0], uut.vec[1], uut.vec[2], uut.vec[3], uut.vec[4], uut.vec[5]);
        $display("  Codigos HEX5..HEX0 (7-seg): %02h %02h %02h %02h %02h %02h",
            HEX5, HEX4, HEX3, HEX2, HEX1, HEX0);
        $display("======================================================================");

        if (errors == 0) begin
            $display("[APROVADO] Todos os checks da simulacao DE10-Lite REAL passaram!");
            $finish;
        end else begin
            $display("[REPROVADO] Encontrados %0d erros.", errors);
            $finish(1);
        end
    end

endmodule
