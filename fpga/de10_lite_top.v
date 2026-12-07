// ============================================================================
// Universidade Federal do Amazonas - UFAM
// Faculdade de Engenharia Eletrica e da Computacao - FEEC
// Disciplina: Arquitetura de Sistemas Digitais e Laboratorio
// ----------------------------------------------------------------------------
// Modulo: de10_lite_top
// Descricao: Wrapper fisico de producao para a Terasic DE10-Lite (MAX 10).
//            Integra sincronizadores 2-FF, debounce de botoes/chaves, LFSR
//            @ 50 MHz, divisor de clock registrado (sem gated clock), SoC MIPS
//            Pipeline com MMIO, contador BCD de 6 digitos e telemetria em LEDs.
// ============================================================================

`timescale 1ns / 1ps

module de10_lite_top #(
    parameter DATA_WIDTH                      = 32,
    parameter ADDR_WIDTH                      = 32,
    parameter MEM_DEPTH                       = 256,
    parameter INIT_FILE                       = "fpga/sort_fpga_soc.bin",
    parameter [ADDR_WIDTH-1:0] MMIO_BASE_ADDR = 32'h000003E0,
    parameter [7:0] HALT_WORD                 = 8'd15,
    parameter [7:0] SORT_WORD                 = 8'd16,
    parameter [23:0] DEFAULT_VEC              = {4'd9, 4'd5, 4'd8, 4'd2, 4'd7, 4'd1},
    parameter [31:0] LFSR_SEED                = 32'hACE1_BEEF,
    parameter SIM_MODE                        = 0,
    parameter DEBOUNCE_BITS                   = 20,
    parameter DIV_WIDTH                       = 23,
    parameter POR_BITS                        = 4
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

    // ========================================================================
    // 1. SINCRONIZADORES 2-FF E DEBOUNCE (DOMINIO MAX10_CLK1_50)
    // ========================================================================
    localparam [DEBOUNCE_BITS-1:0] DB_MAX = (SIM_MODE != 0) ?
        {{(DEBOUNCE_BITS-2){1'b0}}, 2'd3} : {DEBOUNCE_BITS{1'b1}};

    reg [1:0] key_sync0 = 2'b11;
    reg [1:0] key_sync1 = 2'b11;
    reg [9:0] sw_sync0  = 10'd0;
    reg [9:0] sw_sync1  = 10'd0;

    always @(posedge MAX10_CLK1_50) begin
        key_sync0 <= KEY;
        key_sync1 <= key_sync0;
        sw_sync0  <= SW;
        sw_sync1  <= sw_sync0;
    end

    wire rst_raw  = ~key_sync1[0];
    wire step_raw = ~key_sync1[1];

    reg                     rst_db       = 1'b0;
    reg [DEBOUNCE_BITS-1:0] rst_db_cnt   = {DEBOUNCE_BITS{1'b0}};
    reg                     step_db      = 1'b0;
    reg                     step_db_prev = 1'b0;
    reg [DEBOUNCE_BITS-1:0] step_db_cnt  = {DEBOUNCE_BITS{1'b0}};
    reg [9:0]               sw_db        = 10'd0;
    reg [9:0]               sw_cand      = 10'd0;
    reg [DEBOUNCE_BITS-1:0] sw_db_cnt    = {DEBOUNCE_BITS{1'b0}};

    always @(posedge MAX10_CLK1_50) begin
        // Debounce KEY[0] (Reset)
        if (rst_raw == rst_db) begin
            rst_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end else if (rst_db_cnt == DB_MAX) begin
            rst_db     <= rst_raw;
            rst_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end else begin
            rst_db_cnt <= rst_db_cnt + {{(DEBOUNCE_BITS-1){1'b0}}, 1'b1};
        end

        // Debounce KEY[1] (Step) + detector de borda de subida
        step_db_prev <= step_db;
        if (step_raw == step_db) begin
            step_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end else if (step_db_cnt == DB_MAX) begin
            step_db     <= step_raw;
            step_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end else begin
            step_db_cnt <= step_db_cnt + {{(DEBOUNCE_BITS-1){1'b0}}, 1'b1};
        end

        // Debounce SW[9:0]
        if (sw_sync1 != sw_cand) begin
            sw_cand   <= sw_sync1;
            sw_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end else if (sw_cand != sw_db) begin
            if (sw_db_cnt == DB_MAX) begin
                sw_db     <= sw_cand;
                sw_db_cnt <= {DEBOUNCE_BITS{1'b0}};
            end else begin
                sw_db_cnt <= sw_db_cnt + {{(DEBOUNCE_BITS-1){1'b0}}, 1'b1};
            end
        end else begin
            sw_db_cnt <= {DEBOUNCE_BITS{1'b0}};
        end
    end

    wire       step_pulse  = step_db & ~step_db_prev;
    wire       run_en      = sw_db[0];
    wire [1:0] speed_sel   = sw_db[2:1];
    wire       rand_mode   = sw_db[3];
    wire       show_cycles = sw_db[9];

    // Power-On Reset (POR) automatico no boot (~15 ciclos @ 50 MHz)
    reg [POR_BITS-1:0] por_cnt = {POR_BITS{1'b0}};
    reg                por_rst = 1'b0;

    always @(posedge MAX10_CLK1_50) begin
        if (por_cnt != {POR_BITS{1'b1}}) begin
            por_cnt <= por_cnt + {{(POR_BITS-1){1'b0}}, 1'b1};
            por_rst <= 1'b1;
        end else begin
            por_rst <= 1'b0;
        end
    end

    wire sys_rst = rst_db | por_rst;

    // ========================================================================
    // 2. GERADOR LFSR DE VETORES (50 MHz)
    // ========================================================================
    wire [23:0] mmio_vec;

    lfsr_vec_gen #(
        .LFSR_WIDTH(32),
        .SEED(LFSR_SEED),
        .DEFAULT_VEC(DEFAULT_VEC)
    ) lfsr_inst (
        .clk_fast(MAX10_CLK1_50),
        .rst_capture(sys_rst),
        .rand_mode(rand_mode),
        .vec_bus(mmio_vec)
    );

    // ========================================================================
    // 3. DIVISOR DE CLOCK REGISTRADO (SEM GATED CLOCK COMBINACIONAL)
    // ========================================================================
    reg                 done;
    reg                 done_sync0  = 1'b0;
    reg                 done_sync1  = 1'b0;
    reg [DIV_WIDTH-1:0] div_cnt     = {DIV_WIDTH{1'b0}};
    reg                 cpu_clk_reg = 1'b0;

    wire tick_3hz  = (SIM_MODE != 0) ? (div_cnt[2:0] == 3'b111) :
                                       (div_cnt == {DIV_WIDTH{1'b1}});
    wire tick_24hz = (SIM_MODE != 0) ? (div_cnt[1:0] == 2'b11) :
                                       (div_cnt[19:0] == 20'hFFFFF);

    always @(posedge MAX10_CLK1_50) begin
        if (sys_rst) begin
            done_sync0  <= 1'b0;
            done_sync1  <= 1'b0;
            div_cnt     <= {DIV_WIDTH{1'b0}};
            cpu_clk_reg <= 1'b0;
        end else begin
            done_sync0 <= done;
            done_sync1 <= done_sync0;

            if (!run_en || done_sync1) begin
                cpu_clk_reg <= 1'b0;
            end else begin
                div_cnt <= div_cnt + {{(DIV_WIDTH-1){1'b0}}, 1'b1};
                case (speed_sel)
                    2'b00:   cpu_clk_reg <= step_pulse;
                    2'b01:   if (tick_3hz)  cpu_clk_reg <= ~cpu_clk_reg;
                    2'b10:   if (tick_24hz) cpu_clk_reg <= ~cpu_clk_reg;
                    default: cpu_clk_reg <= ~cpu_clk_reg; // 25 MHz (duty 50%)
                endcase
            end
        end
    end

    wire cpu_clk = cpu_clk_reg;

    // ========================================================================
    // 4. INSTANCIA DO SOC MIPS PIPELINE COM MMIO
    // ========================================================================
    wire [ADDR_WIDTH-1:0] pc;
    wire [DATA_WIDTH-1:0] instr;
    wire [DATA_WIDTH-1:0] alu_result;
    wire [DATA_WIDTH-1:0] dmem_data;
    wire                  dmem_write_enable;
    wire                  stall_active;
    wire                  flush_active;

    mips_pipeline_soc #(
        .DATA_WIDTH(DATA_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .MEM_DEPTH(MEM_DEPTH),
        .INIT_FILE(INIT_FILE),
        .MMIO_BASE_ADDR(MMIO_BASE_ADDR)
    ) soc_inst (
        .clk(cpu_clk),
        .reset(sys_rst),
        .mmio_vec(mmio_vec),
        .pc(pc),
        .instr(instr),
        .alu_result(alu_result),
        .dmem_data(dmem_data),
        .dmem_write_enable(dmem_write_enable),
        .stall_active(stall_active),
        .flush_active(flush_active)
    );

    // ========================================================================
    // 5. DOMINIO CPU_CLK: CONTADOR BCD, ESPELHO DE RAM E MASCARA DE SWAP
    // ========================================================================
    reg       in_sort_phase;
    reg [3:0] bcd0, bcd1, bcd2, bcd3, bcd4, bcd5;
    reg [3:0] vec [0:5];
    reg [5:0] vec_written;
    reg [5:0] dp_mask;
    reg [2:0] dp_hold [0:5];

    wire is_vec_write = dmem_write_enable &&
                        (alu_result[ADDR_WIDTH-1:5] == {(ADDR_WIDTH-5){1'b0}}) &&
                        (alu_result[1:0] == 2'b00) &&
                        (alu_result[4:2] < 3'd6);

    wire [2:0] wr_idx = alu_result[4:2];

    integer k;
    always @(posedge cpu_clk or posedge sys_rst) begin
        if (sys_rst) begin
            done          <= 1'b0;
            in_sort_phase <= 1'b0;
            bcd0          <= 4'd0;
            bcd1          <= 4'd0;
            bcd2          <= 4'd0;
            bcd3          <= 4'd0;
            bcd4          <= 4'd0;
            bcd5          <= 4'd0;
            vec_written   <= 6'b000000;
            dp_mask       <= 6'b000000;
            for (k = 0; k < 6; k = k + 1) begin
                vec[k]     <= 4'd0;
                dp_hold[k] <= 3'd0;
            end
        end else begin
            // Contador BCD de 6 digitos (satura em 999999)
            if (!done) begin
                if (bcd0 != 4'd9) begin
                    bcd0 <= bcd0 + 4'd1;
                end else if (bcd1 != 4'd9) begin
                    bcd0 <= 4'd0;
                    bcd1 <= bcd1 + 4'd1;
                end else if (bcd2 != 4'd9) begin
                    bcd0 <= 4'd0;
                    bcd1 <= 4'd0;
                    bcd2 <= bcd2 + 4'd1;
                end else if (bcd3 != 4'd9) begin
                    bcd0 <= 4'd0;
                    bcd1 <= 4'd0;
                    bcd2 <= 4'd0;
                    bcd3 <= bcd3 + 4'd1;
                end else if (bcd4 != 4'd9) begin
                    bcd0 <= 4'd0;
                    bcd1 <= 4'd0;
                    bcd2 <= 4'd0;
                    bcd3 <= 4'd0;
                    bcd4 <= bcd4 + 4'd1;
                end else if (bcd5 != 4'd9) begin
                    bcd0 <= 4'd0;
                    bcd1 <= 4'd0;
                    bcd2 <= 4'd0;
                    bcd3 <= 4'd0;
                    bcd4 <= 4'd0;
                    bcd5 <= bcd5 + 4'd1;
                end
            end

            // Deteccao limpa de DONE por pc[9:2] (evita falso positivo no prologo)
            if (pc[9:2] == SORT_WORD) begin
                in_sort_phase <= 1'b1;
            end

            if (in_sort_phase && (pc[9:2] == HALT_WORD)) begin
                done <= 1'b1;
            end

            // Temporizador do ponto decimal (hold de 4 ciclos por troca)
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
                vec[wr_idx]         <= dmem_data[3:0];
                vec_written[wr_idx] <= 1'b1;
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

    // ========================================================================
    // 6. MULTIPLEXACAO DOS DISPLAYS HEX5..HEX0 E TELEMETRIA LEDR[9:0]
    // ========================================================================
    wire [3:0] view_vec0 = vec_written[0] ? vec[0] : mmio_vec[23:20];
    wire [3:0] view_vec1 = vec_written[1] ? vec[1] : mmio_vec[19:16];
    wire [3:0] view_vec2 = vec_written[2] ? vec[2] : mmio_vec[15:12];
    wire [3:0] view_vec3 = vec_written[3] ? vec[3] : mmio_vec[11:8];
    wire [3:0] view_vec4 = vec_written[4] ? vec[4] : mmio_vec[7:4];
    wire [3:0] view_vec5 = vec_written[5] ? vec[5] : mmio_vec[3:0];

    wire [3:0] disp5 = show_cycles ? bcd5 : view_vec0;
    wire [3:0] disp4 = show_cycles ? bcd4 : view_vec1;
    wire [3:0] disp3 = show_cycles ? bcd3 : view_vec2;
    wire [3:0] disp2 = show_cycles ? bcd2 : view_vec3;
    wire [3:0] disp1 = show_cycles ? bcd1 : view_vec4;
    wire [3:0] disp0 = show_cycles ? bcd0 : view_vec5;

    wire z5 = (bcd5 == 4'd0);
    wire z4 = z5 && (bcd4 == 4'd0);
    wire z3 = z4 && (bcd3 == 4'd0);
    wire z2 = z3 && (bcd2 == 4'd0);
    wire z1 = z2 && (bcd1 == 4'd0);

    wire blank5 = show_cycles && z5;
    wire blank4 = show_cycles && z4;
    wire blank3 = show_cycles && z3;
    wire blank2 = show_cycles && z2;
    wire blank1 = show_cycles && z1;

    wire [5:0] disp_dp = show_cycles ? 6'b000000 : dp_mask;

    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex5 (
        .digit(disp5), .dp_on(disp_dp[5]), .blank(blank5), .seg(HEX5)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex4 (
        .digit(disp4), .dp_on(disp_dp[4]), .blank(blank4), .seg(HEX4)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex3 (
        .digit(disp3), .dp_on(disp_dp[3]), .blank(blank3), .seg(HEX3)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex2 (
        .digit(disp2), .dp_on(disp_dp[2]), .blank(blank2), .seg(HEX2)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex1 (
        .digit(disp1), .dp_on(disp_dp[1]), .blank(blank1), .seg(HEX1)
    );
    seven_seg_decoder #(.ACTIVE_LOW(1)) dec_hex0 (
        .digit(disp0), .dp_on(disp_dp[0]), .blank(1'b0),   .seg(HEX0)
    );

    assign LEDR[9]   = done;
    assign LEDR[8]   = dmem_write_enable & ~done;
    assign LEDR[7]   = stall_active & ~done;
    assign LEDR[6]   = flush_active & ~done;
    assign LEDR[5]   = run_en & ~done;
    assign LEDR[4:0] = pc[6:2];

endmodule
