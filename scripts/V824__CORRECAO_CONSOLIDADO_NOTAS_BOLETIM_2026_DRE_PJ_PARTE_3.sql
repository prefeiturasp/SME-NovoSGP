-- hotfix: 163149 Boletins e atas de 2026 com nota em branco, final ausente ou valor diferente do digitado
-- Script 38 de 44 (V787 a V830): DRE PJ (109000), parte 3 de 5.
-- Dividido em grupos de cerca de 400 turmas, cada um na sua transação, para não passar do limite de conexão.
-- Alinha o consolidado do conselho de classe (lido por boletim e ata) com a nota vigente de cada estudante:
-- a do conselho de classe, se houver, senão a do fechamento.
-- Se houver mais de uma linha de nota para o mesmo componente e bimestre, vale a última gravada.
-- Não apaga registros e pode ser executado mais de uma vez: só altera o que estiver diferente.
-- Executar somente depois de publicada a correção de código do mesmo hotfix.
-- Não entram: estudantes sem registro no consolidado, Ed. Física da EJA e notas cujo tipo (nota/conceito) difere do consolidado.

SET LOCAL lock_timeout = '60s';
SET LOCAL statement_timeout = 0;
SET LOCAL jit = off;
SET LOCAL random_page_cost = 1.1; -- com o padrão do servidor (4), cada turma lê a fechamento_nota inteira em vez de usar o índice

DO $$
DECLARE
    v_turma              record;
    v_lote               record;
    v_turmas_lidas       int       := 0;
    -- notas a atualizar
    v_upd_id             bigint[]  := '{}';
    v_upd_aluno          bigint[]  := '{}';
    v_upd_nota_atual     numeric[] := '{}';
    v_upd_conceito_atual bigint[]  := '{}';
    v_upd_nota           numeric[] := '{}';
    v_upd_conceito       bigint[]  := '{}';
    -- notas a incluir
    v_ins_aluno          bigint[]  := '{}';
    v_ins_bimestre       int[]     := '{}';
    v_ins_componente     bigint[]  := '{}';
    v_ins_nota           numeric[] := '{}';
    v_ins_conceito       bigint[]  := '{}';
    v_alterados          bigint[]  := '{}';
    v_qtd_atualizadas    bigint;
    v_qtd_incluidas      bigint;
BEGIN
    -- 1) Leitura, turma a turma: nenhum registro fica bloqueado nesta fase
    FOR v_turma IN
        SELECT t.id, t.modalidade_codigo
          FROM turma t
          JOIN ue ON ue.id = t.ue_id
          JOIN dre ON dre.id = ue.dre_id AND dre.dre_id = '109000' -- PJ
         WHERE t.ano_letivo = 2026
           AND t.id % 5 = 2 -- parte 3 de 5
           AND t.modalidade_codigo IN (3, 5, 6) -- EJA, Fundamental e Médio
           AND t.tipo_turma = 1                 -- Regular
           AND EXISTS (SELECT 1 FROM fechamento_turma ft WHERE ft.turma_id = t.id AND NOT ft.excluido)
         ORDER BY t.id
    LOOP
        WITH fechamentos AS MATERIALIZED (
            SELECT ft.id, coalesce(pe.bimestre, 0) AS bimestre -- 0 = nota final
              FROM fechamento_turma ft
              LEFT JOIN periodo_escolar pe ON pe.id = ft.periodo_escolar_id
             WHERE ft.turma_id = v_turma.id
               AND NOT ft.excluido
        ), notas_fechamento AS MATERIALIZED (
            SELECT DISTINCT ON (f.bimestre, fa.aluno_codigo, fn.disciplina_id)
                   f.bimestre, fa.aluno_codigo, fn.disciplina_id AS componente_id, fn.nota, fn.conceito_id
              FROM fechamentos f
              JOIN fechamento_turma_disciplina ftd ON ftd.fechamento_turma_id = f.id AND NOT ftd.excluido
              JOIN fechamento_aluno fa ON fa.fechamento_turma_disciplina_id = ftd.id AND NOT fa.excluido
              JOIN fechamento_nota fn ON fn.fechamento_aluno_id = fa.id AND NOT fn.excluido
             ORDER BY f.bimestre, fa.aluno_codigo, fn.disciplina_id, coalesce(fn.alterado_em, fn.criado_em) DESC, fn.id DESC
        ), notas_conselho AS MATERIALIZED (
            SELECT DISTINCT ON (f.bimestre, cca.aluno_codigo, ccn.componente_curricular_codigo)
                   f.bimestre, cca.aluno_codigo, ccn.componente_curricular_codigo AS componente_id, ccn.nota, ccn.conceito_id
              FROM fechamentos f
              JOIN conselho_classe cc ON cc.fechamento_turma_id = f.id AND NOT cc.excluido
              JOIN conselho_classe_aluno cca ON cca.conselho_classe_id = cc.id AND NOT cca.excluido
              JOIN conselho_classe_nota ccn ON ccn.conselho_classe_aluno_id = cca.id AND NOT ccn.excluido
             ORDER BY f.bimestre, cca.aluno_codigo, ccn.componente_curricular_codigo, coalesce(ccn.alterado_em, ccn.criado_em) DESC, ccn.id DESC
        ), conselho_preenchido AS MATERIALIZED (
            SELECT * FROM notas_conselho WHERE nota IS NOT NULL OR conceito_id IS NOT NULL
        ), vigentes AS MATERIALIZED (
            SELECT * FROM conselho_preenchido
            UNION ALL
            SELECT nf.*
              FROM notas_fechamento nf
             WHERE (nf.nota IS NOT NULL OR nf.conceito_id IS NOT NULL)
               AND NOT EXISTS (SELECT 1
                                 FROM conselho_preenchido cp
                                WHERE cp.bimestre = nf.bimestre
                                  AND cp.aluno_codigo = nf.aluno_codigo
                                  AND cp.componente_id = nf.componente_id)
        ), alunos AS MATERIALIZED (
            SELECT aluno_codigo, max(id) AS id
              FROM consolidado_conselho_classe_aluno_turma
             WHERE turma_id = v_turma.id
               AND NOT excluido
             GROUP BY aluno_codigo
        ), consolidadas AS MATERIALIZED ( -- linha mais recente, que é a exibida no boletim
            SELECT DISTINCT ON (a.aluno_codigo, coalesce(n.bimestre, 0), n.componente_curricular_id)
                   a.aluno_codigo, coalesce(n.bimestre, 0) AS bimestre, n.componente_curricular_id AS componente_id,
                   n.id, n.nota, n.conceito_id
              FROM consolidado_conselho_classe_aluno_turma a
              JOIN consolidado_conselho_classe_aluno_turma_nota n ON n.consolidado_conselho_classe_aluno_turma_id = a.id
             WHERE a.turma_id = v_turma.id
               AND NOT a.excluido
             ORDER BY a.aluno_codigo, coalesce(n.bimestre, 0), n.componente_curricular_id, n.id DESC
        ), divergencias AS (
            SELECT a.id AS aluno_id, v.bimestre, v.componente_id, v.nota, v.conceito_id,
                   c.id AS nota_id, c.nota AS nota_atual, c.conceito_id AS conceito_atual
              FROM vigentes v
              JOIN alunos a ON a.aluno_codigo = v.aluno_codigo
              JOIN componente_curricular comp ON comp.id = v.componente_id AND comp.permite_lancamento_nota
              LEFT JOIN consolidadas c ON c.aluno_codigo = v.aluno_codigo
                                      AND c.bimestre = v.bimestre
                                      AND c.componente_id = v.componente_id
             WHERE NOT (v_turma.modalidade_codigo = 3 AND v.componente_id = 6) -- Ed. Física da EJA: nota convertida em conceito
               AND (c.id IS NULL
                    OR (c.nota IS NULL AND c.conceito_id IS NULL)
                    OR ((c.nota IS NULL) = (v.nota IS NULL)
                        AND (c.conceito_id IS NULL) = (v.conceito_id IS NULL)
                        AND (c.nota IS DISTINCT FROM v.nota OR c.conceito_id IS DISTINCT FROM v.conceito_id)))
        )
        SELECT array_agg(nota_id)        FILTER (WHERE nota_id IS NOT NULL) AS upd_id,
               array_agg(aluno_id)       FILTER (WHERE nota_id IS NOT NULL) AS upd_aluno,
               array_agg(nota_atual)     FILTER (WHERE nota_id IS NOT NULL) AS upd_nota_atual,
               array_agg(conceito_atual) FILTER (WHERE nota_id IS NOT NULL) AS upd_conceito_atual,
               array_agg(nota)           FILTER (WHERE nota_id IS NOT NULL) AS upd_nota,
               array_agg(conceito_id)    FILTER (WHERE nota_id IS NOT NULL) AS upd_conceito,
               array_agg(aluno_id)       FILTER (WHERE nota_id IS NULL) AS ins_aluno,
               array_agg(bimestre)       FILTER (WHERE nota_id IS NULL) AS ins_bimestre,
               array_agg(componente_id)  FILTER (WHERE nota_id IS NULL) AS ins_componente,
               array_agg(nota)           FILTER (WHERE nota_id IS NULL) AS ins_nota,
               array_agg(conceito_id)    FILTER (WHERE nota_id IS NULL) AS ins_conceito
          INTO v_lote
          FROM divergencias;

        IF v_lote.upd_id IS NOT NULL THEN
            v_upd_id             := v_upd_id             || v_lote.upd_id;
            v_upd_aluno          := v_upd_aluno          || v_lote.upd_aluno;
            v_upd_nota_atual     := v_upd_nota_atual     || v_lote.upd_nota_atual;
            v_upd_conceito_atual := v_upd_conceito_atual || v_lote.upd_conceito_atual;
            v_upd_nota           := v_upd_nota           || v_lote.upd_nota;
            v_upd_conceito       := v_upd_conceito       || v_lote.upd_conceito;
        END IF;

        IF v_lote.ins_aluno IS NOT NULL THEN
            v_ins_aluno      := v_ins_aluno      || v_lote.ins_aluno;
            v_ins_bimestre   := v_ins_bimestre   || v_lote.ins_bimestre;
            v_ins_componente := v_ins_componente || v_lote.ins_componente;
            v_ins_nota       := v_ins_nota       || v_lote.ins_nota;
            v_ins_conceito   := v_ins_conceito   || v_lote.ins_conceito;
        END IF;

        -- Mantém tráfego na conexão durante a leitura
        v_turmas_lidas := v_turmas_lidas + 1;
        IF v_turmas_lidas % 100 = 0 THEN
            RAISE NOTICE 'DRE PJ 3/5: % turmas lidas', v_turmas_lidas;
        END IF;
    END LOOP;

    -- 2) Gravação em bloco: só se o valor ainda for o mesmo que foi lido
    WITH atualizadas AS (
        UPDATE consolidado_conselho_classe_aluno_turma_nota n
           SET nota = u.nota,
               conceito_id = u.conceito_id
          FROM unnest(v_upd_id, v_upd_aluno, v_upd_nota_atual, v_upd_conceito_atual, v_upd_nota, v_upd_conceito)
               AS u(id, aluno_id, nota_atual, conceito_atual, nota, conceito_id)
         WHERE n.id = u.id
           AND n.nota IS NOT DISTINCT FROM u.nota_atual
           AND n.conceito_id IS NOT DISTINCT FROM u.conceito_atual
        RETURNING u.aluno_id
    )
    SELECT count(*), coalesce(array_agg(DISTINCT aluno_id), '{}') INTO v_qtd_atualizadas, v_alterados FROM atualizadas;

    WITH incluidas AS (
        INSERT INTO consolidado_conselho_classe_aluno_turma_nota
               (consolidado_conselho_classe_aluno_turma_id, bimestre, componente_curricular_id, nota, conceito_id)
        SELECT i.aluno_id, nullif(i.bimestre, 0), i.componente_id, i.nota, i.conceito_id
          FROM unnest(v_ins_aluno, v_ins_bimestre, v_ins_componente, v_ins_nota, v_ins_conceito)
               AS i(aluno_id, bimestre, componente_id, nota, conceito_id)
         WHERE NOT EXISTS (SELECT 1
                             FROM consolidado_conselho_classe_aluno_turma_nota n
                            WHERE n.consolidado_conselho_classe_aluno_turma_id = i.aluno_id
                              AND coalesce(n.bimestre, 0) = i.bimestre
                              AND n.componente_curricular_id = i.componente_id)
        RETURNING consolidado_conselho_classe_aluno_turma_id AS aluno_id
    )
    SELECT count(*), v_alterados || coalesce(array_agg(DISTINCT aluno_id), '{}') INTO v_qtd_incluidas, v_alterados FROM incluidas;

    UPDATE consolidado_conselho_classe_aluno_turma
       SET alterado_em  = now() AT TIME ZONE 'America/Sao_Paulo',
           alterado_por = 'Sistema',
           alterado_rf  = '0'
     WHERE id = ANY (v_alterados);

    RAISE NOTICE 'Consolidado 2026, DRE PJ 3/5: % notas atualizadas e % incluídas', v_qtd_atualizadas, v_qtd_incluidas;
END $$;
