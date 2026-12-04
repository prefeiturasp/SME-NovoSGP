using MediatR;
using SME.SGP.Aplicacao.Interfaces;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Enumerados;
using SME.SGP.Infra;
using SME.SGP.Infra.Dtos;
using System;
using System.Linq;
using System.Threading.Tasks;

namespace SME.SGP.Aplicacao
{
    public class ValidarEncerrarEncaminhamentoAEEAutomaticoUseCase : AbstractUseCase, IValidarEncerrarEncaminhamentoAEEAutomaticoUseCase
    {
        public ValidarEncerrarEncaminhamentoAEEAutomaticoUseCase(IMediator mediator) : base(mediator)
        {
        }

        public async Task<bool> Executar(MensagemRabbit mensagemRabbit)
        {
            var filtro = mensagemRabbit.ObterObjetoMensagem<FiltroValidarEncerrarEncaminhamentoAEEAutomaticoDto>();
            var matriculasTurmaAlunoEol = await mediator.Send(new ObterMatriculasAlunoNaUEQuery(filtro.UeCodigo, filtro.AlunoCodigo));

            if (matriculasTurmaAlunoEol.EhNulo() || !matriculasTurmaAlunoEol.Any())
                return false;

            var estaAtivo = matriculasTurmaAlunoEol.Any(c => EhMatriculaAtiva(c.CodigoSituacaoMatricula, c.DataSituacao));

            if (estaAtivo)
                return false;

            if (await PossuiMatriculaAtivaNaUeNoAnoAtual(filtro))
            {
                await mediator.Send(new SalvarLogViaRabbitCommand(
                    $"Encerramento automático do encaminhamento AEE {filtro.EncaminhamentoId} não realizado: o EOL indicou o aluno {filtro.AlunoCodigo} inativo na UE {filtro.UeCodigo}, " +
                    "mas a consulta de confirmação retornou matrícula ativa no ano letivo atual.",
                    LogNivel.Alerta, LogContexto.WorkerRabbit));

                return false;
            }

            await mediator.Send(new PublicarFilaSgpCommand(RotasRabbitSgpAEE.RotaEncerrarEncaminhamentoAEEEncerrarAutomatico,
                new FiltroAtualizarEncaminhamentoAEEEncerramentoAutomaticoDto(filtro.EncaminhamentoId),  Guid.NewGuid(), null));
            return true;
        }

        private async Task<bool> PossuiMatriculaAtivaNaUeNoAnoAtual(FiltroValidarEncerrarEncaminhamentoAEEAutomaticoDto filtro)
        {
            var anoAtual = DateTimeExtension.HorarioBrasilia().Year;
            var matriculasAnoAtual = await mediator.Send(new ObterMatriculasAlunoPorCodigoEAnoQuery(filtro.AlunoCodigo, anoAtual, filtrarSituacao: false));

            if (matriculasAnoAtual.EhNulo())
                return false;

            return matriculasAnoAtual.Any(m => string.Equals(m.CodigoEscola?.Trim(), filtro.UeCodigo?.Trim(), StringComparison.Ordinal)
                                            && EhMatriculaAtiva(m.CodigoSituacaoMatricula, m.DataSituacao));
        }

        private bool EhMatriculaAtiva(SituacaoMatriculaAluno situacao, DateTime dataSituacao)
            => SituacoesAtivas.Contains(situacao) && dataSituacao <= DateTime.Today;

        private readonly SituacaoMatriculaAluno[] SituacoesAtivas = new[]
        {
            SituacaoMatriculaAluno.Ativo,
            SituacaoMatriculaAluno.PendenteRematricula,
            SituacaoMatriculaAluno.Rematriculado,
            SituacaoMatriculaAluno.SemContinuidade
        };
    }
}
