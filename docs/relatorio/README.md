# Relatório Técnico — Entrega Final (IEEEtran)

Relatório consolidado da disciplina de Arquitetura de Sistemas Digitais e Laboratório (UFAM / FEEC), compilado com **Tectonic** no padrão **IEEE Conference (`IEEEtran`)**.

## Estrutura

- `relatorio_entrega_final.tex`: documento principal.
- `100-secoes/`: seções modulares (`100-metadados.tex` a `110-bibliografia.tex`).
- `000-figuras/`: figuras, diagramas e gráficos do relatório.
- `200-bib/`: base bibliográfica (`referencias.bib`) e estilos IEEE.
- `compilar.sh`: script de compilação.

## Compilação

```bash
make -C docs relatorio
# ou diretamente:
./docs/relatorio/compilar.sh
```

Saída gerada: `docs/relatorio/relatorio_entrega_final.pdf`.
