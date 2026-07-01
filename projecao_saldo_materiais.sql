/* ===================================================================================================
Pipeline: Projeção de Saldo de Materiais (MRP)
Objetivo: Consolidar saldo atual, compras previstas, solicitações e ordens de produção 
          para projetar o estoque futuro, aplicando conversões de unidades métricas.
===================================================================================================
*/

SELECT 
    consulta.*, 
    -- Conversão dinâmica para Metros Quadrados (M2) baseada no grupo do material
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.saldo_estoque, 'I') END AS saldo_m2,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.entradas_oc_estoque, 'I') END AS oc_m2,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.entradas_sol_estoque, 'I') END AS sol_m2,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.entradas_refile_estoque, 'I') END AS refile_m2,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.saidas_op_estoque, 'I') END AS consumo_m2,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'M2', consulta.saldo_projetado, 'I') END AS saldo_proj_m2,
    
    -- Conversão dinâmica para Quilogramas (KG) baseada no grupo do material
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.saldo_estoque, 'I') END AS saldo_KG,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.entradas_oc_estoque, 'I') END AS oc_kg,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.entradas_sol_estoque, 'I') END AS sol_kg,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.entradas_refile_estoque, 'I') END AS refile_kg,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.saidas_op_estoque, 'I') END AS consumo_kg,
    CASE WHEN consulta.um_estoque != 'MT' AND consulta.cd_grupo NOT IN (1,2) THEN 0 ELSE
        udf_converte_unidade(consulta.empresa, consulta.item, consulta.versao, 'KG', consulta.saldo_projetado, 'I') END AS saldo_proj_kg

FROM (
    /* CTE 1: Isola e centraliza a base de itens ativos e filtrados 
    Garante manutenção facilitada e reduz o volume de dados nas etapas seguintes 
    */
    WITH cte_base_item AS (
        SELECT 
            comp.empresa,
            comp.componente AS item,
            comp.versao
        FROM erp_prod.op_componente comp
        INNER JOIN erp_prod.op_recurso rec
            ON comp.empresa = rec.empresa
            AND comp.op = rec.op
            AND comp.etapa_aplicacao = rec.etapa
        INNER JOIN erp_prod.ordem_producao op
            ON op.empresa = comp.empresa
            AND op.op = comp.op 
        INNER JOIN dw.dim_item estitem
            ON estitem.empresa = op.empresa
            AND estitem.codigo = op.produto 
            AND estitem.tipo_ficha IN (1,4,5,7)
        WHERE comp.empresa >= 5
          AND comp.empresa IN (:filtro_empresa)
          AND comp.componente IN (:filtro_item)
          AND comp.versao IN (:filtro_versao)
          AND rec.situacao NOT IN ('C', 'E', 'P')
        GROUP BY comp.empresa, comp.componente, comp.versao
    ),
    
    /* CTE 2: Consolidação de todos os eventos de entrada e saída (Supply e Manufacturing)
    Une Saldos, Compras, Solicitações e Ordens de Produção em um modelo de fatos
    */
    cte_movimentos AS (
        -- 1. Saldo Atual em Estoque
        SELECT 
            estsaldos.empresa,
            TO_DATE('01/01/2022', 'DD/MM/YYYY') AS data_mov,
            estsaldos.item,
            estsaldos.versao,
            NULL AS docto,
            SUM(estsaldos.quantidade) AS qtde,
            'SALDO' AS origem
        FROM erp_estoque.saldo_atual estsaldos
        INNER JOIN cte_base_item
            ON cte_base_item.empresa = estsaldos.empresa
            AND cte_base_item.item = estsaldos.item
            AND cte_base_item.versao = estsaldos.versao
        WHERE estsaldos.quantidade > 0
        GROUP BY estsaldos.empresa, estsaldos.item, estsaldos.versao

        UNION ALL

        -- 2. Entradas: Compras Previstas (Ordens de Compra)
        SELECT 
            c.empresa,
            c.previsao_ent AS data_mov,
            c.item,
            c.versao,
            c.pedido AS docto,
            CASE 
                WHEN c.unidade_compra = i.unidade THEN c.quantidade
                ELSE udf_converte_unidade(c.empresa, c.item, c.versao, c.unidade_compra, c.quantidade, 'C')
            END AS qtde,
            'COMPRA' AS origem
        FROM erp_compras.ordem_compra c
        INNER JOIN cte_base_item
            ON cte_base_item.empresa = c.empresa
            AND cte_base_item.item = c.item
            AND cte_base_item.versao = c.versao
        INNER JOIN dw.dim_item i 
            ON i.empresa = c.empresa 
            AND i.codigo = c.item
        WHERE c.situacao = 'P'

        UNION ALL

        -- 3. Entradas: Solicitações de Compra (Pipeline inicial)
        SELECT 
            r.empresa,
            r.previsao_uso AS data_mov,
            r.item,
            r.versao,
            r.requisicao AS docto,
            CASE 
                WHEN r.unidade_compra = i.unidade THEN r.qtde
                ELSE udf_converte_unidade(r.empresa, r.item, r.versao, r.unidade_compra, r.qtde, 'C')
            END AS qtde,
            'SOLICITACAO' AS origem
        FROM erp_compras.solicitacao_compra r
        INNER JOIN cte_base_item
            ON cte_base_item.empresa = r.empresa
            AND cte_base_item.item = r.item
            AND cte_base_item.versao = r.versao
        INNER JOIN dw.dim_item i 
            ON i.empresa = r.empresa 
            AND i.codigo = r.item
        WHERE r.atendida IN ('N','P')

        UNION ALL

        -- 4. Saídas: Necessidade de Produção (Consumo Chão de Fábrica)
        SELECT 
            rec.empresa,
            rec.data_prog_ini AS data_mov,
            cp.componente AS item,
            cp.versao,
            cp.op AS docto,
            (cp.total_aplicado * -1) AS qtde,
            CASE WHEN rec.etapa != 10 THEN 'PRODUCAO' ELSE 'PROD REFILE' END AS origem
        FROM erp_prod.op_componente cp
        INNER JOIN erp_prod.op_recurso rec
            ON cp.empresa = rec.empresa
            AND cp.op = rec.op
            AND cp.etapa_aplicacao = rec.etapa
        INNER JOIN cte_base_item
            ON cp.empresa = cte_base_item.empresa
            AND cp.componente = cte_base_item.item
            AND cp.versao = cte_base_item.versao
        INNER JOIN erp_prod.ordem_producao op
            ON op.empresa = cp.empresa
            AND op.op = cp.op
        INNER JOIN dw.dim_item pa
            ON pa.empresa = op.empresa
            AND pa.codigo = op.produto
            AND pa.tipo_item IN (4,16,5)
        WHERE rec.situacao NOT IN ('C','E', 'P')
       
        UNION ALL

        -- 5. Entradas: OPs de Refile (Retorno de material)
        SELECT 
            op.empresa,
            rec.data_prog_ini AS data_mov,
            op.produto AS item,
            op.versao,
            op.op AS docto,
            op.quantidade AS qtde,
            'REFILE' AS origem
        FROM erp_prod.op_componente cpm
        INNER JOIN erp_prod.ordem_producao op
            ON cpm.empresa = op.empresa
            AND cpm.op = op.op
        INNER JOIN erp_prod.op_recurso rec
            ON cpm.empresa = rec.empresa
            AND cpm.op = rec.op
            AND cpm.etapa_aplicacao = rec.etapa  
            AND rec.situacao NOT IN ('C','E', 'P')
        INNER JOIN dw.dim_item estitem
            ON estitem.empresa = op.empresa
            AND estitem.codigo = op.produto 
            AND estitem.grupo IN (1,2)
        INNER JOIN cte_base_item
            ON op.empresa = cte_base_item.empresa
            AND op.produto = cte_base_item.item
            AND op.versao = cte_base_item.versao  
    )
    
    /* Bloco Principal: Agrupamento por dimensionalidade e cálculo de Running Total 
    */
    SELECT 
        m.empresa,
        TRUNC(m.data_mov) AS data_mov,
        m.item,
        m.versao,
        udf_descricao_item(m.empresa, m.item, m.versao) AS ds_item,
        grp.codigo AS cd_grupo, grp.descricao AS ds_grupo,
        sgrp.codigo AS cd_subgrupo, sgrp.descricao AS ds_subgrupo,
        cls.codigo AS cd_classe, cls.descricao AS ds_classe,
        fml.codigo AS cd_familia, fml.descricao AS ds_familia,
        m.docto,
        m.origem,
        it.unidade AS um_estoque,
        ROUND(SUM(CASE WHEN m.origem = 'SALDO' THEN m.qtde ELSE 0 END), 2) AS saldo_estoque,
        ROUND(SUM(CASE WHEN m.origem = 'COMPRA' THEN m.qtde ELSE 0 END), 2) AS entradas_oc_estoque,
        ROUND(SUM(CASE WHEN m.origem = 'SOLICITACAO' THEN m.qtde ELSE 0 END), 2) AS entradas_sol_estoque,
        ROUND(SUM(CASE WHEN m.origem = 'REFILE' THEN m.qtde ELSE 0 END), 2) AS entradas_refile_estoque,
        ROUND(SUM(CASE WHEN m.origem = 'PRODUCAO' THEN m.qtde ELSE 0 END), 2) AS saidas_op_estoque,
        
        -- Window Function para calcular o Saldo Projetado Acumulado (Running Total)
        ROUND(
            SUM(SUM(m.qtde)) OVER (
                PARTITION BY m.item, m.versao 
                ORDER BY m.data_mov, m.docto 
                ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
            ), 2
        ) AS saldo_projetado

    FROM cte_movimentos m
    INNER JOIN dw.dim_item it
        ON m.empresa = it.empresa
        AND m.item = it.codigo 
    INNER JOIN dw.dim_versao ver
        ON m.empresa = ver.empresa
        AND m.item = ver.produto
        AND m.versao = ver.versao
    INNER JOIN dw.dim_grupo grp
        ON grp.empresa = it.empresa
        AND grp.codigo = it.grupo  
    INNER JOIN dw.dim_subgrupo sgrp
        ON sgrp.empresa = it.empresa
        AND sgrp.codigo = it.subgrupo 
        AND sgrp.grupo = it.grupo  
    LEFT JOIN dw.dim_classe cls
        ON cls.empresa = it.empresa
        AND cls.codigo = it.classe_produto   
    LEFT JOIN dw.dim_familia fml
        ON fml.empresa = it.empresa
        AND fml.codigo = it.familia
        
    GROUP BY 
        m.empresa, m.data_mov, m.item, m.versao, 
        grp.codigo, grp.descricao,
        sgrp.codigo, sgrp.descricao,
        cls.codigo, cls.descricao,
        fml.codigo, fml.descricao,
        m.docto, m.origem, it.unidade
    ORDER BY 
        m.item, m.versao, m.data_mov ASC
) consulta
WHERE consulta.cd_grupo IN (:filtro_grupo)
  AND consulta.cd_subgrupo IN (:filtro_subgrupo)
  AND consulta.cd_classe IN (:filtro_classe)
  AND consulta.cd_familia IN (:filtro_familia);