// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Testbench: tb_mips_pipeline_soc
// Descricao: Valida a Fase 1 (LFSR + SoC MIPS Pipeline com MMIO):
//            1) Modo padrao (rand_mode=0): [9,5,8,2,7,1] -> [1,2,5,7,8,9]
//            2) 3 rodadas aleatorias (rand_mode=1): verifica intervalo 0..9,
//               variabilidade entre sorteios, ordenacao e preservacao de
//               histograma na RAM.
// ============================================================================

`timescale 1ns / 1ps

module tb_mips_pipeline_soc;

    localparam DATA_WIDTH = 32;
    localparam ADDR_WIDTH = 32;
    localparam MEM_DEPTH  = 256;
    localparam [7:0] HALT_WORD = 8'd15;
    localparam [7:0] SORT_WORD = 8'd16;

    reg        clk;
    reg        reset;
    reg        rand_mode;
    wire [23:0] vec_bus;

    wire [ADDR_WIDTH-1:0] pc;
    wire [DATA_WIDTH-1:0] instr;
    wire [DATA_WIDTH-1:0] alu_result;
    wire [DATA_WIDTH-1:0] dmem_data;
    wire                  dmem_write_enable;
    wire                  stall_active;
    wire                  flush_active;

    lfsr_vec_gen #(
        .LFSR_WIDTH(32),
        .SEED(32'hACE1_BEEF),
        .DEFAULT_VEC({4'd9, 4'd5, 4'd8, 4'd2, 4'd7, 4'd1})
    ) gen_inst (
        .clk_fast(clk),
        .rst_capture(reset),
        .rand_mode(rand_mode),
        .vec_bus(vec_bus)
    );

    mips_pipeline_soc #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE("fpga/sort_fpga_soc.bin"),
        .MMIO_BASE_ADDR(32'h000003E0)
    ) dut (
        .clk(clk),
        .reset(reset),
        .mmio_vec(vec_bus),
        .pc(pc),
        .instr(instr),
        .alu_result(alu_result),
        .dmem_data(dmem_data),
        .dmem_write_enable(dmem_write_enable),
        .stall_active(stall_active),
        .flush_active(flush_active)
    );

    always #10 clk = ~clk;

    integer errors;
    reg [23:0] rand_hist [0:2];

    task run_round;
        input integer round_id;
        input         use_rand;
        input integer free_cycles;
        integer cyc;
        integer stalls;
        integer flushes;
        reg     in_sort;
        reg [23:0] captured;
        reg [3:0]  init_d [0:5];
        reg [3:0]  final_d [0:5];
        integer    hist_in [0:9];
        integer    hist_out [0:9];
        integer    k;
        begin
            rand_mode = use_rand;
            repeat (free_cycles) @(posedge clk);

            @(negedge clk);
            reset = 1'b1;
            repeat (2) @(posedge clk);
            @(negedge clk);
            captured = vec_bus;
            reset = 1'b0;

            init_d[0] = captured[23:20];
            init_d[1] = captured[19:16];
            init_d[2] = captured[15:12];
            init_d[3] = captured[11:8];
            init_d[4] = captured[7:4];
            init_d[5] = captured[3:0];

            for (k = 0; k < 6; k = k + 1) begin
                if (init_d[k] > 4'd9) begin
                    $display("[FALHA R%0d] Digito fora de 0..9: init_d[%0d]=%0d", round_id, k, init_d[k]);
                    errors = errors + 1;
                end
            end

            cyc     = 0;
            stalls  = 0;
            flushes = 0;
            in_sort = 1'b0;

            while (!(in_sort && (pc[9:2] == HALT_WORD)) && (cyc < 1500)) begin
                @(posedge clk);
                #1;
                cyc = cyc + 1;
                if (pc[9:2] == SORT_WORD) in_sort = 1'b1;
                if (stall_active)         stalls  = stalls + 1;
                if (flush_active)         flushes = flushes + 1;
            end

            if (!(in_sort && (pc[9:2] == HALT_WORD))) begin
                $display("[FALHA R%0d] Timeout antes de atingir halt (pc=0x%08h)", round_id, pc);
                errors = errors + 1;
            end

            // Mais 4 ciclos para completar gravacoes pendentes em WB/MEM
            repeat (4) @(posedge clk);

            for (k = 0; k < 10; k = k + 1) begin
                hist_in[k]  = 0;
                hist_out[k] = 0;
            end

            for (k = 0; k < 6; k = k + 1) begin
                final_d[k] = dut.data_mem_inst.ram[k][3:0];
                if (init_d[k] <= 4'd9) hist_in[init_d[k]] = hist_in[init_d[k]] + 1;
                if (dut.data_mem_inst.ram[k] <= 32'd9) hist_out[final_d[k]] = hist_out[final_d[k]] + 1;
                else begin
                    $display("[FALHA R%0d] ram[%0d]=%0d > 9", round_id, k, dut.data_mem_inst.ram[k]);
                    errors = errors + 1;
                end
            end

            for (k = 0; k < 5; k = k + 1) begin
                if (dut.data_mem_inst.ram[k] > dut.data_mem_inst.ram[k + 1]) begin
                    $display("[FALHA R%0d] Vetor nao ordenado: ram[%0d]=%0d > ram[%0d]=%0d",
                             round_id, k, dut.data_mem_inst.ram[k], k + 1, dut.data_mem_inst.ram[k + 1]);
                    errors = errors + 1;
                end
            end

            for (k = 0; k < 10; k = k + 1) begin
                if (hist_in[k] !== hist_out[k]) begin
                    $display("[FALHA R%0d] Histograma divergente para digito %0d (in=%0d, out=%0d)",
                             round_id, k, hist_in[k], hist_out[k]);
                    errors = errors + 1;
                end
            end

            if (!use_rand) begin
                if (captured !== {4'd9, 4'd5, 4'd8, 4'd2, 4'd7, 4'd1}) begin
                    $display("[FALHA R%0d] Modo padrao nao carregou [9,5,8,2,7,1]", round_id);
                    errors = errors + 1;
                end
            end else begin
                rand_hist[round_id - 2] = captured;
            end

            $display("  [R%0d | %s] [%0d %0d %0d %0d %0d %0d] -> [%0d %0d %0d %0d %0d %0d] | ciclos=%0d stalls=%0d flushes=%0d",
                     round_id, use_rand ? "LFSR  " : "PADRAO",
                     init_d[0], init_d[1], init_d[2], init_d[3], init_d[4], init_d[5],
                     final_d[0], final_d[1], final_d[2], final_d[3], final_d[4], final_d[5],
                     cyc, stalls, flushes);
        end
    endtask

    initial begin
        $dumpfile("fpga/tb_mips_pipeline_soc.vcd");
        $dumpvars(0, tb_mips_pipeline_soc);

        clk       = 1'b0;
        reset     = 1'b0;
        rand_mode = 1'b0;
        errors    = 0;

        $display("============================================================================");
        $display("  FASE 1 — Validacao LFSR + SoC MIPS Pipeline com MMIO (0x3E0..0x3F4)       ");
        $display("============================================================================");

        run_round(1, 1'b0, 5);
        run_round(2, 1'b1, 17);
        run_round(3, 1'b1, 31);
        run_round(4, 1'b1, 53);

        if ((rand_hist[0] === rand_hist[1]) && (rand_hist[1] === rand_hist[2])) begin
            $display("[FALHA] Todas as 3 rodadas aleatorias geraram o mesmo vetor!");
            errors = errors + 1;
        end

        $display("============================================================================");
        if (errors == 0) begin
            $display("[APROVADO] 4/4 rodadas aprovadas (1 padrao + 3 aleatorias LFSR)!");
            $finish;
        end else begin
            $display("[REPROVADO] Encontrados %0d erros.", errors);
            $finish(1);
        end
    end

endmodule
