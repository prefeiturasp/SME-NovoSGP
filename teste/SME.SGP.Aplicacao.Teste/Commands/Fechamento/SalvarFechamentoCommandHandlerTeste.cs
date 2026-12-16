using MediatR;
using Moq;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Enumerados;
using SME.SGP.Dominio.Interfaces;
using SME.SGP.Infra;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.Commands
{
    public class SalvarFechamentoCommandHandlerTeste
    {
        private const long COMPONENTE = 2;
        private readonly Mock<IMediator> mediator = new();
        private readonly List<ConsolidacaoNotaAlunoCommand> consolidacoes = new();

        [Theory]
        [InlineData(Modalidade.Fundamental, 4)]
        [InlineData(Modalidade.EJA, 2)]
        public async Task Deve_consolidar_fechamento_final_sem_bimestre(Modalidade modalidade, int ultimoBimestre)
        {
            await Salvar(modalidade, ultimoBimestre, ehFinal: true);

            Assert.Equal(2, consolidacoes.Count);
            Assert.All(consolidacoes, c => Assert.Null(c.Bimestre));
            Assert.Equal(new double?[] { 6, 8 }, consolidacoes.Select(c => c.Nota));
        }

        [Theory]
        [InlineData(Modalidade.Fundamental, 4)]
        [InlineData(Modalidade.Fundamental, 1)]
        [InlineData(Modalidade.EJA, 2)]
        public async Task Deve_consolidar_fechamento_bimestral_no_proprio_bimestre(Modalidade modalidade, int bimestre)
        {
            await Salvar(modalidade, bimestre, ehFinal: false);

            Assert.Equal(2, consolidacoes.Count);
            Assert.All(consolidacoes, c => Assert.Equal(bimestre, c.Bimestre));
        }

        private async Task Salvar(Modalidade modalidade, int bimestre, bool ehFinal)
        {
            var periodoEscolar = new PeriodoEscolar { Id = 10, Bimestre = bimestre, PeriodoInicio = DateTime.Today.AddDays(-30), PeriodoFim = DateTime.Today };
            var turma = new Turma
            {
                Id = 101,
                CodigoTurma = "1",
                AnoLetivo = DateTime.Today.Year,
                ModalidadeCodigo = modalidade,
                TipoTurma = TipoTurma.EdFisica,
                Ue = new Ue { CodigoUe = "1", Dre = new SME.SGP.Dominio.Dre { CodigoDre = "1" } }
            };

            Configurar<ObterUsuarioLogadoQuery, Usuario>(new Usuario { CodigoRf = "1", Nome = "Teste" });
            Configurar<ObterTurmaComUeEDrePorCodigoQuery, Turma>(turma);
            Configurar<ObterNotaTipoValorPorTurmaIdQuery, NotaTipoValor>(new NotaTipoValor { TipoNota = TipoNota.Nota });
            Configurar<ObterPeriodoFechamentoPorCalendarioIdQuery, FechamentoDto>(new FechamentoDto
            {
                FechamentosBimestres = new List<FechamentoBimestreDto>
                {
                    new() { Bimestre = bimestre, PeriodoEscolar = periodoEscolar, InicioDoFechamento = DateTime.Today, FinalDoFechamento = DateTime.Today }
                }
            });
            Configurar<ObterParametroSistemaPorTipoEAnoQuery, ParametrosSistema>(new ParametrosSistema { Ativo = false });
            Configurar<ObterComponentesCurricularesPorIdsQuery, IEnumerable<DisciplinaDto>>(new[] { new DisciplinaDto { Id = COMPONENTE } });
            Configurar<ObterAlunosPorTurmaQuery, IEnumerable<AlunoPorTurmaResposta>>(new List<AlunoPorTurmaResposta>());
            mediator.Setup(m => m.Send(It.IsAny<ConsolidacaoNotaAlunoCommand>(), It.IsAny<CancellationToken>()))
                .Callback<IRequest<bool>, CancellationToken>((c, _) => consolidacoes.Add((ConsolidacaoNotaAlunoCommand)c))
                .ReturnsAsync(true);

            var handler = new SalvarFechamentoCommandHandler(new Mock<IUnitOfWork>().Object, mediator.Object, new Mock<IRepositorioFechamentoNota>().Object,
                new Mock<IRepositorioFechamentoTurma>().Object, new Mock<IRepositorioFechamentoAluno>().Object, new Mock<IRepositorioFechamentoTurmaDisciplina>().Object);

            await handler.Handle(new SalvarFechamentoCommand(new FechamentoFinalTurmaDisciplinaDto
            {
                TurmaId = turma.CodigoTurma,
                Bimestre = ehFinal ? 0 : bimestre,
                DisciplinaId = COMPONENTE,
                EhFinal = ehFinal,
                NotaConceitoAlunos = new List<FechamentoNotaDto>
                {
                    new() { CodigoAluno = "1", DisciplinaId = COMPONENTE, Nota = 6 },
                    new() { CodigoAluno = "2", DisciplinaId = COMPONENTE, Nota = 8 }
                }
            }), CancellationToken.None);
        }

        private void Configurar<TRequest, TRetorno>(TRetorno retorno) where TRequest : IRequest<TRetorno>
            => mediator.Setup(m => m.Send(It.IsAny<TRequest>(), It.IsAny<CancellationToken>())).ReturnsAsync(retorno);
    }
}
