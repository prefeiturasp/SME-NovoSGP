using MediatR;
using Moq;
using SME.SGP.Dominio;
using SME.SGP.Infra;
using System.Collections.Generic;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.CasosDeUso
{
    public class ExecutarConsolidacaoTurmaConselhoClasseAlunoNotaMensagemTeste
    {
        private const string ALUNO = "9";
        private const long TURMA_ID = 101;
        private const long COMPONENTE = 2;
        private const long CONSELHO_ID = 50;

        private readonly Mock<IMediator> mediator = new();
        private readonly ExecutarConsolidacaoTurmaConselhoClasseAlunoUseCase useCase;
        private ConselhoClasseConsolidadoTurmaAlunoNota notaSalva;

        public ExecutarConsolidacaoTurmaConselhoClasseAlunoNotaMensagemTeste()
        {
            useCase = new ExecutarConsolidacaoTurmaConselhoClasseAlunoUseCase(mediator.Object);

            Configurar<ObterTurmaComUeEDrePorIdQuery, Turma>(new Turma { Id = TURMA_ID, CodigoTurma = "1", ModalidadeCodigo = Modalidade.Fundamental });
            Configurar<ObterTurmaItinerarioEnsinoMedioQuery, IEnumerable<TurmaItinerarioEnsinoMedioDto>>(new List<TurmaItinerarioEnsinoMedioDto>());
            Configurar<ObterTurmaCodigosAlunoPorAnoLetivoAlunoTipoTurmaQuery, string[]>(System.Array.Empty<string>());
            Configurar<ObterComponentesComNotaDeFechamentoOuConselhoQuery, IEnumerable<ComponenteCurricularDto>>(new List<ComponenteCurricularDto>());
            Configurar<ObterComponenteLancaNotaQuery, bool>(true);
            Configurar<ObterTurmaIdsPorCodigosQuery, IEnumerable<long>>(new[] { TURMA_ID });
            Configurar<ObterFechamentoTurmaPorIdTurmaQuery, FechamentoTurma>(new FechamentoTurma { Id = 1 });
            Configurar<ObterConselhoClassePorFechamentoIdQuery, Dominio.ConselhoClasse>(new Dominio.ConselhoClasse { Id = CONSELHO_ID });
            ConfigurarReplica();

            mediator.Setup(m => m.Send(It.IsAny<SalvarConselhoClasseConsolidadoTurmaAlunoNotaCommand>(), It.IsAny<CancellationToken>()))
                .Callback<IRequest<long>, CancellationToken>((c, _) => notaSalva = ((SalvarConselhoClasseConsolidadoTurmaAlunoNotaCommand)c).ConselhoClasseConsolidadoTurmaAlunoNota)
                .ReturnsAsync(1);
        }

        [Theory]
        [InlineData(3)]
        [InlineData(null)]
        public async Task Deve_gravar_nota_da_mensagem_quando_cache_e_replica_nao_possuem_a_nota(int? bimestre)
        {
            await Executar(MensagemFechamento(7, bimestre));

            Assert.Equal(7, notaSalva.Nota);
            Assert.Equal(bimestre, notaSalva.Bimestre);
        }

        [Fact]
        public async Task Deve_gravar_conceito_da_mensagem_quando_cache_e_replica_nao_possuem_o_conceito()
        {
            var mensagem = MensagemFechamento(null);
            mensagem.ConceitoId = 2;

            await Executar(mensagem);

            Assert.Null(notaSalva.Nota);
            Assert.Equal(2, notaSalva.ConceitoId);
        }

        [Fact]
        public async Task Deve_gravar_nota_da_mensagem_quando_replica_possui_valor_antigo()
        {
            ConfigurarReplica(fechamento: 4);

            await Executar(MensagemFechamento(7));

            Assert.Equal(7, notaSalva.Nota);
        }

        [Fact]
        public async Task Deve_priorizar_cache_por_ser_o_valor_mais_recente()
        {
            ConfigurarCache(new ConsolidadoConselhoClasseAlunoNotaCacheDto { NotaFechamento = 8 });

            await Executar(MensagemFechamento(7));

            Assert.Equal(8, notaSalva.Nota);
        }

        [Fact]
        public async Task Deve_manter_nota_do_conselho_quando_mensagem_for_do_fechamento()
        {
            ConfigurarReplica(conselho: 6);

            await Executar(MensagemFechamento(4));

            Assert.Equal(6, notaSalva.Nota);
        }

        [Fact]
        public async Task Deve_gravar_nota_do_conselho_da_mensagem_mesmo_com_fechamento_em_cache()
        {
            ConfigurarCache(new ConsolidadoConselhoClasseAlunoNotaCacheDto { NotaFechamento = 4 });

            await Executar(MensagemConselho(6));

            Assert.Equal(6, notaSalva.Nota);
        }

        [Fact]
        public async Task Deve_gravar_vazio_quando_nota_do_fechamento_for_removida_e_replica_estiver_atrasada()
        {
            ConfigurarReplica(fechamento: 7);

            await Executar(MensagemFechamento(null));

            Assert.Null(notaSalva.Nota);
            Assert.Null(notaSalva.ConceitoId);
        }

        [Fact]
        public async Task Deve_voltar_para_nota_do_fechamento_quando_nota_do_conselho_for_removida()
        {
            ConfigurarReplica(fechamento: 4, conselho: 6);

            await Executar(MensagemConselho(null));

            Assert.Equal(4, notaSalva.Nota);
        }

        [Fact]
        public async Task Deve_usar_replica_quando_mensagem_nao_informar_nota()
        {
            ConfigurarReplica(fechamento: 5);
            var mensagem = MensagemFechamento(null);
            mensagem.NotaInformada = false;

            await Executar(mensagem);

            Assert.Equal(5, notaSalva.Nota);
        }

        private Task Executar(MensagemConsolidacaoConselhoClasseAlunoDto mensagem)
            => useCase.Executar(new MensagemRabbit(JsonSerializer.Serialize(mensagem)));

        private static MensagemConsolidacaoConselhoClasseAlunoDto MensagemFechamento(double? nota, int? bimestre = 3)
            => new(ALUNO, TURMA_ID, bimestre, false, COMPONENTE) { NotaInformada = true, Nota = nota };

        private static MensagemConsolidacaoConselhoClasseAlunoDto MensagemConselho(double? nota)
        {
            var mensagem = MensagemFechamento(nota);
            mensagem.ConselhoClasse = true;
            return mensagem;
        }

        private void ConfigurarCache(ConsolidadoConselhoClasseAlunoNotaCacheDto cache)
            => Configurar<ObterCacheNotaConceitoConsolidacaoConselhoClasseAlunoQuery, ConsolidadoConselhoClasseAlunoNotaCacheDto>(cache);

        private void ConfigurarReplica(double? fechamento = null, double? conselho = null)
        {
            var fechamentos = new List<FechamentoNotaAlunoAprovacaoDto>();
            if (fechamento.HasValue)
                fechamentos.Add(new FechamentoNotaAlunoAprovacaoDto { AlunoCodigo = ALUNO, ComponenteCurricularId = COMPONENTE, Bimestre = 3, Nota = fechamento });

            var conselhos = new List<NotaConceitoBimestreComponenteDto>();
            if (conselho.HasValue)
                conselhos.Add(new NotaConceitoBimestreComponenteDto { AlunoCodigo = ALUNO, ConselhoClasseId = CONSELHO_ID, ComponenteCurricularCodigo = COMPONENTE, Bimestre = 3, Nota = conselho });

            Configurar<ObterNotasConceitosFechamentoPorTurmasCodigosEBimestreEAlunoCodigoQuery, IEnumerable<FechamentoNotaAlunoAprovacaoDto>>(fechamentos);
            Configurar<ObterNotasConceitosConselhoClassePorTurmasCodigosEBimestreQuery, IEnumerable<NotaConceitoBimestreComponenteDto>>(conselhos);
        }

        private void Configurar<TRequest, TRetorno>(TRetorno retorno) where TRequest : IRequest<TRetorno>
            => mediator.Setup(m => m.Send(It.IsAny<TRequest>(), It.IsAny<CancellationToken>())).ReturnsAsync(retorno);
    }
}
