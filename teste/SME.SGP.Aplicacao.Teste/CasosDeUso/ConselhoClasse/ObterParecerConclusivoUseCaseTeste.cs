using MediatR;
using Moq;
using SME.SGP.Aplicacao.Commands;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Interfaces;
using SME.SGP.Infra;
using System;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.CasosDeUso.ConselhoClasse
{
    public class ObterParecerConclusivoUseCaseTeste
    {
        private readonly Mock<IMediator> mediator = new Mock<IMediator>();
        private readonly Mock<IRepositorioConselhoClasseAlunoConsulta> repositorio = new Mock<IRepositorioConselhoClasseAlunoConsulta>();
        private readonly ObterParecerConclusivoUseCase useCase;

        public ObterParecerConclusivoUseCaseTeste()
        {
            var turma = new Turma { CodigoTurma = "1", AnoLetivo = DateTime.Now.Year };

            mediator.Setup(m => m.Send(It.IsAny<ObterTurmaPorCodigoQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(turma);
            mediator.Setup(m => m.Send(It.IsAny<ObterFechamentoTurmaPorIdAlunoCodigoQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(new FechamentoTurma { Turma = turma });
            mediator.Setup(m => m.Send(It.IsAny<ExisteConselhoClasseUltimoBimestreQuery>(), It.IsAny<CancellationToken>())).ReturnsAsync(true);
            mediator.Setup(m => m.Send(It.IsAny<GerarParecerConclusivoPorConselhoFechamentoAlunoCommand>(), It.IsAny<CancellationToken>())).ReturnsAsync(new ParecerConclusivoDto { Id = 5, Nome = "Retido por frequência" });

            useCase = new ObterParecerConclusivoUseCase(mediator.Object, repositorio.Object);
        }

        [Fact]
        public async Task Nao_deve_gerar_parecer_que_foi_limpo_manualmente()
        {
            ConfigurarConselho(parecerId: null, alteradoManual: true);

            var retorno = await Executar();

            Assert.Equal(0, retorno.Id);
            Assert.Null(retorno.Nome);
            VerificarGeracao(Times.Never());
        }

        [Fact]
        public async Task Deve_gerar_parecer_que_nunca_foi_gerado()
        {
            ConfigurarConselho(parecerId: null, alteradoManual: false);

            var retorno = await Executar();

            Assert.Equal(5, retorno.Id);
            VerificarGeracao(Times.Once());
        }

        [Fact]
        public async Task Deve_manter_parecer_alterado_manualmente()
        {
            ConfigurarConselho(parecerId: 2, alteradoManual: true);

            var retorno = await Executar();

            Assert.Equal(2, retorno.Id);
            VerificarGeracao(Times.Never());
        }

        private void ConfigurarConselho(long? parecerId, bool alteradoManual)
            => repositorio.Setup(r => r.ObterPorConselhoClasseAlunoCodigoAsync(It.IsAny<long>(), It.IsAny<string>()))
                .ReturnsAsync(new ConselhoClasseAluno { Id = 1, ConselhoClasseParecerId = parecerId, ParecerAlteradoManual = alteradoManual });

        private Task<ParecerConclusivoDto> Executar()
            => useCase.Executar(new ConselhoClasseParecerConclusivoConsultaDto(1, 1, "1", "1", false));

        private void VerificarGeracao(Times vezes)
            => mediator.Verify(m => m.Send(It.IsAny<GerarParecerConclusivoPorConselhoFechamentoAlunoCommand>(), It.IsAny<CancellationToken>()), vezes);
    }
}
