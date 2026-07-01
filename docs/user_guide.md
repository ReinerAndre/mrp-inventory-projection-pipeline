# 📖 User Guide: Pipeline de Projeção de Estoque MRP

Bem-vindo ao guia de utilização da **View de Projeção de Estoque MRP**. Este documento foi desenhado para auxiliar Analistas de Dados, Desenvolvedores de BI e o time de Planejamento de Materiais a extrair o máximo de valor deste pipeline de dados.

---

## 📌 1. Visão Geral do Produto de Dados

Esta view/script consolida todos os eventos futuros de entrada (Compras, OPs de Refile) e saída (Consumo de Produção) cruzados com o saldo em estoque atual. O resultado é uma linha do tempo contínua que mostra exatamente quanto de material teremos em qualquer data futura, evitando o risco de rupturas de chão de fábrica.

---

## 🛠️ 2. Como Utilizar (Para Times de BI)

O script foi gerado para relatório, porem está otimizado e pode ser consumido diretamente por ferramentas de visualização (Power BI, Tableau, Metabase). 

### Dicas de Modelagem Direta:
* **Filtros Obrigatórios (Performance):** É altamente recomendável aplicar filtros de Dimensão (`cd_grupo`, `cd_classe`) ou Janela de Tempo (`data_mov`) no momento da importação dos dados para evitar sobrecarga de processamento.
* **Granularidade:** A view entrega dados na granularidade de **Empresa > Item > Versão > Data do Movimento > Documento (Origem)**.

---

## 📚 3. Dicionário de Dados (Principais Métricas)

Para facilitar a criação de medidas e DAX, abaixo estão as principais colunas geradas pela camada semântica do pipeline:

| Coluna / Métrica | Tipo | Descrição de Negócio |
| :--- | :--- | :--- |
| `data_mov` | Data | Data base do movimento (Data atual para saldo, previsão de entrega para OC, data de início para OP). |
| `origem` | Texto | Identifica a natureza do fluxo: `SALDO`, `COMPRA`, `SOLICITACAO`, `PRODUCAO` ou `REFILE`. |
| `saldo_estoque` | Numérico | O saldo físico do material disponível hoje. (Será zero para datas futuras). |
| `saldo_projetado` | Numérico | **[Métrica Principal]** O saldo acumulado contínuo (*Running Total*). Indica o estoque final ao final do dia daquele evento. |
| `saldo_proj_m2` | Numérico | O saldo projetado convertido dinamicamente para Metros Quadrados. |
| `saldo_proj_kg` | Numérico | O saldo projetado convertido dinamicamente para Quilogramas. |

> **⚠️ Importante:** As colunas de conversão (Ex: `saldo_proj_m2` e `saldo_proj_kg`) retornarão `0` caso o material não pertença aos grupos configurados para conversão volumétrica/peso.

---

## 💡 4. Casos de Uso Recomendados (Dashboards)

Ao conectar esta View ao seu BI, sugerimos a construção das seguintes análises:

1. **Timeline de Risco de Ruptura (Gráfico de Linha):** * **Eixo X:** `data_mov`
   * **Eixo Y:** `saldo_projetado`
   * **Insights:** Se a linha cruzar o eixo zero (ou o estoque de segurança) para baixo, o time de Compras deve ser acionado para adiantar entregas.
2. **Análise de Imobilização de Capital (Gráfico de Barras):**
   * Avaliar materiais onde o `saldo_projetado` cresce de forma desproporcional à frente, indicando compras excessivas que afetam o fluxo de caixa.
3. **Consumo vs Abastecimento (Gráfico de Cascata / Waterfall):**
   * Mostrar os impactos diários de `entradas_oc_estoque` (Positivo) contra `saidas_op_estoque` (Negativo).

---

## 🔧 5. Troubleshooting e Manutenção

* **Valores Nulos na Projeção:** Verifique se as funções nativas de conversão de unidade (`udf_converte_unidade`) do ERP estão atualizadas e possuem as taxas de conversão (fatores) cadastradas no módulo de engenharia de produto.
* **Lentidão na Atualização (Refresh):** O cálculo de Window Function (`SUM OVER`) varre todo o histórico. Para bancos de dados com muitos anos de operação, recomenda-se materializar esta consulta em uma tabela intermediária (ETL/ELT) rodando em batch noturno.
