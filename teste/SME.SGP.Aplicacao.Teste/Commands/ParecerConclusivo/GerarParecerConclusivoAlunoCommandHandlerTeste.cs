using MediatR;
using Moq;
using SME.SGP.Aplicacao.Queries;
using SME.SGP.Dominio;
using System;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.Commands.ParecerConclusivo
{
    public class GerarParecerConclusivoAlunoCommandHandlerTeste
    {
        private readonly Mock<IMediator> mediator = new Mock<IMediator>();
        private readonly GerarParecerConclusivoAlunoCommandHandler handler;
        private readonly Turma turma = new Turma { Id = 1, CodigoTurma = "1", AnoLetivo = DateTime.Now.Year, ModalidadeCodigo = Modalidade.Fundamental };
        private readonly List<ConselhoClasseParecerConclusivo> pareceres = new List<ConselhoClasseParecerConclusivo>
        {
            new ConselhoClasseParecerConclusivo { Id = 4, Nome = "Retido" },
            new ConselhoClasseParecerConclusivo { Id = 7, Nome = "Promovido", Aprovado = true }
        };

        public GerarParecerConclusivoAlunoCommandHandlerTeste()
        {
            mediator.Setup(m => m.Send(It.IsAny<ObterTurmaComUeEDrePorCodigoQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(turma);
            mediator.Setup(m => m.Send(It.IsAny<VerificaNotasTodosComponentesCurricularesQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(true);
            mediator.Setup(m => m.Send(It.IsAny<ObterPareceresConclusivosPorTurmaQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(pareceres);
            handler = new GerarParecerConclusivoAlunoCommandHandler(mediator.Object);
        }

        [Fact]
        public async Task Deve_remover_parecer_gerado_pelo_sistema_quando_nao_for_possivel_calcular()
        {
            ConfigurarParecerCalculado(null);

            var retorno = await Executar(parecerAtual: 4, alteradoManual: false);

            Assert.Equal(0, retorno.Id);
            VerificarPersistencia(null, Times.Once());
        }

        [Fact]
        public async Task Deve_preservar_parecer_informado_pelo_usuario_quando_nao_for_possivel_calcular()
        {
            ConfigurarParecerCalculado(null);

            var retorno = await Executar(parecerAtual: 7, alteradoManual: true);

            Assert.Equal(7, retorno.Id);
            Assert.Equal("Promovido", retorno.Nome);
            VerificarNenhumaPersistencia();
        }

        [Fact]
        public async Task Nao_deve_persistir_quando_nao_houver_parecer_atual_nem_calculado()
        {
            ConfigurarParecerCalculado(null);

            var retorno = await Executar(parecerAtual: null, alteradoManual: false);

            Assert.Equal(0, retorno.Id);
            VerificarNenhumaPersistencia();
        }

        [Fact]
        public async Task Deve_persistir_parecer_calculado()
        {
            ConfigurarParecerCalculado(pareceres[1]);

            var retorno = await Executar(parecerAtual: null, alteradoManual: false);

            Assert.Equal(7, retorno.Id);
            VerificarPersistencia(7, Times.Once());
        }

        private void ConfigurarParecerCalculado(ConselhoClasseParecerConclusivo parecer)
            => mediator.Setup(m => m.Send(It.IsAny<ObterParecerConclusivoAlunoQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(parecer);

        private Task<Infra.ParecerConclusivoDto> Executar(long? parecerAtual, bool alteradoManual)
        {
            var conselhoClasseAluno = new ConselhoClasseAluno
            {
                Id = 10,
                AlunoCodigo = "1",
                ConselhoClasseParecerId = parecerAtual,
                ParecerAlteradoManual = alteradoManual,
                ConselhoClasse = new Dominio.ConselhoClasse { FechamentoTurma = new FechamentoTurma { Turma = turma } }
            };

            return handler.Handle(new GerarParecerConclusivoAlunoCommand(conselhoClasseAluno, 1), CancellationToken.None);
        }

        private void VerificarPersistencia(long? parecerId, Times vezes)
            => mediator.Verify(m => m.Send(It.Is<PersistirParecerConclusivoCommand>(c => c.ConselhoClasseAlunoId == 10 && c.ParecerConclusivoId == parecerId && !c.ParecerAlteradoManual), It.IsAny<CancellationToken>()), vezes);

        private void VerificarNenhumaPersistencia()
            => mediator.Verify(m => m.Send(It.IsAny<PersistirParecerConclusivoCommand>(), It.IsAny<CancellationToken>()), Times.Never);
    }
}
