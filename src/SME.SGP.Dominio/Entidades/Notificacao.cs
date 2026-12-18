namespace SME.SGP.Dominio
{
    public class Notificacao : EntidadeBase
    {
        public Notificacao()
        {
            Status = NotificacaoStatus.Pendente;
            Excluida = false;
        }

        public int Ano { get; set; }
        public NotificacaoCategoria Categoria { get; set; }
        public long Codigo { get; set; }
        public bool DeveAprovar { get { return Categoria == NotificacaoCategoria.Workflow_Aprovacao && Status == NotificacaoStatus.Pendente; } }
        public bool AnoAnterior { get => DateTimeExtension.HorarioBrasilia().Year > CriadoEm.Year; }
        public bool DeveMarcarComoLido { get { return Categoria == NotificacaoCategoria.Alerta && Status != NotificacaoStatus.Lida; } }
        public bool PodeMarcarComoLida { get { return Categoria != NotificacaoCategoria.Workflow_Aprovacao && Status == NotificacaoStatus.Pendente; } }
        public string DreId { get; set; }
        public bool Excluida { get; set; }
        public string Mensagem { get; set; }
        public bool PodeRemover { get { return (Categoria == NotificacaoCategoria.Aviso || Categoria == NotificacaoCategoria.Informe) && !Excluida; } }
        public NotificacaoStatus Status { get; set; }
        public NotificacaoTipo Tipo { get; set; }
        public string Titulo { get; set; }
        public string TurmaId { get; set; }
        public string UeId { get; set; }
        public Usuario Usuario { get; set; }
        public long? UsuarioId { get; set; }
        public WorkflowAprovacaoNivel WorkflowAprovacaoNivel { get; set; }

        public void MarcarComoLida()
        {
            if (Categoria == NotificacaoCategoria.Workflow_Aprovacao)
                throw new NegocioException($"A notificação com Código: '{Codigo}' é de ação e não pode ser marcada como lida. Utilize as opções Aceitar ou Recusar.");

            if (Status == NotificacaoStatus.Pendente)
                Status = NotificacaoStatus.Lida;
            else
                throw new NegocioException($"A notificação com Código: '{Codigo}' não pode ser marcada como lida ou já está nesse status.");
        }

        public bool MarcarComoLidaAoObterDetalhe()
        {
            if (Categoria == NotificacaoCategoria.Aviso || Categoria == NotificacaoCategoria.Informe)
            {
                Status = NotificacaoStatus.Lida;
                return true;
            }
            else return false;
        }

        public void Remover()
        {
            Excluida = true;
        }

        public bool ValidaExclusao()
        {
            if (!PodeRemover)
            {
                if (Categoria != NotificacaoCategoria.Aviso)
                    throw new NegocioException($"Somente notificações de categoria Aviso, podem ser removidas.");

                if (Excluida)
                    throw new NegocioException($"Esta notificação ja está excluída.");

                return false;
            }

            return true;
        }
    }
}