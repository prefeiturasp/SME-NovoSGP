-- =============================================================================
-- Migração Flyway (entrega 1 do HotFix 161324). Executada pela pipeline.
-- Gerada de 05-solucao/HOTFIX-161324-01-insert-tabelas-principais.sql (sem BEGIN/COMMIT: o Flyway já abre a transação).
-- Qualquer EXCEPTION desfaz tudo e a pipeline falha, sem gravar nada.
-- HOTFIX 161324 - [SGP] Problema na frequência 2024
-- Script 1/2: devolve à tabela PRINCIPAL os registros de frequência por aluno
--             de 2024 que foram movidos para as tabelas por ano.
--
-- Escopo (somente o caso do hotfix):
--   EMEI 091618 (OLGA MARIA GERMANO MARTINS DOMINGOS) - ano letivo 2024
--   Turmas 7A, 7B, 7C, 7D, 7E, 7F (únicas da UE com frequência em 2024)
--
-- Origem  : registro_frequencia_aluno_2024       -> registro_frequencia_aluno
--           compensacao_ausencia_aluno_aula_2024 -> compensacao_ausencia_aluno_aula
-- Esperado: 30.414 linhas de frequência (29.674 ativas + 740 já excluídas)
--           0 linhas de compensação (a UE não tem compensação por aula em 2024)
--           Valores medidos em 23/11/2026 na réplica de prod.
--
-- O script é atômico: qualquer divergência dispara EXCEPTION e nada é gravado.
-- Os mesmos ids são mantidos (OVERRIDING SYSTEM VALUE), então as FKs e
-- referências existentes continuam válidas.
-- =============================================================================

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '15min';

DO $$
DECLARE
    v_turmas   varchar[] := ARRAY['2658083','2658092','2658095','2658199','2658208','2658226'];
    v_esperado_rfa  bigint := 30414;
    v_esperado_caaa bigint := 0;
    v_qtd      bigint;
    v_aulas    bigint[];
    v_ids_rfa  bigint[];
BEGIN
    -- ---------------------------------------------------------------- pré-checagens
    SELECT count(*), array_agg(id), array_agg(DISTINCT aula_id)
      INTO v_qtd, v_ids_rfa, v_aulas
      FROM registro_frequencia_aluno_2024
     WHERE ano_letivo = 2024 AND turma_id = ANY (v_turmas);

    IF v_qtd <> v_esperado_rfa THEN
        RAISE EXCEPTION 'Origem: esperado % linhas em registro_frequencia_aluno_2024, encontrado %', v_esperado_rfa, v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE id = ANY (v_ids_rfa);
    IF v_qtd > 0 THEN
        RAISE EXCEPTION 'Conflito: % ids já existem em registro_frequencia_aluno', v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd > 0 THEN
        RAISE EXCEPTION 'Conflito: % linhas já existem em registro_frequencia_aluno para as mesmas aulas (frequência regravada?)', v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd
      FROM registro_frequencia_aluno_2024 r
     WHERE r.id = ANY (v_ids_rfa)
       AND (NOT EXISTS (SELECT 1 FROM aula a WHERE a.id = r.aula_id)
            OR NOT EXISTS (SELECT 1 FROM registro_frequencia f WHERE f.id = r.registro_frequencia_id));
    IF v_qtd > 0 THEN
        RAISE EXCEPTION 'Integridade: % linhas sem aula ou sem registro_frequencia', v_qtd;
    END IF;

    -- ---------------------------------------------------------------- frequência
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
    IF v_qtd <> v_esperado_rfa THEN
        RAISE EXCEPTION 'Insert frequência: esperado %, inserido %', v_esperado_rfa, v_qtd;
    END IF;
    RAISE NOTICE 'registro_frequencia_aluno: % linhas inseridas', v_qtd;

    -- ---------------------------------------------------------------- compensação
    -- (varre compensacao_ausencia_aluno_aula_2024 uma vez: a tabela só tem índice na PK)
    INSERT INTO compensacao_ausencia_aluno_aula
           (id, compensacao_ausencia_aluno_id, registro_frequencia_aluno_id, numero_aula, data_aula,
            criado_em, criado_por, alterado_em, alterado_por, criado_rf, alterado_rf, excluido)
    OVERRIDING SYSTEM VALUE
    SELECT  c.id, c.compensacao_ausencia_aluno_id, c.registro_frequencia_aluno_id, c.numero_aula, c.data_aula,
            c.criado_em, c.criado_por, c.alterado_em, c.alterado_por, c.criado_rf, c.alterado_rf, c.excluido
      FROM compensacao_ausencia_aluno_aula_2024 c
     WHERE c.registro_frequencia_aluno_id = ANY (v_ids_rfa)
       AND NOT EXISTS (SELECT 1 FROM compensacao_ausencia_aluno_aula p WHERE p.id = c.id);

    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> v_esperado_caaa THEN
        RAISE EXCEPTION 'Insert compensação: esperado %, inserido %', v_esperado_caaa, v_qtd;
    END IF;
    RAISE NOTICE 'compensacao_ausencia_aluno_aula: % linhas inseridas', v_qtd;

    -- ---------------------------------------------------------------- pós-checagem
    SELECT count(*) INTO v_qtd FROM registro_frequencia_aluno WHERE aula_id = ANY (v_aulas);
    IF v_qtd <> v_esperado_rfa THEN
        RAISE EXCEPTION 'Pós-checagem: esperado % linhas na principal, encontrado %', v_esperado_rfa, v_qtd;
    END IF;
END $$;

-- Conferência após a migração (somente leitura):
-- SELECT count(*) total, sum((NOT excluido)::int) ativas, sum((valor = 2 AND NOT excluido)::int) faltas
--   FROM registro_frequencia_aluno
--  WHERE aula_id IN (SELECT id FROM aula WHERE turma_id IN ('2658083','2658092','2658095','2658199','2658208','2658226'));
-- Esperado: total 30414 / ativas 29674
