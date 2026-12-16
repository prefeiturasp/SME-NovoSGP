using MediatR;
using Moq;
using SME.SGP.Dominio.Interfaces;
using SME.SGP.Dto;
using SME.SGP.Infra;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.Commands
{
    public class ConsolidacaoNotaAlunoCommandHandlerTeste
    {
        [Theory]
        [InlineData(7.5, null, true)]
        [InlineData(null, 2L, false)]
        [InlineData(null, null, false)]
        public async Task Deve_enviar_nota_e_conceito_na_mensagem_da_fila(double? nota, long? conceitoId, bool conselhoClasse)
        {
            var mediator = new Mock<IMediator>();
            PublicarFilaSgpCommand publicado = null;
            mediator.Setup(m => m.Send(It.IsAny<ObterComponenteLancaNotaQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(true);
            mediator.Setup(m => m.Send(It.IsAny<PublicarFilaSgpCommand>(), It.IsAny<CancellationToken>()))
                .Callback<IRequest<bool>, CancellationToken>((c, _) => publicado = (PublicarFilaSgpCommand)c)
                .ReturnsAsync(true);
            var handler = new ConsolidacaoNotaAlunoCommandHandler(mediator.Object, new Mock<IRepositorioConselhoClasseNota>().Object);

            await handler.Handle(new ConsolidacaoNotaAlunoCommand(new ConsolidacaoNotaAlunoDto
            {
                AlunoCodigo = "9",
                TurmaId = 101,
                ComponenteCurricularId = 2,
                Nota = nota,
                ConceitoId = conceitoId,
                ConselhoClasse = conselhoClasse
            }), CancellationToken.None);

            var mensagem = Assert.IsType<MensagemConsolidacaoConselhoClasseAlunoDto>(publicado.Filtros);
            Assert.True(mensagem.NotaInformada);
            Assert.Equal(nota, mensagem.Nota);
            Assert.Equal(conceitoId, mensagem.ConceitoId);
            Assert.Equal(conselhoClasse, mensagem.ConselhoClasse);
        }
    }
}
