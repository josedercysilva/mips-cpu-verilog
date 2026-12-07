# ============================================================================
# Universidade Federal do Amazonas - UFAM
# Faculdade de Engenharia Eletrica e da Computacao - FEEC
# Restricoes Temporais (TimeQuest / quartus_sta) — DE10-Lite Wrapper
# Alvo: Terasic DE10-Lite / Intel MAX 10 (10M50DAF484C7G)
# ============================================================================

# Clock principal da placa (50 MHz -> T = 20.000 ns)
create_clock -name MAX10_CLK1_50 -period 20.000 [get_ports {MAX10_CLK1_50}]

# Clock gerado pelo divisor registrado cpu_clk_reg (pior caso: 25 MHz -> T = 40.000 ns)
create_generated_clock -name cpu_clk \
    -source [get_ports {MAX10_CLK1_50}] \
    -divide_by 2 \
    [get_registers {cpu_clk_reg}]

derive_clock_uncertainty

# I/Os assincronos de interface humana (botoes, chaves, LEDs e displays 7-seg)
set_false_path -from [get_ports {KEY[*] SW[*]}]
set_false_path -to   [get_ports {LEDR[*] HEX0[*] HEX1[*] HEX2[*] HEX3[*] HEX4[*] HEX5[*]}]

# Travessia CDC 2-FF: done (cpu_clk) -> done_sync0 (MAX10_CLK1_50)
set_false_path -from [get_registers {done}] -to [get_registers {done_sync0}]

# Vetor capturado pelo LFSR so altera enquanto sys_rst=1 (cpu_clk parado em 0);
# durante a execucao do SoC e estatico.
set_false_path -from [get_registers {lfsr_inst|*}] -to [get_clocks {cpu_clk}]
