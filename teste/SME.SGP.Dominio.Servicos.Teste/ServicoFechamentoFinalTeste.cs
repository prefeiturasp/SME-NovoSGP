using MediatR;
using Moq;
using SME.SGP.Aplicacao;
using SME.SGP.Dominio.Enumerados;
using SME.SGP.Dominio.Interfaces;
using SME.SGP.Infra;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Dominio.Servicos.Teste
{
    public class ServicoFechamentoFinalTeste
    {
        private const long COMPONENTE = 2;
        private readonly Mock<IMediator> mediator = new();
        private readonly List<ConsolidacaoNotaAlunoCommand> consolidacoes = new();

        [Theory]
        [InlineData(1)]
        [InlineData(30)]
        public async Task Deve_enviar_consolidacao_final_de_todos_os_alunos(int quantidadeAlunos)
        {
            var alunos = Enumerable.Range(1, quantidadeAlunos).Select(a => a.ToString()).ToList();
            var fechamento = new FechamentoTurmaDisciplina { DisciplinaId = COMPONENTE, FechamentoTurma = new FechamentoTurma { TurmaId = 101 } };
            fechamento.FechamentoAlunos.AddRange(alunos.Select(a => new FechamentoAluno { AlunoCodigo = a }));
            var notas = alunos.Select(a => new FechamentoFinalSalvarItemDto { AlunoRf = a, ComponenteCurricularCodigo = COMPONENTE, Nota = 7 }).ToList();
            var turma = new Turma { Id = 101, CodigoTurma = "1", AnoLetivo = DateTime.Today.Year, ModalidadeCodigo = Modalidade.Fundamental, TipoTurma = TipoTurma.EdFisica };

            await CriarServico().SalvarAsync(fechamento, turma, new Usuario { CodigoRf = "1", Nome = "Teste" }, notas, false);

            Assert.Equal(alunos, consolidacoes.Select(c => c.AlunoCodigo));
            Assert.All(consolidacoes, c => Assert.Null(c.Bimestre));
            Assert.All(consolidacoes, c => Assert.Equal(7, c.Nota));
        }

        private ServicoFechamentoFinal CriarServico()
        {
            Configurar<TurmaEmPeriodoAbertoQuery, bool>(true);
            Configurar<ObterUsuarioLogadoQuery, Usuario>(new Usuario());
            Configurar<ObterComponentesCurricularesPorIdsUsuarioLogadoQuery, IEnumerable<DisciplinaDto>>(new[] { new DisciplinaDto { Id = COMPONENTE } });
            Configurar<ObterNotaTipoValorPorTurmaIdQuery, NotaTipoValor>(new NotaTipoValor { TipoNota = TipoNota.Nota });
            Configurar<ObterConselhoClasseAlunosNotaPorFechamentoIdQuery, IEnumerable<ConselhoClasseAlunosNotaPorFechamentoIdDto>>(new List<ConselhoClasseAlunosNotaPorFechamentoIdDto>());

            // Simula a demora do EOL: nenhum envio pode depender dessa resposta
            mediator.Setup(m => m.Send(It.IsAny<ObterAlunoPorTurmaAlunoCodigoQuery>(), It.IsAny<CancellationToken>()))
                .Returns(async () => { await Task.Delay(200); return new AlunoPorTurmaResposta(); });

            mediator.Setup(m => m.Send(It.IsAny<ConsolidacaoNotaAlunoCommand>(), It.IsAny<CancellationToken>()))
                .Callback<IRequest<bool>, CancellationToken>((c, _) => consolidacoes.Add((ConsolidacaoNotaAlunoCommand)c))
                .ReturnsAsync(true);

            return new ServicoFechamentoFinal(new Mock<IRepositorioFechamentoTurmaDisciplina>().Object,
                                              new Mock<IRepositorioFechamentoTurma>().Object,
                                              new Mock<IRepositorioFechamentoAluno>().Object,
                                              new Mock<IRepositorioFechamentoNota>().Object,
                                              new Mock<IRepositorioTipoCalendarioConsulta>().Object,
                                              new Mock<IRepositorioEvento>().Object,
                                              new Mock<IServicoUsuario>().Object,
                                              new Mock<IUnitOfWork>().Object,
                                              mediator.Object,
                                              new Mock<IRepositorioCache>().Object);
        }

        private void Configurar<TRequest, TRetorno>(TRetorno retorno) where TRequest : IRequest<TRetorno>
            => mediator.Setup(m => m.Send(It.IsAny<TRequest>(), It.IsAny<CancellationToken>())).ReturnsAsync(retorno);
    }
}
