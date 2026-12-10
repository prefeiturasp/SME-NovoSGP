using MediatR;
using SME.SGP.Aplicacao;
using SME.SGP.Infra;
using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;

namespace SME.SGP.TesteIntegracao
{
    public class ObterSupervisorPorCodigoQueryHandlerFake :
        IRequestHandler<ObterSupervisorPorCodigoDreQuery, IEnumerable<SupervisoresRetornoDto>>,
        IRequestHandler<ObterSupervisoresPorDreEolQuery, IEnumerable<SupervisoresRetornoDto>>
    {
        public Task<IEnumerable<SupervisoresRetornoDto>> Handle(ObterSupervisorPorCodigoDreQuery request, CancellationToken cancellationToken)
            => ObterSupervisoresFake();

        public Task<IEnumerable<SupervisoresRetornoDto>> Handle(ObterSupervisoresPorDreEolQuery request, CancellationToken cancellationToken)
            => ObterSupervisoresFake();

        private static Task<IEnumerable<SupervisoresRetornoDto>> ObterSupervisoresFake()
        {
            IEnumerable<SupervisoresRetornoDto> retorno = new List<SupervisoresRetornoDto>
            {
                new SupervisoresRetornoDto() { CodigoRf = "1", NomeServidor = "Jose Teste" },
                new SupervisoresRetornoDto() { CodigoRf = "2", NomeServidor = "Carlos Teste" }
            };
            return Task.FromResult(retorno);
        }
    }


}
