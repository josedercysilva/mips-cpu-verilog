// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Elétrica e da Computação - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratório
// ----------------------------------------------------------------------------
// Módulo: mips_pipeline_no_hazard_top
// Descrição: Variante do MIPS Pipeline de 5 estágios SEM controle de hazards
//            (sem forwarding_unit, sem hazard_detection_unit/stall, sem bypass
//            WB->ID e sem flush em desvios/saltos). Reutiliza os submódulos
//            parametrizados de src/.
// ============================================================================

`timescale 1ns / 1ps

module mips_pipeline_no_hazard_top #(
    parameter DATA_WIDTH = 32,
    parameter ADDR_WIDTH = 32,
    parameter MEM_DEPTH  = 256,
    parameter INIT_FILE  = "assembly-mips/sort.bin"
) (
    input  wire                  clk,
    input  wire                  reset,
    output wire [ADDR_WIDTH-1:0] pc,
    output wire [DATA_WIDTH-1:0] instr,
    output wire [DATA_WIDTH-1:0] alu_result,
    output wire [DATA_WIDTH-1:0] dmem_data,
    output wire                  dmem_write_enable
);

    reg [ADDR_WIDTH-1:0] next_pc;

    // ========================================================================
    // ESTÁGIO 1: BUSCA DE INSTRUÇÃO (IF)
    // ========================================================================
    wire [ADDR_WIDTH-1:0] if_pc;
    wire [ADDR_WIDTH-1:0] if_pc_plus_4;
    wire [DATA_WIDTH-1:0] if_instr;

    pc #(.DATA_WIDTH(ADDR_WIDTH)) pc_inst (
        .clk(clk),
        .reset(reset),
        .enable(1'b1),
        .pc_in(next_pc),
        .pc_out(if_pc)
    );

    adder #(.DATA_WIDTH(ADDR_WIDTH)) pc_adder_inst (
        .a(if_pc),
        .b({{(ADDR_WIDTH-3){1'b0}}, 3'd4}),
        .result(if_pc_plus_4)
    );

    instr_mem #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(INIT_FILE)
    ) instr_mem_inst (
        .addr(if_pc),
        .instr(if_instr)
    );

    // ========================================================================
    // REGISTRADOR DE PIPELINE IF/ID (sem stall e sem flush)
    // ========================================================================
    wire [ADDR_WIDTH-1:0] id_pc_plus_4;
    wire [DATA_WIDTH-1:0] id_instr;

    pipe_if_id #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH)
    ) pipe_if_id_inst (
        .clk(clk),
        .rst(reset),
        .enable(1'b1),
        .flush(1'b0),
        .pc_plus_4_in(if_pc_plus_4),
        .instr_in(if_instr),
        .pc_plus_4_out(id_pc_plus_4),
        .instr_out(id_instr)
    );

    // ========================================================================
    // ESTÁGIO 2: DECODIFICAÇÃO E BANCO DE REGISTRADORES (ID)
    // ========================================================================
    wire [5:0]  id_opcode = id_instr[31:26];
    wire [4:0]  id_rs     = id_instr[25:21];
    wire [4:0]  id_rt     = id_instr[20:16];
    wire [4:0]  id_rd     = id_instr[15:11];
    wire [4:0]  id_shamt  = id_instr[10:6];
    wire [5:0]  id_funct  = id_instr[5:0];
    wire [15:0] id_imm16  = id_instr[15:0];
    wire [25:0] id_target = id_instr[25:0];

    wire [1:0] id_reg_dst;
    wire       id_jump;
    wire       id_jal;
    wire       id_branch;
    wire       id_bne;
    wire       id_mem_read;
    wire [1:0] id_mem_to_reg;
    wire [1:0] id_alu_op;
    wire       id_mem_write;
    wire       id_alu_src;
    wire       id_reg_write_raw;

    main_control #(
        .OPCODE_WIDTH(6),
        .ALU_OP_WIDTH(2)
    ) main_ctrl_inst (
        .opcode(id_opcode),
        .reg_dst(id_reg_dst),
        .jump(id_jump),
        .jal(id_jal),
        .branch(id_branch),
        .bne(id_bne),
        .mem_read(id_mem_read),
        .mem_to_reg(id_mem_to_reg),
        .alu_op(id_alu_op),
        .mem_write(id_mem_write),
        .alu_src(id_alu_src),
        .reg_write(id_reg_write_raw)
    );

    wire id_is_jr = (id_opcode == 6'b000000) && (id_funct == 6'b001000);
    wire id_reg_write = id_reg_write_raw & ~id_is_jr;

    wire                  wb_reg_write;
    wire [4:0]            wb_write_reg;
    reg  [DATA_WIDTH-1:0] wb_write_data;
    wire [DATA_WIDTH-1:0] id_raw_read_data1;
    wire [DATA_WIDTH-1:0] id_raw_read_data2;

    reg_file #(
        .DATA_WIDTH(DATA_WIDTH),
        .NUM_REGS(32),
        .ADDR_WIDTH(5)
    ) reg_file_inst (
        .clk(clk),
        .reset(reset),
        .reg_write(wb_reg_write),
        .read_reg1(id_rs),
        .read_reg2(id_rt),
        .write_reg(wb_write_reg),
        .write_data(wb_write_data),
        .read_data1(id_raw_read_data1),
        .read_data2(id_raw_read_data2)
    );

    wire [DATA_WIDTH-1:0] id_sign_ext_imm;
    sign_extend #(
        .IN_WIDTH(16),
        .OUT_WIDTH(DATA_WIDTH)
    ) sign_ext_inst (
        .in(id_imm16),
        .out(id_sign_ext_imm)
    );

    wire [ADDR_WIDTH-1:0] id_pc_jump = {id_pc_plus_4[31:28], id_target, 2'b00};

    // ========================================================================
    // REGISTRADOR DE PIPELINE ID/EX (sem flush e sem bolha de stall)
    // ========================================================================
    wire [1:0]            ex_reg_dst;
    wire [1:0]            ex_alu_op;
    wire                  ex_alu_src;
    wire                  ex_branch;
    wire                  ex_bne;
    wire                  ex_mem_read;
    wire                  ex_mem_write;
    wire                  ex_reg_write;
    wire [1:0]            ex_mem_to_reg;

    wire [ADDR_WIDTH-1:0] ex_pc_plus_4;
    wire [DATA_WIDTH-1:0] ex_read_data1;
    wire [DATA_WIDTH-1:0] ex_read_data2;
    wire [DATA_WIDTH-1:0] ex_sign_ext_imm;
    wire [4:0]            ex_shamt;
    wire [4:0]            ex_rs;
    wire [4:0]            ex_rt;
    wire [4:0]            ex_rd;

    pipe_id_ex #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .REG_ADDR_WIDTH(5),
        .ALU_OP_WIDTH(2)
    ) pipe_id_ex_inst (
        .clk(clk),
        .rst(reset),
        .enable(1'b1),
        .flush(1'b0),
        .reg_dst_in(id_reg_dst),
        .alu_op_in(id_alu_op),
        .alu_src_in(id_alu_src),
        .branch_in(id_branch),
        .bne_in(id_bne),
        .mem_read_in(id_mem_read),
        .mem_write_in(id_mem_write),
        .reg_write_in(id_reg_write),
        .mem_to_reg_in(id_mem_to_reg),
        .reg_dst_out(ex_reg_dst),
        .alu_op_out(ex_alu_op),
        .alu_src_out(ex_alu_src),
        .branch_out(ex_branch),
        .bne_out(ex_bne),
        .mem_read_out(ex_mem_read),
        .mem_write_out(ex_mem_write),
        .reg_write_out(ex_reg_write),
        .mem_to_reg_out(ex_mem_to_reg),
        .pc_plus_4_in(id_pc_plus_4),
        .read_data1_in(id_raw_read_data1),
        .read_data2_in(id_raw_read_data2),
        .sign_ext_imm_in(id_sign_ext_imm),
        .shamt_in(id_shamt),
        .rs_in(id_rs),
        .rt_in(id_rt),
        .rd_in(id_rd),
        .pc_plus_4_out(ex_pc_plus_4),
        .read_data1_out(ex_read_data1),
        .read_data2_out(ex_read_data2),
        .sign_ext_imm_out(ex_sign_ext_imm),
        .shamt_out(ex_shamt),
        .rs_out(ex_rs),
        .rt_out(ex_rt),
        .rd_out(ex_rd)
    );

    // ========================================================================
    // ESTÁGIO 3: EXECUÇÃO (EX - sem forwarding)
    // ========================================================================
    wire [DATA_WIDTH-1:0] ex_alu_src_b = ex_alu_src ? ex_sign_ext_imm : ex_read_data2;

    wire [3:0] ex_alu_ctrl;
    wire       ex_jr;

    alu_control #(
        .ALU_OP_WIDTH(2),
        .FUNCT_WIDTH(6),
        .ALU_CTRL_WIDTH(4)
    ) alu_ctrl_inst (
        .alu_op(ex_alu_op),
        .funct(ex_sign_ext_imm[5:0]),
        .alu_ctrl(ex_alu_ctrl),
        .jr(ex_jr)
    );

    wire [DATA_WIDTH-1:0] ex_alu_result;
    wire                  ex_zero;

    alu #(
        .DATA_WIDTH(DATA_WIDTH),
        .ALU_CTRL_WIDTH(4)
    ) alu_inst (
        .src_a(ex_read_data1),
        .src_b(ex_alu_src_b),
        .shamt(ex_shamt),
        .alu_ctrl(ex_alu_ctrl),
        .alu_result(ex_alu_result),
        .zero(ex_zero)
    );

    wire [ADDR_WIDTH-1:0] ex_branch_offset = {ex_sign_ext_imm[ADDR_WIDTH-3:0], 2'b00};
    wire [ADDR_WIDTH-1:0] ex_branch_target;

    adder #(.DATA_WIDTH(ADDR_WIDTH)) branch_adder_inst (
        .a(ex_pc_plus_4),
        .b(ex_branch_offset),
        .result(ex_branch_target)
    );

    wire ex_branch_taken = (ex_branch & ex_zero) | (ex_bne & ~ex_zero);

    reg [4:0] ex_write_reg;
    always @(*) begin
        case (ex_reg_dst)
            2'b01:   ex_write_reg = ex_rd;
            2'b10:   ex_write_reg = 5'd31;
            default: ex_write_reg = ex_rt;
        endcase
    end

    // ========================================================================
    // REGISTRADOR DE PIPELINE EX/MEM
    // ========================================================================
    wire                  mem_branch;
    wire                  mem_bne;
    wire                  mem_mem_read;
    wire                  mem_mem_write;
    wire                  mem_reg_write;
    wire [1:0]            mem_mem_to_reg;
    wire [ADDR_WIDTH-1:0] mem_pc_plus_4;
    wire [ADDR_WIDTH-1:0] mem_branch_target;
    wire                  mem_zero;
    wire [DATA_WIDTH-1:0] mem_alu_result;
    wire [DATA_WIDTH-1:0] mem_write_data;
    wire [4:0]            mem_write_reg;

    pipe_ex_mem #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .REG_ADDR_WIDTH(5)
    ) pipe_ex_mem_inst (
        .clk(clk),
        .rst(reset),
        .enable(1'b1),
        .flush(1'b0),
        .branch_in(ex_branch),
        .bne_in(ex_bne),
        .mem_read_in(ex_mem_read),
        .mem_write_in(ex_mem_write),
        .reg_write_in(ex_reg_write),
        .mem_to_reg_in(ex_mem_to_reg),
        .branch_out(mem_branch),
        .bne_out(mem_bne),
        .mem_read_out(mem_mem_read),
        .mem_write_out(mem_mem_write),
        .reg_write_out(mem_reg_write),
        .mem_to_reg_out(mem_mem_to_reg),
        .pc_plus_4_in(ex_pc_plus_4),
        .branch_target_in(ex_branch_target),
        .zero_in(ex_zero),
        .alu_result_in(ex_alu_result),
        .write_data_in(ex_read_data2),
        .write_reg_in(ex_write_reg),
        .pc_plus_4_out(mem_pc_plus_4),
        .branch_target_out(mem_branch_target),
        .zero_out(mem_zero),
        .alu_result_out(mem_alu_result),
        .write_data_out(mem_write_data),
        .write_reg_out(mem_write_reg)
    );

    // ========================================================================
    // ESTÁGIO 4: ACESSO À MEMÓRIA (MEM)
    // ========================================================================
    wire [DATA_WIDTH-1:0] mem_read_data;

    data_mem #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH)
    ) data_mem_inst (
        .clk(clk),
        .mem_read(mem_mem_read),
        .mem_write(mem_mem_write),
        .addr(mem_alu_result),
        .write_data(mem_write_data),
        .read_data(mem_read_data)
    );

    // ========================================================================
    // REGISTRADOR DE PIPELINE MEM/WB
    // ========================================================================
    wire [1:0]            wb_mem_to_reg;
    wire [ADDR_WIDTH-1:0] wb_pc_plus_4;
    wire [DATA_WIDTH-1:0] wb_read_data;
    wire [DATA_WIDTH-1:0] wb_alu_result;

    pipe_mem_wb #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .REG_ADDR_WIDTH(5)
    ) pipe_mem_wb_inst (
        .clk(clk),
        .rst(reset),
        .enable(1'b1),
        .flush(1'b0),
        .reg_write_in(mem_reg_write),
        .mem_to_reg_in(mem_mem_to_reg),
        .reg_write_out(wb_reg_write),
        .mem_to_reg_out(wb_mem_to_reg),
        .pc_plus_4_in(mem_pc_plus_4),
        .mem_read_data_in(mem_read_data),
        .alu_result_in(mem_alu_result),
        .write_reg_in(mem_write_reg),
        .pc_plus_4_out(wb_pc_plus_4),
        .mem_read_data_out(wb_read_data),
        .alu_result_out(wb_alu_result),
        .write_reg_out(wb_write_reg)
    );

    // ========================================================================
    // ESTÁGIO 5: ESCRITA NO BANCO (WB)
    // ========================================================================
    always @(*) begin
        case (wb_mem_to_reg)
            2'b01:   wb_write_data = wb_read_data;
            2'b10:   wb_write_data = wb_pc_plus_4;
            default: wb_write_data = wb_alu_result;
        endcase
    end

    // ========================================================================
    // PRÓXIMO PC (sem flush nos registradores de pipeline)
    // ========================================================================
    always @(*) begin
        if (ex_branch_taken) begin
            next_pc = ex_branch_target;
        end else if (ex_jr) begin
            next_pc = ex_read_data1;
        end else if (id_jump) begin
            next_pc = id_pc_jump;
        end else begin
            next_pc = if_pc_plus_4;
        end
    end

    assign pc                = if_pc;
    assign instr             = if_instr;
    assign alu_result        = mem_alu_result;
    assign dmem_data         = mem_write_data;
    assign dmem_write_enable = mem_mem_write;

endmodule
