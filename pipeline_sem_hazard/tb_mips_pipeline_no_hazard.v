// ============================================================================
// Testbench: tb_mips_pipeline_no_hazard
// Descrição: Executa um firmware .bin no MIPS Pipeline sem controle de hazards
//            e verifica se o vetor [99, 15, 42, 7, 88] é ordenado na RAM.
// ============================================================================

`timescale 1ns / 1ps

module tb_mips_pipeline_no_hazard;

    parameter DATA_WIDTH = 32;
    parameter ADDR_WIDTH = 32;
    parameter MEM_DEPTH  = 256;
    parameter INIT_FILE  = "assembly-mips/sort.bin";
    parameter VCD_FILE   = "pipeline_sem_hazard/build/no_hazard.vcd";
    parameter MAX_CYCLES = 2000;

    reg clk;
    reg reset;

    wire [ADDR_WIDTH-1:0] pc;
    wire [DATA_WIDTH-1:0] instr;
    wire [DATA_WIDTH-1:0] alu_result;
    wire [DATA_WIDTH-1:0] dmem_data;
    wire                  dmem_write_enable;

    integer cycles = 0;
    reg     sorted = 1'b0;

    mips_pipeline_no_hazard_top #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(INIT_FILE)
    ) uut (
        .clk(clk),
        .reset(reset),
        .pc(pc),
        .instr(instr),
        .alu_result(alu_result),
        .dmem_data(dmem_data),
        .dmem_write_enable(dmem_write_enable)
    );

    always #5 clk = ~clk;

    always @(posedge clk) begin
        if (!reset) begin
            cycles <= cycles + 1;
        end
    end

    initial begin
        $dumpfile(VCD_FILE);
        $dumpvars(0, tb_mips_pipeline_no_hazard);

        clk   = 0;
        reset = 1;

        #20;
        @(posedge clk);
        #1;
        reset = 0;

        while (!sorted && (cycles < MAX_CYCLES)) begin
            @(posedge clk);
            if (uut.data_mem_inst.ram[0] == 32'd7  &&
                uut.data_mem_inst.ram[1] == 32'd15 &&
                uut.data_mem_inst.ram[2] == 32'd42 &&
                uut.data_mem_inst.ram[3] == 32'd88 &&
                uut.data_mem_inst.ram[4] == 32'd99) begin
                sorted = 1'b1;
            end
        end

        repeat (10) @(posedge clk);

        $display("------------------------------------------------------------");
        $display("  INIT_FILE : %s", INIT_FILE);
        $display("  Ciclos    : %0d", cycles);
        $display("  RAM[0..4] : [%0d, %0d, %0d, %0d, %0d]",
                 uut.data_mem_inst.ram[0],
                 uut.data_mem_inst.ram[1],
                 uut.data_mem_inst.ram[2],
                 uut.data_mem_inst.ram[3],
                 uut.data_mem_inst.ram[4]);
        if (sorted) begin
            $display("  Status    : PASS");
        end else begin
            $display("  Status    : FAIL (hazards nao tratados / timeout)");
        end
        $display("------------------------------------------------------------");

        #10;
        $finish;
    end

endmodule
