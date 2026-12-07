// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Testbench: tb_de10_lite_sim
// Descricao: Simula o modulo de10_lite_top com o processador MIPS Pipeline real,
//            gera ondas VCD e exporta trace ciclo a ciclo (trace_raw.csv)
//            com o estado exato dos 6 displays HEX5..HEX0 e LEDR[9:0].
// ============================================================================

`timescale 1ns / 1ps

module tb_de10_lite_sim;

    reg        MAX10_CLK1_50;
    reg  [1:0] KEY;
    reg  [9:0] SW;
    wire [9:0] LEDR;
    wire [7:0] HEX0, HEX1, HEX2, HEX3, HEX4, HEX5;

    de10_lite_top #(
        .DATA_WIDTH(32),
        .ADDR_WIDTH(32),
        .MEM_DEPTH(256),
        .INIT_FILE("notas/simulacao/sort_fpga.bin"),
        .HALT_PC(32'h0000003C),
        .SORT_PC(32'h00000040),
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

    // Clock de 50 MHz (periodo = 20 ns)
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
    integer errors;
    integer i;

    initial begin
        $dumpfile("notas/simulacao/de10_lite_sim.vcd");
        $dumpvars(0, tb_de10_lite_sim);

        fd = $fopen("notas/simulacao/trace_raw.csv", "w");
        if (fd == 0) begin
            $display("[ERRO] Nao foi possivel abrir notas/simulacao/trace_raw.csv");
            $finish(1);
        end

        $fwrite(fd, "cycle,pc,id_instr,hex5,hex4,hex3,hex2,hex1,hex0,v0,v1,v2,v3,v4,v5,ledr,ram_wr,wr_addr,wr_val,stall,if_id_flush,id_ex_flush,fwd_a,fwd_b,done\n");

        MAX10_CLK1_50 = 1'b0;
        KEY           = 2'b10; // KEY[0]=0 -> Reset ativo
        SW            = 10'b0000000111; // SW[0]=1 (RUN), SW[2:1]=11 (50 MHz), SW[9]=0 (Vetor)
        cycle         = 0;
        errors        = 0;

        // Mantem reset por 2 ciclos
        repeat (2) @(posedge MAX10_CLK1_50);
        @(negedge MAX10_CLK1_50);
        KEY[0] = 1'b1; // Libera reset

        // Executa ate LEDR[9] (done) ou timeout de 1500 ciclos
        while ((LEDR[9] !== 1'b1) && (cycle < 1500)) begin
            @(posedge MAX10_CLK1_50);
            #1;
            $fwrite(fd, "%0d,0x%08h,0x%08h,%02h,%02h,%02h,%02h,%02h,%02h,%0d,%0d,%0d,%0d,%0d,%0d,%03h,%0d,0x%08h,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n",
                cycle,
                uut.pc,
                uut.cpu_inst.id_instr,
                HEX5, HEX4, HEX3, HEX2, HEX1, HEX0,
                uut.vec[0], uut.vec[1], uut.vec[2], uut.vec[3], uut.vec[4], uut.vec[5],
                LEDR,
                uut.dmem_write_enable,
                uut.alu_result,
                uut.dmem_data,
                uut.cpu_inst.control_mux_sel,
                uut.cpu_inst.if_id_flush,
                uut.cpu_inst.id_ex_flush,
                uut.cpu_inst.forward_a,
                uut.cpu_inst.forward_b,
                LEDR[9]
            );
            cycle = cycle + 1;
        end

        // Registra mais 4 ciclos estabilizados apos done
        repeat (4) begin
            @(posedge MAX10_CLK1_50);
            #1;
            $fwrite(fd, "%0d,0x%08h,0x%08h,%02h,%02h,%02h,%02h,%02h,%02h,%0d,%0d,%0d,%0d,%0d,%0d,%03h,%0d,0x%08h,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n",
                cycle,
                uut.pc,
                uut.cpu_inst.id_instr,
                HEX5, HEX4, HEX3, HEX2, HEX1, HEX0,
                uut.vec[0], uut.vec[1], uut.vec[2], uut.vec[3], uut.vec[4], uut.vec[5],
                LEDR,
                uut.dmem_write_enable,
                uut.alu_result,
                uut.dmem_data,
                uut.cpu_inst.control_mux_sel,
                uut.cpu_inst.if_id_flush,
                uut.cpu_inst.id_ex_flush,
                uut.cpu_inst.forward_a,
                uut.cpu_inst.forward_b,
                LEDR[9]
            );
            cycle = cycle + 1;
        end

        $fclose(fd);

        // Verificacoes automaticas
        if (LEDR[9] !== 1'b1) begin
            $display("[FALHA] Timeout: LEDR[9] (done) nao acendeu em %0d ciclos.", cycle);
            errors = errors + 1;
        end

        for (i = 0; i < 6; i = i + 1) begin
            if (uut.cpu_inst.data_mem_inst.ram[i][3:0] !== uut.vec[i]) begin
                $display("[FALHA] Divergencia ram[%0d]=%0d vs vec[%0d]=%0d",
                    i, uut.cpu_inst.data_mem_inst.ram[i], i, uut.vec[i]);
                errors = errors + 1;
            end
        end

        for (i = 0; i < 5; i = i + 1) begin
            if (uut.cpu_inst.data_mem_inst.ram[i] > uut.cpu_inst.data_mem_inst.ram[i + 1]) begin
                $display("[FALHA] Vetor nao esta ordenado: ram[%0d]=%0d > ram[%0d]=%0d",
                    i, uut.cpu_inst.data_mem_inst.ram[i], i + 1, uut.cpu_inst.data_mem_inst.ram[i + 1]);
                errors = errors + 1;
            end
        end

        if (HEX5[6:0] !== seg7_expected(uut.vec[0])) errors = errors + 1;
        if (HEX4[6:0] !== seg7_expected(uut.vec[1])) errors = errors + 1;
        if (HEX3[6:0] !== seg7_expected(uut.vec[2])) errors = errors + 1;
        if (HEX2[6:0] !== seg7_expected(uut.vec[3])) errors = errors + 1;
        if (HEX1[6:0] !== seg7_expected(uut.vec[4])) errors = errors + 1;
        if (HEX0[6:0] !== seg7_expected(uut.vec[5])) errors = errors + 1;

        $display("======================================================================");
        $display("  Simulacao DE10-Lite concluida em %0d ciclos | LEDR[9]=%b", cycle, LEDR[9]);
        $display("  Vetor final (HEX5..HEX0): [ %0d  %0d  %0d  %0d  %0d  %0d ]",
            uut.vec[0], uut.vec[1], uut.vec[2], uut.vec[3], uut.vec[4], uut.vec[5]);
        $display("  Codigos HEX5..HEX0 (7-seg): %02h %02h %02h %02h %02h %02h",
            HEX5, HEX4, HEX3, HEX2, HEX1, HEX0);
        $display("======================================================================");

        if (errors == 0) begin
            $display("[APROVADO] Todos os checks da simulacao DE10-Lite passaram!");
            $finish;
        end else begin
            $display("[REPROVADO] Encontrados %0d erros.", errors);
            $finish(1);
        end
    end

endmodule
