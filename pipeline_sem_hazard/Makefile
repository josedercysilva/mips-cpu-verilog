IVERILOG    := iverilog
VVP         := vvp
BUILD       := build
QUARTUS_DIR := quartus
QUARTUS_PRJ := mips_pipeline_no_hazard
QUARTUS_ENV := ../../scripts/quartus_env.sh

RTL_SRCS := \
	../src/datapath/pc.v \
	../src/datapath/adder.v \
	../src/datapath/alu.v \
	../src/datapath/reg_file.v \
	../src/datapath/sign_extend.v \
	../src/pipeline/pipe_if_id.v \
	../src/pipeline/pipe_id_ex.v \
	../src/pipeline/pipe_ex_mem.v \
	../src/pipeline/pipe_mem_wb.v \
	../src/control/main_control.v \
	../src/control/alu_control.v \
	../src/memory/instr_mem.v \
	../src/memory/data_mem.v \
	mips_pipeline_no_hazard_top.v \
	tb_mips_pipeline_no_hazard.v

.PHONY: all help asm run metrics-tb metrics-quartus metrics-quartus-parse quartus-map quartus-build quartus-clean clean distclean

all: run

help:
	@echo "Alvos disponiveis em pipeline_sem_hazard/:"
	@echo "  make help                  - Mostra esta ajuda"
	@echo "  make asm                   - Gera sort_nops.{s,bin} e sort_reordenado.{s,bin}"
	@echo "  make run                   - Simula os 3 cenarios (sort.bin, sort_nops, sort_reordenado)"
	@echo "  make metrics-tb            - Executa TBs e gera metricas_tb.md"
	@echo "  make metrics-quartus       - Executa Quartus e gera metricas_quartus.md"
	@echo "  make metrics-quartus-parse - Gera metricas_quartus.md a partir dos rpts existentes"
	@echo "  make quartus-map           - Executa Analise e Sintese (quartus_map)"
	@echo "  make quartus-build         - Executa sintese, Fitter e TimeQuest (quartus_map/fit/sta)"
	@echo "  make quartus-clean         - Remove artefatos gerados em quartus/ (preserva .qpf/.qsf/.sdc)"
	@echo "  make clean                 - Remove build/ e artefatos Quartus desnecessários para envio"
	@echo "  make distclean             - Executa clean e quartus-clean"

asm:
	python3 montar_sem_hazard.py

$(BUILD):
	mkdir -p $(BUILD)

run: asm $(BUILD)
	$(IVERILOG) -g2012 -P tb_mips_pipeline_no_hazard.INIT_FILE=\"../assembly-mips/sort.bin\" -P tb_mips_pipeline_no_hazard.VCD_FILE=\"$(BUILD)/sort_orig.vcd\" -o $(BUILD)/sim_orig.vvp $(RTL_SRCS)
	$(VVP) $(BUILD)/sim_orig.vvp
	$(IVERILOG) -g2012 -P tb_mips_pipeline_no_hazard.INIT_FILE=\"sort_nops.bin\" -P tb_mips_pipeline_no_hazard.VCD_FILE=\"$(BUILD)/sort_nops.vcd\" -o $(BUILD)/sim_nops.vvp $(RTL_SRCS)
	$(VVP) $(BUILD)/sim_nops.vvp
	$(IVERILOG) -g2012 -P tb_mips_pipeline_no_hazard.INIT_FILE=\"sort_reordenado.bin\" -P tb_mips_pipeline_no_hazard.VCD_FILE=\"$(BUILD)/sort_reordenado.vcd\" -o $(BUILD)/sim_reordenado.vvp $(RTL_SRCS)
	$(VVP) $(BUILD)/sim_reordenado.vvp

metrics-tb:
	python3 metricas_tb.py

metrics-quartus:
	python3 metricas_quartus.py

metrics-quartus-parse:
	python3 metricas_quartus.py --parse-only

quartus-map: asm
	cd $(QUARTUS_DIR) && $(QUARTUS_ENV) quartus_map $(QUARTUS_PRJ)

quartus-build: asm
	cd $(QUARTUS_DIR) && $(QUARTUS_ENV) quartus_map $(QUARTUS_PRJ)
	cd $(QUARTUS_DIR) && $(QUARTUS_ENV) quartus_fit $(QUARTUS_PRJ)
	cd $(QUARTUS_DIR) && $(QUARTUS_ENV) quartus_sta $(QUARTUS_PRJ)

quartus-clean:
	rm -rf $(QUARTUS_DIR)/db $(QUARTUS_DIR)/incremental_db $(QUARTUS_DIR)/output_files
	find $(QUARTUS_DIR) -maxdepth 1 -type f \( -name "*.qws" -o -name "*.rpt" -o -name "*.smsg" -o -name "*.summary" -o -name "*.jdi" -o -name "*.pin" -o -name "*.sld" -o -name "*.sof" -o -name "*.pof" -o -name "*.done" -o -name "*.chg" -o -name "*.qdf" -o -name "*.bak" \) -exec rm -f {} + 2>/dev/null || true

clean: quartus-clean
	rm -rf $(BUILD)

distclean: clean
