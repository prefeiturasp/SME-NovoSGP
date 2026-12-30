using MediatR;
using SME.SGP.Aplicacao.Queries;
using SME.SGP.Dominio;
using SME.SGP.Dto;
using SME.SGP.Infra;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;

namespace SME.SGP.Aplicacao
{
    public class GerarParecerConclusivoAlunoCommandHandler : IRequestHandler<GerarParecerConclusivoAlunoCommand, ParecerConclusivoDto>
    {
        private readonly IMediator mediator;
        
        public GerarParecerConclusivoAlunoCommandHandler(IMediator mediator)
        {
            this.mediator = mediator ?? throw new ArgumentNullException(nameof(mediator));
        }

        public async Task<ParecerConclusivoDto> Handle(GerarParecerConclusivoAlunoCommand request, CancellationToken cancellationToken)
        {
            var conselhoClasseAluno = request.ConselhoClasseAluno;
            var turma = await mediator.Send(new ObterTurmaComUeEDrePorCodigoQuery(conselhoClasseAluno.ConselhoClasse.FechamentoTurma.Turma.CodigoTurma), cancellationToken);
            var emAprovacao = await EnviarParaAprovacao(turma);

            // Se não possui notas de fechamento nem de conselho retorna um Dto vazio
            if (turma.EhCELP() || 
                !await VerificaNotasTodosComponentesCurriculares(conselhoClasseAluno.AlunoCodigo, turma, null))
                return new ParecerConclusivoDto();

            var pareceresDaTurma = await ObterPareceresDaTurma(turma);
            var parecerConclusivo =
                await mediator.Send(new ObterParecerConclusivoAlunoQuery(conselhoClasseAluno.AlunoCodigo,
                    turma.CodigoTurma, pareceresDaTurma), cancellationToken);

            if (parecerConclusivo.EhNulo())
                return await TratarParecerNaoCalculado(conselhoClasseAluno, turma, pareceresDaTurma, emAprovacao, cancellationToken);

            if (parecerConclusivo.Id == conselhoClasseAluno.ConselhoClasseParecerId)
                return new ParecerConclusivoDto()
                {
                    Id = parecerConclusivo.Id,
                    Nome = parecerConclusivo.Nome,
                    EmAprovacao = false
                };

            if (emAprovacao)
                emAprovacao = await GerarWFAprovacao(conselhoClasseAluno, parecerConclusivo.Id, pareceresDaTurma, request.UsuarioSolicitanteId);
            else
                await PersistirParecer(conselhoClasseAluno, turma, parecerConclusivo.Id, cancellationToken);

            return new ParecerConclusivoDto()
            {
                Id = parecerConclusivo.Id,
                Nome = parecerConclusivo.Nome,
                EmAprovacao = emAprovacao
            };
        }

        // Sem notas finais suficientes não há parecer a sugerir: remove o que foi gerado pelo sistema e preserva o informado pelo usuário.
        private async Task<ParecerConclusivoDto> TratarParecerNaoCalculado(ConselhoClasseAluno conselhoClasseAluno, Turma turma, IEnumerable<ConselhoClasseParecerConclusivo> pareceresDaTurma, bool emAprovacao, CancellationToken cancellationToken)
        {
            if (!conselhoClasseAluno.ConselhoClasseParecerId.HasValue)
                return new ParecerConclusivoDto();

            if (conselhoClasseAluno.ParecerAlteradoManual || emAprovacao)
                return new ParecerConclusivoDto()
                {
                    Id = conselhoClasseAluno.ConselhoClasseParecerId.Value,
                    Nome = pareceresDaTurma.FirstOrDefault(p => p.Id == conselhoClasseAluno.ConselhoClasseParecerId)?.Nome
                };

            await PersistirParecer(conselhoClasseAluno, turma, null, cancellationToken);

            return new ParecerConclusivoDto();
        }

        private async Task PersistirParecer(ConselhoClasseAluno conselhoClasseAluno, Turma turma, long? parecerConclusivoId, CancellationToken cancellationToken)
        {
            conselhoClasseAluno.ConselhoClasseParecerId = parecerConclusivoId;
            var persistirParecerConclusivoDto = new PersistirParecerConclusivoDto()
            {
                ConselhoClasseAlunoId = conselhoClasseAluno.Id,
                ConselhoClasseAlunoCodigo = conselhoClasseAluno.AlunoCodigo,
                ParecerConclusivoId = parecerConclusivoId,
                TurmaId = turma.Id,
                TurmaCodigo = turma.CodigoTurma,
                Bimestre = conselhoClasseAluno.ConselhoClasse.FechamentoTurma.PeriodoEscolar?.Bimestre,
                AnoLetivo = turma.AnoLetivo
            };
            await mediator.Send(new PersistirParecerConclusivoCommand(persistirParecerConclusivoDto), cancellationToken);
        }

        private async Task<bool> GerarWFAprovacao(ConselhoClasseAluno conselhoClasseAluno, long parecerConclusivoId, IEnumerable<ConselhoClasseParecerConclusivo> pareceresDaTurma, long usuarioSolicitanteId)
        {
            if (parecerConclusivoId == conselhoClasseAluno.ConselhoClasseParecerId)
                return false;

            var turma = conselhoClasseAluno.ConselhoClasse.FechamentoTurma.Turma;
            var parecerAnterior = pareceresDaTurma.FirstOrDefault(a => a.Id == conselhoClasseAluno.ConselhoClasseParecerId)?.Nome;
            var parecerNovo = pareceresDaTurma.FirstOrDefault(a => a.Id == parecerConclusivoId).Nome;

            var pareceresEmAprovacaoAtual = await mediator.Send(new ObterParecerConclusivoEmAprovacaoPorConselhoClasseAlunoQuery(conselhoClasseAluno.Id));
            if (!pareceresEmAprovacaoAtual.Any(parecer => parecer.ConselhoClasseParecerId == parecerConclusivoId))
                await mediator.Send(new GerarWFAprovacaoParecerConclusivoCommand(conselhoClasseAluno,
                                                                                 turma,
                                                                                 parecerConclusivoId,
                                                                                 parecerAnterior,
                                                                                 parecerNovo,
                                                                                 usuarioSolicitanteId));

            return true;
        }

        private async Task<bool> EnviarParaAprovacao(Turma turma)
        {
            return turma.AnoLetivo < DateTime.Today.Year
                && await ParametroAprovacaoAtivo(turma.AnoLetivo);
        }

        private async Task<bool> ParametroAprovacaoAtivo(int anoLetivo)
        {
            var parametro = await mediator.Send(new ObterParametroSistemaPorTipoEAnoQuery(TipoParametroSistema.AprovacaoAlteracaoParecerConclusivo, anoLetivo));
            if (parametro.EhNulo())
                throw new NegocioException($"Não localizado parametro de aprovação de alteração de parecer conclusivo para o ano {anoLetivo}");

            return parametro.Ativo;
        }

        private async Task<IEnumerable<ConselhoClasseParecerConclusivo>> ObterPareceresDaTurma(Turma turma)
        {
            var pareceresConclusivos = await mediator.Send(new ObterPareceresConclusivosPorTurmaQuery(turma));
            if (pareceresConclusivos.EhNulo() || !pareceresConclusivos.Any())
                throw new NegocioException("Não foram encontrados pareceres conclusivos para a turma!");

            return pareceresConclusivos;
        }

        public async Task<bool> VerificaNotasTodosComponentesCurriculares(string alunoCodigo, Turma turma, long? periodoEscolarId)
            => await mediator.Send(new VerificaNotasTodosComponentesCurricularesQuery(alunoCodigo, turma));


        private async Task<IEnumerable<DisciplinaDto>> ObterComponentesTurmas(string[] turmasCodigo, bool ehEnsinoEspecial, int turnoParaComponentesCurriculares)
        {
            var componentesTurma = new List<DisciplinaDto>();
            Usuario usuarioAtual = await mediator.Send(ObterUsuarioLogadoQuery.Instance);

            var componentesCurriculares = await mediator.Send(new ObterComponentesCurricularesPorTurmasCodigoQuery(turmasCodigo, usuarioAtual.PerfilAtual, usuarioAtual.Login, ehEnsinoEspecial, turnoParaComponentesCurriculares));
            if (componentesCurriculares.NaoEhNulo() && componentesCurriculares.Any())
                componentesTurma.AddRange(componentesCurriculares);
            else throw new NegocioException("Não localizado disciplinas para a turma no EOL!");

            return componentesTurma;
        }
    }
}
