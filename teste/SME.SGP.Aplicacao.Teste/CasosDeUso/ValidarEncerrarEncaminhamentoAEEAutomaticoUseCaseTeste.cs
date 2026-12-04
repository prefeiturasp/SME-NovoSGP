using MediatR;
using Moq;
using Newtonsoft.Json;
using SME.SGP.Dominio;
using SME.SGP.Infra;
using SME.SGP.Infra.Dtos;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.CasosDeUso
{
    public class ValidarEncerrarEncaminhamentoAEEAutomaticoUseCaseTeste
    {
        private const string CODIGO_UE = "4824410";
        private const string CODIGO_ALUNO = "094668";

        private readonly Mock<IMediator> _mediator;
        private readonly ValidarEncerrarEncaminhamentoAEEAutomaticoUseCase _validarEncerrarEncaminhamentoAEEAutomaticoUseCase;

        public ValidarEncerrarEncaminhamentoAEEAutomaticoUseCaseTeste()
        {
            _mediator = new Mock<IMediator>();
            _validarEncerrarEncaminhamentoAEEAutomaticoUseCase = new ValidarEncerrarEncaminhamentoAEEAutomaticoUseCase(_mediator.Object);
        }

        [Fact]
        public async Task Deve_Validar_Situacao_Inativa_Encaminhamento_AEE()
        {
            //-> Arrange
            var alunoPorUe = new AlunoPorUeDto
            {
                CodigoAluno = "123",
                NomeAluno = "ALUNO TESTE",
                NomeSocialAluno = string.Empty,
                CodigoSituacaoMatricula = SituacaoMatriculaAluno.Transferido,
                SituacaoMatricula = "Transferido",
                DataSituacao = DateTime.UtcNow.AddDays(-1),
                CodigoTurma = 1,
                CodigoMatricula = 1,
                AnoLetivo = 2022
            };

            var matriculasTurmaAlunoEol = new List<AlunoPorUeDto>
            {
                alunoPorUe
            };

            _mediator.Setup(c => c.Send(It.IsAny<ObterMatriculasAlunoNaUEQuery>(), new CancellationToken()))
                .ReturnsAsync(matriculasTurmaAlunoEol);

            //-> Act
            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            //-> Assert
            Assert.True(retorno);
        }

        [Fact]
        public async Task Nao_Deve_Encerrar_Quando_Consulta_De_Confirmacao_Retornar_Matricula_Ativa_Na_UE_No_Ano_Atual()
        {
            // Cenário do HotFix 162899: a consulta por UE veio sem a matrícula do ano atual.
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Concluido, DateTime.Today.AddYears(-1).Year));
            ConfigurarMatriculasAnoAtual(CriarMatriculaAnoAtual(SituacaoMatriculaAluno.Rematriculado, CODIGO_UE));

            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            Assert.False(retorno);
            VerificarPublicacaoEncerramento(Times.Never());
            _mediator.Verify(m => m.Send(It.IsAny<SalvarLogViaRabbitCommand>(), It.IsAny<CancellationToken>()), Times.Once);
        }

        [Fact]
        public async Task Deve_Encerrar_Quando_Matricula_Ativa_No_Ano_Atual_For_Em_Outra_UE()
        {
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Transferido, DateTime.Today.Year));
            ConfigurarMatriculasAnoAtual(CriarMatriculaAnoAtual(SituacaoMatriculaAluno.Ativo, "999999"));

            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            Assert.True(retorno);
            VerificarPublicacaoEncerramento(Times.Once());
        }

        [Fact]
        public async Task Deve_Encerrar_Quando_Matricula_Na_UE_No_Ano_Atual_Estiver_Inativa()
        {
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Transferido, DateTime.Today.Year));
            ConfigurarMatriculasAnoAtual(CriarMatriculaAnoAtual(SituacaoMatriculaAluno.Transferido, CODIGO_UE));

            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            Assert.True(retorno);
            VerificarPublicacaoEncerramento(Times.Once());
        }

        [Fact]
        public async Task Deve_Encerrar_Quando_Aluno_Nao_Possuir_Matricula_No_Ano_Atual()
        {
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Transferido, DateTime.Today.AddYears(-1).Year));
            ConfigurarMatriculasAnoAtual();

            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            Assert.True(retorno);
            VerificarPublicacaoEncerramento(Times.Once());
        }

        [Fact]
        public async Task Nao_Deve_Encerrar_Quando_Consulta_De_Confirmacao_Falhar()
        {
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Transferido, DateTime.Today.Year));
            _mediator.Setup(c => c.Send(It.IsAny<ObterMatriculasAlunoPorCodigoEAnoQuery>(), It.IsAny<CancellationToken>()))
                .ThrowsAsync(new Exception("Falha no EOL"));

            await Assert.ThrowsAsync<Exception>(() => _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico()));

            VerificarPublicacaoEncerramento(Times.Never());
        }

        [Fact]
        public async Task Nao_Deve_Consultar_Confirmacao_Quando_Aluno_Estiver_Ativo_Na_UE()
        {
            ConfigurarMatriculasNaUE(CriarMatriculaNaUE(SituacaoMatriculaAluno.Ativo, DateTime.Today.Year));

            var retorno = await _validarEncerrarEncaminhamentoAEEAutomaticoUseCase.Executar(CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico());

            Assert.False(retorno);
            VerificarPublicacaoEncerramento(Times.Never());
            _mediator.Verify(m => m.Send(It.IsAny<ObterMatriculasAlunoPorCodigoEAnoQuery>(), It.IsAny<CancellationToken>()), Times.Never);
        }

        private void ConfigurarMatriculasNaUE(params AlunoPorUeDto[] matriculas)
            => _mediator.Setup(c => c.Send(It.IsAny<ObterMatriculasAlunoNaUEQuery>(), It.IsAny<CancellationToken>()))
                .ReturnsAsync(matriculas.ToList());

        private void ConfigurarMatriculasAnoAtual(params AlunoPorTurmaResposta[] matriculas)
            => _mediator.Setup(c => c.Send(It.Is<ObterMatriculasAlunoPorCodigoEAnoQuery>(q => q.CodigoAluno == CODIGO_ALUNO && !q.FiltrarSituacao), It.IsAny<CancellationToken>()))
                .ReturnsAsync(matriculas.ToList());

        private void VerificarPublicacaoEncerramento(Times vezes)
            => _mediator.Verify(m => m.Send(It.Is<PublicarFilaSgpCommand>(c => c.Rota == RotasRabbitSgpAEE.RotaEncerrarEncaminhamentoAEEEncerrarAutomatico), It.IsAny<CancellationToken>()), vezes);

        private static AlunoPorUeDto CriarMatriculaNaUE(SituacaoMatriculaAluno situacao, int anoLetivo)
            => new AlunoPorUeDto
            {
                CodigoAluno = CODIGO_ALUNO,
                CodigoSituacaoMatricula = situacao,
                DataSituacao = DateTime.Today.AddDays(-10),
                CodigoTurma = 1,
                CodigoMatricula = 1,
                AnoLetivo = anoLetivo
            };

        private static AlunoPorTurmaResposta CriarMatriculaAnoAtual(SituacaoMatriculaAluno situacao, string codigoEscola)
            => new AlunoPorTurmaResposta
            {
                CodigoAluno = CODIGO_ALUNO,
                CodigoSituacaoMatricula = situacao,
                DataSituacao = DateTime.Today.AddDays(-5),
                CodigoTurma = 2,
                CodigoEscola = codigoEscola
            };

        private MensagemRabbit CriarMensagemRabbitValidarEncerrarEncaminhamentoAEEAutomatico()
        {
            var filtro = new FiltroValidarEncerrarEncaminhamentoAEEAutomaticoDto(1983, CODIGO_UE, CODIGO_ALUNO, 2022);
            var json = JsonConvert.SerializeObject(filtro);

            return new MensagemRabbit(json)
            {
                Action = "sgp/encaminhamento/aee/encerrar/automatico/validar",
                UsuarioLogadoNomeCompleto = "TESTE",
                UsuarioLogadoRF = "999"
            };
        }
    }
}
