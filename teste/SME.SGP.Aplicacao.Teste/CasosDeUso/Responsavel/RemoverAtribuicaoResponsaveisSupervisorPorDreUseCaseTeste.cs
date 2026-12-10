using Bogus;
using MediatR;
using Moq;
using SME.SGP.Dominio;
using SME.SGP.Dominio.Enumerados;
using SME.SGP.Infra;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.CasosDeUso.Responsavel
{
    public class RemoverAtribuicaoResponsaveisSupervisorPorDreUseCaseTeste
    {
        private readonly Mock<IMediator> mediatorMock;
        private readonly RemoverAtribuicaoResponsaveisSupervisorPorDreUseCase useCase;
        private readonly Faker faker;

        public RemoverAtribuicaoResponsaveisSupervisorPorDreUseCaseTeste()
        {
            mediatorMock = new Mock<IMediator>();
            useCase = new RemoverAtribuicaoResponsaveisSupervisorPorDreUseCase(mediatorMock.Object);
            faker = new Faker("pt_BR");
        }

        [Fact]
        public async Task Deve_Remover_Apenas_Supervisores_Nao_Encontrados_No_Eol()
        {
            // Arrange
            var codigoDre = faker.Random.AlphaNumeric(6);
            var codigoUeValida = faker.Random.AlphaNumeric(6);
            var codigoUeOrfa = faker.Random.AlphaNumeric(6);
            var rfValido = faker.Random.Replace("#######");
            var rfOrfao = faker.Random.Replace("#######");
            var idValido = faker.Random.Long(1, 1000);
            var idOrfao = faker.Random.Long(1001, 2000);

            var supervisorValido = new SupervisorEscolasDreDto
            {
                AtribuicaoSupervisorId = idValido,
                DreId = codigoDre,
                EscolaId = codigoUeValida,
                SupervisorId = rfValido,
                TipoAtribuicao = (int)TipoResponsavelAtribuicao.SupervisorEscolar
            };

            var supervisorOrfao = new SupervisorEscolasDreDto
            {
                AtribuicaoSupervisorId = idOrfao,
                DreId = codigoDre,
                EscolaId = codigoUeOrfa,
                SupervisorId = rfOrfao,
                TipoAtribuicao = (int)TipoResponsavelAtribuicao.SupervisorEscolar
            };

            var atribuicoesSgp = new List<SupervisorEscolasDreDto> { supervisorValido, supervisorOrfao };
            var supervisoresEol = new List<SupervisoresRetornoDto>
            {
                new SupervisoresRetornoDto { CodigoRf = rfValido, NomeServidor = faker.Person.FullName }
            };

            var mensagem = new MensagemRabbit(JsonSerializer.Serialize(codigoDre));

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreAsyncQuery>(q => q.CodigoDre == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(atribuicoesSgp);

            mediatorMock.Setup(m => m.Send(It.IsAny<ObterUeComDrePorCodigoQuery>(), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(new Ue { CodigoUe = codigoUeValida, Dre = new SME.SGP.Dominio.Dre { CodigoDre = codigoDre } });

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreEolQuery>(q => q.DreCodigo == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(supervisoresEol);

            // Act
            var resultado = await useCase.Executar(mensagem);

            // Assert
            Assert.True(resultado);
            mediatorMock.Verify(m => m.Send(It.Is<RemoverAtribuicaoSupervisorCommand>(c => c.SuperVisorEscolar.Id == idOrfao), It.IsAny<CancellationToken>()), Times.Once);
            mediatorMock.Verify(m => m.Send(It.Is<RemoverAtribuicaoSupervisorCommand>(c => c.SuperVisorEscolar.Id == idValido), It.IsAny<CancellationToken>()), Times.Never);
        }

        [Fact]
        public async Task Nao_Deve_Remover_Nenhum_Supervisor_Quando_Lista_Eol_Retornar_Vazia()
        {
            // Arrange
            var codigoDre = faker.Random.AlphaNumeric(6);
            var codigoUe = faker.Random.AlphaNumeric(6);
            var atribuicoesSgp = new List<SupervisorEscolasDreDto>
            {
                new SupervisorEscolasDreDto
                {
                    AtribuicaoSupervisorId = faker.Random.Long(1, 1000),
                    DreId = codigoDre,
                    EscolaId = codigoUe,
                    SupervisorId = faker.Random.Replace("#######"),
                    TipoAtribuicao = (int)TipoResponsavelAtribuicao.SupervisorEscolar
                }
            };

            var mensagem = new MensagemRabbit(JsonSerializer.Serialize(codigoDre));

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreAsyncQuery>(q => q.CodigoDre == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(atribuicoesSgp);

            mediatorMock.Setup(m => m.Send(It.IsAny<ObterUeComDrePorCodigoQuery>(), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(new Ue { CodigoUe = codigoUe, Dre = new SME.SGP.Dominio.Dre { CodigoDre = codigoDre } });

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreEolQuery>(q => q.DreCodigo == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(Enumerable.Empty<SupervisoresRetornoDto>());

            // Act
            var resultado = await useCase.Executar(mensagem);

            // Assert
            Assert.False(resultado);
            mediatorMock.Verify(m => m.Send(It.IsAny<RemoverAtribuicaoSupervisorCommand>(), It.IsAny<CancellationToken>()), Times.Never);
            mediatorMock.Verify(m => m.Send(It.Is<SalvarLogViaRabbitCommand>(c => c.Nivel == LogNivel.Critico), It.IsAny<CancellationToken>()), Times.Once);
        }

        [Fact]
        public async Task Nao_Deve_Remover_Nenhum_Supervisor_Quando_Consulta_Eol_Lancar_Excecao()
        {
            // Arrange
            var codigoDre = faker.Random.AlphaNumeric(6);
            var codigoUe = faker.Random.AlphaNumeric(6);
            var atribuicoesSgp = new List<SupervisorEscolasDreDto>
            {
                new SupervisorEscolasDreDto
                {
                    AtribuicaoSupervisorId = faker.Random.Long(1, 1000),
                    DreId = codigoDre,
                    EscolaId = codigoUe,
                    SupervisorId = faker.Random.Replace("#######"),
                    TipoAtribuicao = (int)TipoResponsavelAtribuicao.SupervisorEscolar
                }
            };

            var mensagem = new MensagemRabbit(JsonSerializer.Serialize(codigoDre));

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreAsyncQuery>(q => q.CodigoDre == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(atribuicoesSgp);

            mediatorMock.Setup(m => m.Send(It.IsAny<ObterUeComDrePorCodigoQuery>(), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(new Ue { CodigoUe = codigoUe, Dre = new SME.SGP.Dominio.Dre { CodigoDre = codigoDre } });

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreEolQuery>(q => q.DreCodigo == codigoDre), It.IsAny<CancellationToken>()))
                        .ThrowsAsync(new NegocioException("Falha HTTP 401 no EOL"));

            // Act
            var resultado = await useCase.Executar(mensagem);

            // Assert
            Assert.False(resultado);
            mediatorMock.Verify(m => m.Send(It.IsAny<RemoverAtribuicaoSupervisorCommand>(), It.IsAny<CancellationToken>()), Times.Never);
            mediatorMock.Verify(m => m.Send(It.Is<SalvarLogViaRabbitCommand>(c => c.Observacao.Contains("401")), It.IsAny<CancellationToken>()), Times.Once);
        }

        [Fact]
        public async Task Deve_Remover_Atribuicao_Quando_Ue_Foi_Remanejada_Para_Outra_Dre()
        {
            // Arrange
            var codigoDre = "DRE001";
            var outraDre = "DRE002";
            var codigoUe = faker.Random.AlphaNumeric(6);
            var atribuicaoId = faker.Random.Long(1, 1000);

            var atribuicoesSgp = new List<SupervisorEscolasDreDto>
            {
                new SupervisorEscolasDreDto
                {
                    AtribuicaoSupervisorId = atribuicaoId,
                    DreId = codigoDre,
                    EscolaId = codigoUe,
                    SupervisorId = faker.Random.Replace("#######"),
                    TipoAtribuicao = (int)TipoResponsavelAtribuicao.SupervisorEscolar
                }
            };

            var mensagem = new MensagemRabbit(JsonSerializer.Serialize(codigoDre));

            mediatorMock.Setup(m => m.Send(It.Is<ObterSupervisoresPorDreAsyncQuery>(q => q.CodigoDre == codigoDre), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(atribuicoesSgp);

            mediatorMock.Setup(m => m.Send(It.Is<ObterUeComDrePorCodigoQuery>(q => q.UeCodigo == codigoUe), It.IsAny<CancellationToken>()))
                        .ReturnsAsync(new Ue { CodigoUe = codigoUe, Dre = new SME.SGP.Dominio.Dre { CodigoDre = outraDre } });

            // Act
            var resultado = await useCase.Executar(mensagem);

            // Assert
            Assert.True(resultado);
            mediatorMock.Verify(m => m.Send(It.Is<RemoverAtribuicaoSupervisorCommand>(c => c.SuperVisorEscolar.Id == atribuicaoId), It.IsAny<CancellationToken>()), Times.Once);
            mediatorMock.Verify(m => m.Send(It.IsAny<ObterSupervisoresPorDreEolQuery>(), It.IsAny<CancellationToken>()), Times.Never);
        }

        [Fact]
        public async Task Deve_Retornar_Falha_Quando_CodigoDre_For_Invalido()
        {
            // Arrange
            var mensagem = new MensagemRabbit(JsonSerializer.Serialize(string.Empty));

            // Act
            var resultado = await useCase.Executar(mensagem);

            // Assert
            Assert.False(resultado);
            mediatorMock.Verify(m => m.Send(It.Is<SalvarLogViaRabbitCommand>(c => c.Mensagem.Contains("Não foi possível obter o código da DRE")), It.IsAny<CancellationToken>()), Times.Once);
            mediatorMock.Verify(m => m.Send(It.IsAny<ObterSupervisoresPorDreAsyncQuery>(), It.IsAny<CancellationToken>()), Times.Never);
        }
    }
}
