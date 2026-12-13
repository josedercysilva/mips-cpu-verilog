# Métricas de Síntese Quartus Prime — Pipeline Sem Controle de Hazards

Gerado automaticamente por `pipeline_sem_hazard/metricas_quartus.py` (FPGA Intel MAX 10 `10M50DAF484C7G`, alvo 50 MHz).

| Arquitetura | Status | Logic Elements (LEs) | LUTs Comb. | Registradores | $F_{\max}$ (Slow) | Setup Slack (50 MHz) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Monociclo** | Successful - Mon Dec  7 16:16:16 2026 | 13,093 / 49,760 ( 26 % ) | 7,926 / 49,760 ( 16 % ) | 9217 | 45.31 MHz | N/A |
| **Pipeline c/ Hazards** | Successful - Mon Dec  7 16:09:55 2026 | 12,424 / 49,760 ( 25 % ) | 8,312 / 49,760 ( 17 % ) | 9614 | 58.25 MHz | N/A |
| **Pipeline s/ Hazards** | Successful - Thu Dec 10 17:57:57 2026 | 12,190 / 49,760 ( 24 % ) | 8,020 / 49,760 ( 16 % ) | 9611 | 64.34 MHz | N/A |

> **Nota:** *Pipeline s/ Hazards* refere-se ao pipeline **sem controle de hazards** em hardware; *Pipeline c/ Hazards* refere-se ao pipeline **com controle de hazards** em hardware.
