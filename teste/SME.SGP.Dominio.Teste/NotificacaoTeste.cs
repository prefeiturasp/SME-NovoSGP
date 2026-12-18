using Xunit;

namespace SME.SGP.Dominio.Teste
{
    public class NotificacaoTeste
    {
        [Theory]
        [InlineData(NotificacaoCategoria.Alerta)]
        [InlineData(NotificacaoCategoria.Aviso)]
        [InlineData(NotificacaoCategoria.Informe)]
        public void DeveMarcarComoLidaNotificacaoNaoLidaQueNaoEhDeAcao(NotificacaoCategoria categoria)
        {
            var notificacao = new Notificacao()
            {
                Categoria = categoria
            };

            notificacao.MarcarComoLida();

            Assert.Equal(NotificacaoStatus.Lida, notificacao.Status);
        }

        [Fact]
        public void NaoDeveMarcarComoLidaNotificacaoDeAcaoPendenteDeAprovacao()
        {
            var notificacao = new Notificacao()
            {
                Categoria = NotificacaoCategoria.Workflow_Aprovacao,
                Codigo = 7649442
            };

            var excecao = Assert.Throws<NegocioException>(() => notificacao.MarcarComoLida());

            Assert.Contains("é de ação e não pode ser marcada como lida", excecao.Message);
            Assert.Equal(NotificacaoStatus.Pendente, notificacao.Status);
            Assert.True(notificacao.DeveAprovar);
        }

        [Theory]
        [InlineData(NotificacaoStatus.Lida)]
        [InlineData(NotificacaoStatus.Aceita)]
        [InlineData(NotificacaoStatus.Reprovada)]
        public void NaoDeveMarcarComoLidaNotificacaoDeAcaoJaTratada(NotificacaoStatus status)
        {
            var notificacao = new Notificacao()
            {
                Categoria = NotificacaoCategoria.Workflow_Aprovacao,
                Status = status
            };

            Assert.Throws<NegocioException>(() => notificacao.MarcarComoLida());
            Assert.Equal(status, notificacao.Status);
        }

        [Theory]
        [InlineData(NotificacaoCategoria.Alerta)]
        [InlineData(NotificacaoCategoria.Aviso)]
        [InlineData(NotificacaoCategoria.Informe)]
        public void NaoDeveMarcarComoLidaNotificacaoJaLida(NotificacaoCategoria categoria)
        {
            var notificacao = new Notificacao()
            {
                Categoria = categoria,
                Status = NotificacaoStatus.Lida
            };

            Assert.Throws<NegocioException>(() => notificacao.MarcarComoLida());
            Assert.Equal(NotificacaoStatus.Lida, notificacao.Status);
        }

        [Theory]
        [InlineData(NotificacaoCategoria.Alerta, NotificacaoStatus.Pendente, true)]
        [InlineData(NotificacaoCategoria.Aviso, NotificacaoStatus.Pendente, true)]
        [InlineData(NotificacaoCategoria.Informe, NotificacaoStatus.Pendente, true)]
        [InlineData(NotificacaoCategoria.Workflow_Aprovacao, NotificacaoStatus.Pendente, false)]
        [InlineData(NotificacaoCategoria.Workflow_Aprovacao, NotificacaoStatus.Lida, false)]
        [InlineData(NotificacaoCategoria.Workflow_Aprovacao, NotificacaoStatus.Aceita, false)]
        [InlineData(NotificacaoCategoria.Workflow_Aprovacao, NotificacaoStatus.Reprovada, false)]
        [InlineData(NotificacaoCategoria.Alerta, NotificacaoStatus.Lida, false)]
        [InlineData(NotificacaoCategoria.Aviso, NotificacaoStatus.Lida, false)]
        [InlineData(NotificacaoCategoria.Informe, NotificacaoStatus.Lida, false)]
        public void PodeMarcarComoLidaDeveConsiderarCategoriaEStatus(NotificacaoCategoria categoria, NotificacaoStatus status, bool esperado)
        {
            var notificacao = new Notificacao()
            {
                Categoria = categoria,
                Status = status
            };

            Assert.Equal(esperado, notificacao.PodeMarcarComoLida);
        }

        [Theory]
        [InlineData(NotificacaoCategoria.Alerta)]
        [InlineData(NotificacaoCategoria.Aviso)]
        [InlineData(NotificacaoCategoria.Informe)]
        [InlineData(NotificacaoCategoria.Workflow_Aprovacao)]
        public void PodeMarcarComoLidaDeveSerCoerenteComMarcarComoLida(NotificacaoCategoria categoria)
        {
            var notificacao = new Notificacao()
            {
                Categoria = categoria
            };

            var podeMarcar = notificacao.PodeMarcarComoLida;
            var excecao = Record.Exception(() => notificacao.MarcarComoLida());

            Assert.Equal(podeMarcar, excecao is null);
        }

        [Fact]
        public void DeveAprovarSomenteNotificacaoDeAcaoNaoLida()
        {
            Assert.True(new Notificacao { Categoria = NotificacaoCategoria.Workflow_Aprovacao }.DeveAprovar);
            Assert.False(new Notificacao { Categoria = NotificacaoCategoria.Workflow_Aprovacao, Status = NotificacaoStatus.Aceita }.DeveAprovar);
            Assert.False(new Notificacao { Categoria = NotificacaoCategoria.Aviso }.DeveAprovar);
        }
    }
}
