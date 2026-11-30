-- =============================================================================
-- Migração Flyway (entrega 1 do HotFix 161324). Executada pela pipeline.
-- Gerada de 05-solucao/HOTFIX-161324-04-insert-frequencia-091626-019202.sql (sem BEGIN/COMMIT: o Flyway já abre a transação).
-- Qualquer EXCEPTION desfaz tudo e a pipeline falha, sem gravar nada.
-- HOTFIX 161324 - [SGP] Problema na frequência 2024
-- Script 4: devolve à tabela PRINCIPAL a frequência por aluno (Causa A) das
--           EMEIs 091626 e 019202, que foi movida para as tabelas por ano.
-- Mesmo método da V784 (EMEI 091618).
--
-- Escopo: frequência por aluno das turmas das EMEIs abaixo, medida em 26/11/2026:
--   EMEI 091626 - 2024 - 7A..7L (inclui 7K 2654393, caso Davi)
--   EMEI 019202 - 2024 - 7A..7N (inclui 7J 2654352, caso Daniel)
--   EMEI 019202 - 2023 - 7A..7N (inclui 7J 2519196, caso Daniel)
--   2024: 26 turmas, 140149 linhas (139409 ativas, 29327 faltas)
--   2023: 14 turmas, 86916 linhas (86452 ativas, 19852 faltas)
--   Compensação por aula ligada a essas linhas: 0 nos dois anos.
--   Por turma: 03-queries/resultado-75-frequencia-por-turma.txt
--
-- Independe da V785, mas o caso só aparece certo na tela com os dois.
-- =============================================================================

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '30min';

-- ----------------------------------------------------------------------------- 2024
DO $$
DECLARE
    v_turmas  varchar[] := ARRAY[
        '2654342', '2654344', '2654345', '2654346', '2654347', '2654348', '2654349',
        '2654350', '2654351', '2654352', '2654353', '2654354', '2654355', '2654356',
        '2654381', '2654382', '2654383', '2654384', '2654386', '2654388', '2654389',
        '2654390', '2654391', '2654392', '2654393', '2654394'];
    v_esperado_rfa  bigint := 140149;
    v_esperado_caaa bigint := 0;
    v_qtd     bigint;
    v_aulas   bigint[];
BEGIN
    SELECT count(*), array_agg(DISTINCT aula_id) INTO v_qtd, v_aulas
      FROM registro_frequencia_aluno_2024 WHERE ano_letivo = 2024 AND turma_id = ANY (v_turmas);
    IF v_qtd <> v_esperado_rfa THEN
        RAISE EXCEPTION '2024 origem: esperado % linhas em registro_frequencia_aluno_2024, encontrado %', v_esperado_rfa, v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno p
     WHERE p.id IN (SELECT id FROM registro_frequencia_aluno_2024 WHERE ano_letivo = 2024 AND turma_id = ANY (v_turmas));
    IF v_qtd > 0 THEN RAISE EXCEPTION '2024 conflito: % ids já existem na principal', v_qtd; END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd > 0 THEN
        RAISE EXCEPTION '2024 conflito: % linhas na principal para as mesmas aulas (frequência regravada?)', v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno_2024 r
     WHERE r.ano_letivo = 2024 AND r.turma_id = ANY (v_turmas)
       AND (NOT EXISTS (SELECT 1 FROM aula a WHERE a.id = r.aula_id)
            OR NOT EXISTS (SELECT 1 FROM registro_frequencia f WHERE f.id = r.registro_frequencia_id));
    IF v_qtd > 0 THEN RAISE EXCEPTION '2024 integridade: % linhas sem aula ou sem registro_frequencia', v_qtd; END IF;

    INSERT INTO registro_frequencia_aluno
           (id, valor, codigo_aluno, numero_aula, registro_frequencia_id,
            criado_em, criado_por, criado_rf, alterado_em, alterado_por, alterado_rf,
            excluido, migrado, aula_id)
    OVERRIDING SYSTEM VALUE
    SELECT  r.id, r.valor, r.codigo_aluno, r.numero_aula, r.registro_frequencia_id,
            r.criado_em, r.criado_por, r.criado_rf, r.alterado_em, r.alterado_por, r.alterado_rf,
            coalesce(r.excluido, false), coalesce(r.migrado, false), r.aula_id
      FROM registro_frequencia_aluno_2024 r
     WHERE r.ano_letivo = 2024 AND r.turma_id = ANY (v_turmas);
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> v_esperado_rfa THEN RAISE EXCEPTION '2024 insert: esperado %, inserido %', v_esperado_rfa, v_qtd; END IF;
    RAISE NOTICE 'registro_frequencia_aluno (2024): % linhas inseridas', v_qtd;

    INSERT INTO compensacao_ausencia_aluno_aula
           (id, compensacao_ausencia_aluno_id, registro_frequencia_aluno_id, numero_aula, data_aula,
            criado_em, criado_por, alterado_em, alterado_por, criado_rf, alterado_rf, excluido)
    OVERRIDING SYSTEM VALUE
    SELECT  c.id, c.compensacao_ausencia_aluno_id, c.registro_frequencia_aluno_id, c.numero_aula, c.data_aula,
            c.criado_em, c.criado_por, c.alterado_em, c.alterado_por, c.criado_rf, c.alterado_rf, c.excluido
      FROM compensacao_ausencia_aluno_aula_2024 c
     WHERE c.registro_frequencia_aluno_id IN (SELECT id FROM registro_frequencia_aluno_2024 WHERE ano_letivo = 2024 AND turma_id = ANY (v_turmas))
       AND NOT EXISTS (SELECT 1 FROM compensacao_ausencia_aluno_aula p WHERE p.id = c.id);
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> v_esperado_caaa THEN RAISE EXCEPTION '2024 compensação: esperado %, inserido %', v_esperado_caaa, v_qtd; END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd <> v_esperado_rfa THEN RAISE EXCEPTION '2024 pós-checagem: esperado %, encontrado %', v_esperado_rfa, v_qtd; END IF;
END $$;

-- ----------------------------------------------------------------------------- 2023
DO $$
DECLARE
    v_turmas  varchar[] := ARRAY[
        '2519127', '2519131', '2519139', '2519145', '2519152', '2519181', '2519182',
        '2519188', '2519193', '2519196', '2519213', '2519216', '2519227', '2519230'];
    v_esperado_rfa  bigint := 86916;
    v_esperado_caaa bigint := 0;
    v_qtd     bigint;
    v_aulas   bigint[];
BEGIN
    SELECT count(*), array_agg(DISTINCT aula_id) INTO v_qtd, v_aulas
      FROM registro_frequencia_aluno_2023 WHERE ano_letivo = 2023 AND turma_id = ANY (v_turmas);
    IF v_qtd <> v_esperado_rfa THEN
        RAISE EXCEPTION '2023 origem: esperado % linhas em registro_frequencia_aluno_2023, encontrado %', v_esperado_rfa, v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno p
     WHERE p.id IN (SELECT id FROM registro_frequencia_aluno_2023 WHERE ano_letivo = 2023 AND turma_id = ANY (v_turmas));
    IF v_qtd > 0 THEN RAISE EXCEPTION '2023 conflito: % ids já existem na principal', v_qtd; END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd > 0 THEN
        RAISE EXCEPTION '2023 conflito: % linhas na principal para as mesmas aulas (frequência regravada?)', v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno_2023 r
     WHERE r.ano_letivo = 2023 AND r.turma_id = ANY (v_turmas)
       AND (NOT EXISTS (SELECT 1 FROM aula a WHERE a.id = r.aula_id)
            OR NOT EXISTS (SELECT 1 FROM registro_frequencia f WHERE f.id = r.registro_frequencia_id));
    IF v_qtd > 0 THEN RAISE EXCEPTION '2023 integridade: % linhas sem aula ou sem registro_frequencia', v_qtd; END IF;

    INSERT INTO registro_frequencia_aluno
           (id, valor, codigo_aluno, numero_aula, registro_frequencia_id,
            criado_em, criado_por, criado_rf, alterado_em, alterado_por, alterado_rf,
            excluido, migrado, aula_id)
    OVERRIDING SYSTEM VALUE
    SELECT  r.id, r.valor, r.codigo_aluno, r.numero_aula, r.registro_frequencia_id,
            r.criado_em, r.criado_por, r.criado_rf, r.alterado_em, r.alterado_por, r.alterado_rf,
            coalesce(r.excluido, false), coalesce(r.migrado, false), r.aula_id
      FROM registro_frequencia_aluno_2023 r
     WHERE r.ano_letivo = 2023 AND r.turma_id = ANY (v_turmas);
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> v_esperado_rfa THEN RAISE EXCEPTION '2023 insert: esperado %, inserido %', v_esperado_rfa, v_qtd; END IF;
    RAISE NOTICE 'registro_frequencia_aluno (2023): % linhas inseridas', v_qtd;

    INSERT INTO compensacao_ausencia_aluno_aula
           (id, compensacao_ausencia_aluno_id, registro_frequencia_aluno_id, numero_aula, data_aula,
            criado_em, criado_por, alterado_em, alterado_por, criado_rf, alterado_rf, excluido)
    OVERRIDING SYSTEM VALUE
    SELECT  c.id, c.compensacao_ausencia_aluno_id, c.registro_frequencia_aluno_id, c.numero_aula, c.data_aula,
            c.criado_em, c.criado_por, c.alterado_em, c.alterado_por, c.criado_rf, c.alterado_rf, c.excluido
      FROM compensacao_ausencia_aluno_aula_2023 c
     WHERE c.registro_frequencia_aluno_id IN (SELECT id FROM registro_frequencia_aluno_2023 WHERE ano_letivo = 2023 AND turma_id = ANY (v_turmas))
       AND NOT EXISTS (SELECT 1 FROM compensacao_ausencia_aluno_aula p WHERE p.id = c.id);
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> v_esperado_caaa THEN RAISE EXCEPTION '2023 compensação: esperado %, inserido %', v_esperado_caaa, v_qtd; END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd <> v_esperado_rfa THEN RAISE EXCEPTION '2023 pós-checagem: esperado %, encontrado %', v_esperado_rfa, v_qtd; END IF;
END $$;

-- Conferência após a migração (somente leitura), por turma:
-- SELECT a.turma_id, count(*) total, sum((NOT r.excluido)::int) ativas,
--        sum((r.valor = 2 AND NOT r.excluido)::int) faltas
--   FROM registro_frequencia_aluno r JOIN aula a ON a.id = r.aula_id
--  WHERE a.turma_id IN ('2654393','2654352','2519196') GROUP BY 1;
-- Esperado: 2654393 4493/4298/797 | 2654352 5735/5706/963 | 2519196 5957/5957/1067
