-- fix:163306 [SGP] Pendências indevidas 
-- Soft delete direto na tabela pendencia (suficiente, pois o relatorio filtra apenas por "not p.excluido")

update pendencia
set excluido = true,
    alterado_em = now(),
    alterado_por = 'Sistema',
    alterado_rf = '0'
where id in (220423752, 220478265, 219891556);