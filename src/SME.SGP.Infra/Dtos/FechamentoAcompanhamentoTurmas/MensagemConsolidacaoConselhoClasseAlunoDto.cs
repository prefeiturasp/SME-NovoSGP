namespace SME.SGP.Infra
{
    public class MensagemConsolidacaoConselhoClasseAlunoDto
    {
        public MensagemConsolidacaoConselhoClasseAlunoDto() { }

        public MensagemConsolidacaoConselhoClasseAlunoDto(string alunoCodigo, long turmaId, int? bimestre, bool inativo, long? componenteCurricularId = null, bool ehParecer = false)
        {
            AlunoCodigo = alunoCodigo;
            TurmaId = turmaId;
            Bimestre = bimestre;
            Inativo = inativo;
            ComponenteCurricularId = componenteCurricularId;
            EhParecer = ehParecer;
        }

        public string AlunoCodigo { get; set; }
        public long TurmaId { get; set; }
        public int? Bimestre { get; set; }
        public bool Inativo { get; set; }
        public long? ComponenteCurricularId { get; set; }
        public bool EhParecer { get; set; }
        public bool NotaInformada { get; set; }
        public double? Nota { get; set; }
        public long? ConceitoId { get; set; }
        public bool ConselhoClasse { get; set; }
    }
}
