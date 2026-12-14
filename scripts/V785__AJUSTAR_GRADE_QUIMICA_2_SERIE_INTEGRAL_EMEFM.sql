-- hotfix: 163997 Professores não conseguem cadastrar a 2ª aula semanal de Química ("limite da grade curricular foi atingido")
-- Ajusta de 1 para 2 a quantidade de aulas semanais de Química (52) na grade vigente da 2ª série integral das EMEFMs,
-- conforme a carga do EOL. Se o valor já estiver diferente de 1, nenhum registro é alterado.

UPDATE grade_disciplina AS gd
   SET quantidade_aulas = 2,
       alterado_em  = NOW(),
       alterado_por = 'Sistema',
       alterado_rf  = '0'
  FROM grade AS g
 WHERE g.id = gd.grade_id
   AND g.nome = 'EMEFM - 2ª Série - Integral'
   AND g.inicio_vigencia = '2022-01-01'
   AND g.fim_vigencia IS NULL
   AND gd.ano = 2
   AND gd.componente_curricular_id = 52
   AND gd.quantidade_aulas = 1
   AND NOT gd.excluido;
