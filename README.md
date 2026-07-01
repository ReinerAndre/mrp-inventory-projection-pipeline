# 📊 Otimização de Rastreamento e Projeção de Estoque MRP (ERP para BI)

## 📌 O Desafio de Negócio (Contexto)
O time de MRP (Material Requirements Planning) enfrentava um ponto cego crítico: a ausência de uma visão consolidada do saldo futuro de matérias-primas. Os dados estavam fragmentados entre o estoque atual, a previsão de compras (Supply Chain) e o consumo planejado pelas Ordens de Produção (Chão de Fábrica). Essa falta de integração gerava riscos operacionais significativos, como rupturas de estoque que poderiam paralisar a fábrica, ou compras antecipadas desnecessárias que imobilizavam o capital de giro da companhia. Era vital construir um fluxo que projetasse essas movimentações de forma dinâmica e considerando as conversões de múltiplas unidades de medida.

## 🎯 O Objetivo
* Consolidar os fluxos de compras, solicitações, saldo atual e consumo de produção em uma única timeline.
* Calcular o Saldo Projetado futuro de forma automatizada e contínua.
* Padronizar as métricas de materiais, convertendo dinamicamente as unidades de estoque para KG e M² para viabilizar relatórios executivos.
* Munir a equipe de MRP de dados confiáveis para a tomada de decisão ágil sobre abastecimento e cronograma fabril.

## 📐 Arquitetura do Fluxo de Dados (Mermaid)
```mermaid
graph LR
    subgraph "Camada de Origem (ERP)"
        A["Módulo de Estoque (Saldos)"] --> D
        B["Módulo de Compras (OC/SOL)"] --> D
        C["Módulo de Produção (OP/Refile)"] --> D
    end

    subgraph "Camada de Processamento Lógico (SQL Avançado)"
        D["CTE: Consolidação de Movimentos"] --> E["Conversões UDF (M2 e KG)"]
        E --> F["Window Functions (Running Total)"]
    end

    subgraph "Camada de Entrega (BI)"
        F --> G["View de Projeção MRP Consolidada"]
    end
```
🛠️ A Solução Técnica
Para resolver a fragmentação dos dados mantendo alta performance, a solução utilizou modelagem analítica em SQL:

Uso de CTEs (Common Table Expressions): Implementadas para modularizar e organizar o código. A primeira CTE isola os itens alvo reduzindo a carga, e a segunda atua como uma tabela de fatos temporal unindo (UNION ALL) todas as naturezas de entrada e saída.

Window Functions (SUM() OVER(...)): Técnica avançada para criar o Running Total (cálculo de saldo acumulado contínuo), utilizando PARTITION BY para isolar por Item/Versão e ordenando pelas datas de movimento, eliminando a necessidade de sub-queries lentas (Self Joins).

Funções de Conversão Escalar (UDF): Envelopamento no nível de extração para converter as quantidades brutas para unidades analíticas globais (M² e KG) dinamicamente.

🚀 Impacto Esperado (ou Real)
Redução de Rupturas Fabris: Antecipação de cenários de falta de material, garantindo a continuidade do sequenciamento de produção.

Otimização de Capital de Giro: Prevenção contra compras excessivas geradas por "achismos" ou por falta de visibilidade do estoque futuro projetado.

Governança de Dados para o BI: Substituição de relatórios manuais pesados por um pipeline automatizado, entregando o dado limpo e modelado diretamente para o consumo de dashboards estratégicos.
