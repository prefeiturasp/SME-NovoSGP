using MediatR;
using SME.SGP.Aplicacao.Interfaces;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Enumerados;
using SME.SGP.Infra;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;

namespace SME.SGP.Aplicacao
{
    public class RemoverAtribuicaoResponsaveisSupervisorPorDreUseCase : IRemoverAtribuicaoResponsaveisSupervisorPorDreUseCase
    {
        private readonly IMediator mediator;
        public RemoverAtribuicaoResponsaveisSupervisorPorDreUseCase(IMediator mediator)
        {
            this.mediator = mediator;
        }

        public async Task<bool> Executar(MensagemRabbit param)
        {
            try
            {
                var codigoDre = param.ObterObjetoMensagem<string>();
                if (string.IsNullOrEmpty(codigoDre))
                {
                    await mediator.Send(new SalvarLogViaRabbitCommand("Não foi possível obter o código da DRE da mensagem.", LogNivel.Critico, LogContexto.AtribuicaoReponsavel));
                    return false;
                }

                var responsaveisSGP = await mediator.Send(new ObterSupervisoresPorDreAsyncQuery(codigoDre, TipoResponsavelAtribuicao.SupervisorEscolar));

                if (responsaveisSGP.Any())
                {
                    responsaveisSGP = (await RemoverAtribuicoesResponsaveisPorRemanejamentoUEParaOutraDre(codigoDre, responsaveisSGP)).ToList();
                    var supervisoresSGPIds = responsaveisSGP.GroupBy(a => a.SupervisorId).Select(a => a.Key);

                    if (supervisoresSGPIds.Any())
                    {
                        var responsaveisEOL = await mediator.Send(new ObterSupervisoresPorDreEolQuery(codigoDre));
                        await RemoverSupervisorSemAtribuicao(responsaveisSGP, responsaveisEOL);
                    }
                }
                return true;
            }
            catch (Exception ex)
            {
                await mediator.Send(new SalvarLogViaRabbitCommand("Não foi possível executar a remoção da atribuição de responsavel Supervisor por DRE", LogNivel.Critico, LogContexto.AtribuicaoReponsavel, ex.Message));
                return false;
            }
        }

        private async Task<IEnumerable<SupervisorEscolasDreDto>> RemoverAtribuicoesResponsaveisPorRemanejamentoUEParaOutraDre(string codigoDre, IEnumerable<SupervisorEscolasDreDto> responsaveisSGP)
        {
            var idsResponsaveisDesconsiderar = new List<long>();

            foreach (var responsavelAtual in responsaveisSGP)
            {
                var ue = await mediator
                    .Send(new ObterUeComDrePorCodigoQuery(responsavelAtual.EscolaId));

                if (ue?.Dre != null && ue.Dre.CodigoDre != codigoDre)
                {
                    idsResponsaveisDesconsiderar.Add(responsavelAtual.AtribuicaoSupervisorId);
                    await RemoverAtribuicaoSupervisor(responsavelAtual);
                }
            }

            return responsaveisSGP.Where(r => !idsResponsaveisDesconsiderar.Contains(r.AtribuicaoSupervisorId));
        }

        private async Task<bool> RemoverSupervisorSemAtribuicao(IEnumerable<SupervisorEscolasDreDto> responsaveisSGP, IEnumerable<SupervisoresRetornoDto> responsaveisEOL)
        {
            if (responsaveisEOL == null || !responsaveisEOL.Any())
                throw new Exception("A consulta de responsáveis Supervisor Escolar no EOL retornou vazia.");

            var rfsResponsaveisAtivos = responsaveisEOL.Select(e => e.CodigoRf).ToHashSet();

            var responsavelSupervisor = responsaveisSGP
                .Where(s => s.TipoAtribuicao == (int)TipoResponsavelAtribuicao.SupervisorEscolar && !rfsResponsaveisAtivos.Contains(s.SupervisorId));

            foreach (var supervisor in responsavelSupervisor)
                await RemoverAtribuicaoSupervisor(supervisor);

            return true;
        }

        private async Task RemoverAtribuicaoSupervisor(SupervisorEscolasDreDto supervisor)
        {
            var supervisorEntidadeExclusao = MapearDtoParaEntidade(supervisor);
            await mediator.Send(new RemoverAtribuicaoSupervisorCommand(supervisorEntidadeExclusao));
        }

        private static SupervisorEscolaDre MapearDtoParaEntidade(SupervisorEscolasDreDto dto)
        {
            return new SupervisorEscolaDre()
            {
                DreId = dto.DreId,
                SupervisorId = dto.SupervisorId,
                EscolaId = dto.EscolaId,
                Id = dto.AtribuicaoSupervisorId,
                Excluido = dto.AtribuicaoExcluida,
                AlteradoEm = dto.AlteradoEm,
                AlteradoPor = dto.AlteradoPor,
                AlteradoRF = dto.AlteradoRF,
                CriadoEm = dto.CriadoEm,
                CriadoPor = dto.CriadoPor,
                CriadoRF = dto.CriadoRF,
                Tipo = dto.TipoAtribuicao
            };
        }
    }
}