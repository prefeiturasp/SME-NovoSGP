using MediatR;
using Moq;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Interfaces;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.Comandos
{
    public class ComandosNotificacaoTeste
    {
        private readonly ComandosNotificacao comandosNotificacao;
        private readonly Mock<IRepositorioNotificacao> repositorioNotificacao;
        private readonly Mock<IMediator> mediator;

        public ComandosNotificacaoTeste()
        {
            repositorioNotificacao = new Mock<IRepositorioNotificacao>();
            mediator = new Mock<IMediator>();

            comandosNotificacao = new ComandosNotificacao(repositorioNotificacao.Object,
                                                          new Mock<IServicoNotificacao>().Object,
                                                          new Mock<IServicoUsuario>().Object,
                                                          mediator.Object);
        }

        [Fact(DisplayName = "Não deve marcar como lida notificação de ação (workflow de aprovação)")]
        public async Task NaoDeveMarcarComoLidaNotificacaoDeAcao()
        {
            var notificacao = new Notificacao { Id = 1, Codigo = 7649442, Categoria = NotificacaoCategoria.Workflow_Aprovacao };
            repositorioNotificacao.Setup(r => r.ObterPorId(1)).Returns(notificacao);

            var resultado = await comandosNotificacao.MarcarComoLida(new List<long> { 1 });

            Assert.Single(resultado);
            Assert.False(resultado.Single().Sucesso);
            Assert.Contains("é de ação e não pode ser marcada como lida", resultado.Single().Mensagem);
            Assert.Equal(NotificacaoStatus.Pendente, notificacao.Status);
            Assert.True(notificacao.DeveAprovar);
            repositorioNotificacao.Verify(r => r.Salvar(It.IsAny<Notificacao>()), Times.Never);
            mediator.Verify(m => m.Send(It.IsAny<NotificarLeituraNotificacaoCommand>(), It.IsAny<CancellationToken>()), Times.Never);
        }

        [Fact(DisplayName = "Deve marcar como lida somente as notificações que não são de ação quando enviadas em lote")]
        public async Task DeveMarcarComoLidaSomenteNotificacoesQueNaoSaoDeAcaoEmLote()
        {
            var acao = new Notificacao { Id = 1, Codigo = 10, Categoria = NotificacaoCategoria.Workflow_Aprovacao };
            var alerta = new Notificacao { Id = 2, Codigo = 20, Categoria = NotificacaoCategoria.Alerta };
            var aviso = new Notificacao { Id = 3, Codigo = 30, Categoria = NotificacaoCategoria.Aviso };

            repositorioNotificacao.Setup(r => r.ObterPorId(1)).Returns(acao);
            repositorioNotificacao.Setup(r => r.ObterPorId(2)).Returns(alerta);
            repositorioNotificacao.Setup(r => r.ObterPorId(3)).Returns(aviso);

            var resultado = await comandosNotificacao.MarcarComoLida(new List<long> { 1, 2, 3 });

            Assert.Equal(3, resultado.Count);
            Assert.False(resultado[0].Sucesso);
            Assert.True(resultado[1].Sucesso);
            Assert.True(resultado[2].Sucesso);

            Assert.Equal(NotificacaoStatus.Pendente, acao.Status);
            Assert.Equal(NotificacaoStatus.Lida, alerta.Status);
            Assert.Equal(NotificacaoStatus.Lida, aviso.Status);

            repositorioNotificacao.Verify(r => r.Salvar(acao), Times.Never);
            repositorioNotificacao.Verify(r => r.Salvar(alerta), Times.Once);
            repositorioNotificacao.Verify(r => r.Salvar(aviso), Times.Once);
        }
    }
}
