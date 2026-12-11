-- hotfix: 160200 (ticket 188881) Notificações de aceite de itinerância marcadas como lidas ficam sem Aceitar/Recusar
-- Reabre (status 1 = Não lida) as notificações de ação de Registro de Itinerância de 2026 marcadas como lidas
-- com o nível do workflow ainda aguardando aprovação, mais os 2 workflows de 2025 do ticket (48454459 e 48455713).

UPDATE notificacao AS n
   SET status       = 1,
       alterado_em  = now() AT TIME ZONE 'America/Sao_Paulo',
       alterado_por = 'Sistema',
       alterado_rf  = '0'
  FROM wf_aprovacao_nivel_notificacao wnn
  JOIN wf_aprovacao_nivel wn ON wn.id = wnn.wf_aprovacao_nivel_id
  JOIN wf_aprovacao w        ON w.id = wn.wf_aprovacao_id
 WHERE wnn.notificacao_id = n.id
   AND n.categoria = 2
   AND n.status = 2
   AND NOT n.excluida
   AND wn.status = 1
   AND w.tipo = 7
   AND (w.ano = 2026 OR w.id IN (48454459, 48455713))
   AND NOT w.excluido;
