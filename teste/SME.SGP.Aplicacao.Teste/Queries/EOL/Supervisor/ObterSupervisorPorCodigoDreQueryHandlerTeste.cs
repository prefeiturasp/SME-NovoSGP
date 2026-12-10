using Bogus;
using Moq;
using Moq.Protected;
using Newtonsoft.Json;
using SME.SGP.Dominio;
using SME.SGP.Infra;
using System;
using System.Collections.Generic;
using System.Linq;
using System.Net;
using System.Net.Http;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using Xunit;

namespace SME.SGP.Aplicacao.Teste.Queries.EOL.Supervisor
{
    public class ObterSupervisorPorCodigoDreQueryHandlerTeste
    {
        private readonly Mock<IHttpClientFactory> httpClientFactory;
        private readonly ObterSupervisorPorCodigoDreQueryHandler handler;
        private readonly Faker faker;

        public ObterSupervisorPorCodigoDreQueryHandlerTeste()
        {
            httpClientFactory = new Mock<IHttpClientFactory>();
            handler = new ObterSupervisorPorCodigoDreQueryHandler(httpClientFactory.Object);
            faker = new Faker("pt_BR");
        }

        [Fact]
        public async Task Deve_Retornar_Supervisores_Quando_Resposta_Eol_For_Sucesso()
        {
            // Arrange
            var codigoRf = faker.Random.Replace("#######");
            var codigoDre = faker.Random.Replace("######");
            var esperado = new List<SupervisoresRetornoDto>
            {
                new SupervisoresRetornoDto { CodigoRf = codigoRf, NomeServidor = faker.Person.FullName }
            };

            ConfigurarHttpClient(HttpStatusCode.OK, JsonConvert.SerializeObject(esperado));
            var query = new ObterSupervisorPorCodigoDreQuery(new[] { codigoRf }, codigoDre);

            // Act
            var resultado = (await handler.Handle(query, CancellationToken.None)).ToList();

            // Assert
            Assert.Single(resultado);
            Assert.Equal(codigoRf, resultado[0].CodigoRf);
        }

        [Theory]
        [InlineData(HttpStatusCode.Unauthorized)]
        [InlineData(HttpStatusCode.InternalServerError)]
        [InlineData(HttpStatusCode.UnsupportedMediaType)]
        public async Task Deve_Lancar_NegocioException_Quando_Resposta_Eol_Falhar(HttpStatusCode statusCode)
        {
            // Arrange
            var codigoRf = faker.Random.Replace("#######");
            var codigoDre = faker.Random.Replace("######");
            ConfigurarHttpClient(statusCode, "Erro na API EOL");
            var query = new ObterSupervisorPorCodigoDreQuery(new[] { codigoRf }, codigoDre);

            // Act & Assert
            var ex = await Assert.ThrowsAsync<NegocioException>(() => handler.Handle(query, CancellationToken.None));
            Assert.Contains(((int)statusCode).ToString(), ex.Message);
            Assert.Contains(codigoDre, ex.Message);
        }

        private void ConfigurarHttpClient(HttpStatusCode statusCode, string conteudo)
        {
            var handlerMock = new Mock<HttpMessageHandler>();
            handlerMock
                .Protected()
                .Setup<Task<HttpResponseMessage>>(
                    "SendAsync",
                    ItExpr.IsAny<HttpRequestMessage>(),
                    ItExpr.IsAny<CancellationToken>())
                .ReturnsAsync(new HttpResponseMessage
                {
                    StatusCode = statusCode,
                    Content = new StringContent(conteudo, Encoding.UTF8, "application/json")
                });

            var client = new HttpClient(handlerMock.Object)
            {
                BaseAddress = new Uri("http://localhost/")
            };

            httpClientFactory
                .Setup(f => f.CreateClient(ServicosEolConstants.SERVICO))
                .Returns(client);
        }
    }
}
