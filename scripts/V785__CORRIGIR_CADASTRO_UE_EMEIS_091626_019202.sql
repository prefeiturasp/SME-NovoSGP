-- =============================================================================
-- Migração Flyway (entrega 1 do HotFix 161324). Executada pela pipeline.
-- Gerada de 05-solucao/HOTFIX-161324-03-cadastro-ue-091626-019202.sql (sem BEGIN/COMMIT: o Flyway já abre a transação).
-- Qualquer EXCEPTION desfaz tudo e a pipeline falha, sem gravar nada.
-- HOTFIX 161324 - [SGP] Problema na frequência 2024
-- Script 3: corrige o CADASTRO de UE (Causa B) das EMEIs 091626 e 019202.
--
-- Contexto: 1011 e 978 são os registros ORIGINAIS das EMEIs 091626 e 019202
-- (turmas desde 2020). Fora da aplicação, em 05/04/2026 e 03/05/2026, eles
-- receberam código, nome e DRE de duas escolas que já tinham registro próprio:
--   ue.id 1011 -> hoje 309281 BERNARDO MENDES (a escola real é o ue.id 4643)
--   ue.id  978 -> hoje 307708 PEQUENO NINHO   (a escola real é o ue.id 1687)
-- O histórico das EMEIs ficou preso nesses registros, e a escola certa não o vê.
-- Além disso, o ue.id 4642 (hoje 091626) ainda guarda 41 turmas da 307368.
--
-- O que o script faz: move, POR ID, cada linha para o registro `ue` da escola
-- dona dela. Turma: escola no EOL (`GET turmas/{codigo}/dados`, 366 turmas
-- conferidas uma a uma). Demais linhas: vínculo próprio de cada uma (turma,
-- título da pendência AEE, DRE, autor, lote), auditado em 27/11/2026
-- (99-notas.md, "Critério de cada vínculo movido pela V785").
--
--   turma 1011 -> 4642 (EMEI 091626 EUNICE DOS SANTOS): 92
--   turma 4642 -> 6011 (307368 ESPACO HARMONIA): 41
--   turma  978 -> 6073 (EMEI 019202 JULIO ALVES PEREIRA): 176
--   turma  978 -> 1687 (307708 PEQUENO NINHO): 1
--
-- Linhas movidas (1456):
--   turma                             1011 -> 4642:   92
--   turma                             4642 -> 6011:   41
--   turma                              978 -> 6073:  176
--   turma                              978 -> 1687:    1
--   pendencia                         1011 -> 4642:  278
--   pendencia                          978 -> 6073:  782
--   abrangencia                        978 -> 6073:    3
--   abrangencia                       1011 -> 4642:    2
--   itinerancia                        978 -> 6073:   25
--   itinerancia                       1011 -> 4642:   28
--   documento                          978 -> 6073:    5
--   documento                         1011 -> 4642:    4
--   fechamento_reabertura              978 -> 6073:    5
--   fechamento_reabertura             1011 -> 4642:    5
--   registrocoletivo_ue                978 -> 6073:    2
--   registrocoletivo_ue               1011 -> 4642:    3
--   consolidado_atendimento_naapa      978 -> 6073:    1
--   consolidado_encaminhamento_naapa   978 -> 6073:    2
--   consolidado_encaminhamento_naapa  1011 -> 4642:    1
--
-- Proteções (qualquer falha dispara EXCEPTION e nada é gravado):
--   1. códigos e DRE dos 6 registros `ue` iguais aos da análise;
--   2. cada lista inteira está na origem;
--   3. a origem não tem NENHUMA linha fora das listas (conjunto exato) em turma
--      e nas tabelas pequenas; em pendência (227 GB, sem índice em ue_id), não
--      pode haver pendência em 978/1011 com id acima de 281567698, o maior id
--      existente quando a listagem completa foi feita;
--   4. impressão digital md5 de (tabela, id, ue_id) das 1456 linhas igual à
--      medida antes (65f27e317746c891ffa18d16609bddba);
--   5. cada UPDATE confere a quantidade de linhas alteradas;
--   6. ao final, a impressão digital tem que ser a esperada depois
--      (55b4c939f371f8d25f5bde026125d57b).
-- Reversão exata: flyway/reversao/VXXX__HOTFIX_161324_REVERTER_V785_... (mesmas
-- listas e as duas impressões).
--
-- Não altera `ue.ue_id`, `ue.nome` nem dado pedagógico; só o vínculo com a UE.
-- A frequência (Causa A) é tratada na V786 (e depois na V788).
--
-- Atômico: qualquer divergência dispara EXCEPTION e nada é gravado.
-- Valores esperados medidos em 26-27/11/2026 na réplica de prod; se o
-- script abortar, medir de novo antes de ajustar.
-- =============================================================================

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '15min';

DO $$
DECLARE
    v_t_1011_4642 bigint[] := ARRAY[
        237678, 237679, 237680, 237681, 237682, 237683, 237684, 237685, 237686, 237687,
        237688, 237689, 257505, 257506, 257507, 257508, 257509, 257510, 257511, 257512,
        257513, 257514, 257515, 257516, 1051939, 1051998, 1052046, 1052098, 1052144, 1052199,
        1052247, 1052297, 1052347, 1052393, 1052447, 1052492, 3196336, 3196340, 3196352, 3196356,
        3196376, 3196379, 3196385, 3196386, 3196387, 3196389, 3196390, 3196393, 4593380, 4662559,
        4662560, 4662561, 4662562, 4662563, 4662564, 4662565, 4662566, 4662567, 4662568, 4662569,
        5261694, 5261695, 5261696, 5261697, 5261698, 5261699, 5261700, 5261701, 5261702, 5261703,
        5261704, 5261705, 5296288, 5296289, 5296290, 5296291, 5296292, 5296293, 5296294, 5296295,
        5296296, 5296297, 5296298, 5296299, 5296300, 5296301, 5296302, 5296303, 5296304, 5296305,
        5296306, 5296307];
    v_t_4642_6011 bigint[] := ARRAY[
        317956, 317963, 317965, 317966, 317968, 317969, 317970, 319028, 1044816, 1044866,
        1044915, 1044965, 1045010, 1045106, 2268752, 2268755, 2268761, 3196616, 3196618, 3196619,
        3196620, 3196621, 3196646, 3196652, 3196663, 3196666, 3196668, 3260652, 3260659, 3260666,
        4662640, 4662641, 4662642, 4662643, 4662644, 4662645, 4662646, 4662647, 5965685, 5965686,
        5965692];
    v_t_978_6073 bigint[] := ARRAY[
        237854, 237855, 237856, 237857, 237858, 237859, 237860, 237861, 237862, 237863,
        237864, 237865, 237866, 237867, 256182, 256183, 256184, 256185, 256186, 256187,
        256188, 256189, 256190, 256191, 256192, 256193, 256194, 256195, 1019512, 1019555,
        1019610, 1019642, 1019689, 1019739, 1019778, 1019824, 1019874, 1019925, 1019972, 1020019,
        1020069, 1020118, 3123474, 3124021, 3124022, 3125628, 3125629, 3181934, 3181935, 3181937,
        3181940, 3181944, 3181949, 3181953, 3181955, 3181975, 4143495, 4143497, 4145275, 4145276,
        4145277, 4145278, 4290238, 4290239, 4290240, 4290241, 4290242, 4290243, 4290244, 4290245,
        4290246, 4290247, 4340211, 4340213, 4340214, 4340215, 4340216, 4340217, 4340218, 4353103,
        4353104, 4353105, 4353106, 4365051, 4365052, 4365053, 4365054, 4365055, 4365056, 4365057,
        4365058, 4365059, 4589267, 4591549, 4591550, 4591551, 4591552, 4647174, 4647175, 4647176,
        4647177, 4647178, 4647179, 4647180, 4647181, 4647182, 4647183, 4647184, 4647185, 4647186,
        4647187, 4647188, 4647189, 4647190, 4647191, 4647192, 4647193, 4647194, 4647195, 4647196,
        4647197, 4647198, 4647199, 4647200, 4647201, 4647202, 4647203, 4971371, 4971372, 4971373,
        4971374, 4971375, 4971376, 4971377, 4971378, 4971379, 4971380, 4971381, 4971382, 4971383,
        4971384, 4971385, 4971386, 4971387, 4971388, 4971389, 4971390, 8120835, 8289863, 8289864,
        8289865, 8289866, 8289867, 8289868, 8289869, 8289870, 8289871, 8289872, 8289873, 8289874,
        8289875, 8289876, 8289877, 8289878, 8289879, 8289880, 8289881, 8289882, 8289883, 8289884,
        8289885, 8289886, 8289887, 8289888, 8289889, 8289890];
    v_t_978_1687 bigint[] := ARRAY[
        8606772];
    v_p_1011_4642 bigint[] := ARRAY[
        608821, 779315, 779337, 779410, 779509, 870357, 870358, 870359, 870360, 12471021,
        12471026, 12471027, 12471028, 22728116, 22728165, 22728335, 22728481, 22728527, 22728576, 22728587,
        22729193, 22729973, 22733687, 22733922, 22734281, 22734339, 22734361, 22734674, 22734723, 22737231,
        22737638, 22737902, 22737908, 22738468, 22739400, 22739500, 22739895, 22739933, 22742646, 22742824,
        22743114, 22743235, 22743365, 22743853, 22744020, 22812184, 22813370, 23198119, 23335382, 23335385,
        23335386, 23335388, 23335392, 23335393, 23335395, 23335396, 23335398, 23335399, 23335401, 23335402,
        23335404, 23335405, 23335406, 23335407, 23335409, 23335410, 23335412, 23335413, 23335415, 23335416,
        23335418, 23335419, 23335421, 23335422, 23335423, 23335424, 23335426, 23335427, 23335429, 23335430,
        23335432, 23335434, 23336466, 23336467, 23336468, 23336469, 23336470, 23336471, 23336472, 23336473,
        23336474, 23336475, 23336476, 23336477, 23336478, 23336481, 23336483, 23336485, 23336486, 25228710,
        26356909, 26686671, 26686870, 26768613, 26768696, 26768913, 26768943, 26774535, 26774557, 26774815,
        26774853, 26979144, 26979348, 26979663, 26979808, 28068421, 28068435, 31346895, 31346900, 31346908,
        31347006, 31350797, 31351281, 31351309, 34532766, 34669711, 35791232, 41638852, 41638899, 43643019,
        43643022, 43643023, 43643026, 43643027, 61808700, 61808714, 61808715, 61808721, 61808723, 61808733,
        61808734, 61808777, 97265496, 97266797, 97651771, 97784482, 97786956, 97790834, 97888256, 97888257,
        97888258, 98009830, 98009836, 98009869, 98009871, 98010587, 98176465, 98176468, 98409795, 98409799,
        98409800, 98409838, 98566219, 98566220, 98566221, 98566238, 98722577, 98890680, 98890681, 98890689,
        103128423, 104569154, 104569308, 104569786, 104569954, 104570085, 108344179, 108344180, 108344189, 108344212,
        108344213, 108344273, 122098306, 126174230, 126377379, 126379840, 129465502, 129465503, 130960496, 130960515,
        130960582, 130960583, 130960752, 131041691, 133826209, 143230528, 143230653, 143230658, 157778984, 157779550,
        157779830, 157780082, 157781867, 157782318, 157782416, 157782483, 157782607, 157782748, 159170140, 159170147,
        159170172, 159170173, 159170235, 159176958, 159177043, 159177051, 159177052, 159177053, 159177125, 159177156,
        159177160, 159177164, 159177167, 159177187, 163899079, 163899090, 163899099, 163899110, 163905272, 164276854,
        164276950, 164280177, 164306177, 164306251, 164306254, 164306257, 165514044, 165517196, 168514099, 168514122,
        174330456, 174639304, 174640891, 175741820, 175742609, 176673224, 176673290, 176673295, 176673296, 176673297,
        176673391, 176673395, 176673396, 176673399, 176673415, 199109684, 207460280, 208521970, 218026295, 218026304,
        218026532, 219971151, 219971326, 219971341, 220088397, 220088402, 220088410, 220120395, 220120397, 220120399,
        220120402, 220149129, 220149143, 220195716, 220236963, 220236965, 220373236, 220373258];
    v_p_978_6073 bigint[] := ARRAY[
        12716963, 12716984, 12716998, 12717003, 12717004, 12717019, 12717021, 12718013, 12718014, 12718015,
        12718016, 12718017, 12718018, 12847990, 12848017, 12848022, 12848023, 12848038, 12848855, 12848856,
        12848857, 12848858, 13226135, 13226162, 13226167, 13226168, 13226184, 13227056, 13227057, 13227058,
        13227059, 13227505, 13227532, 13227537, 13227538, 13227555, 13228482, 13228483, 13228484, 13228485,
        13228976, 13229003, 13229008, 13229009, 13229028, 13230065, 13230066, 13230067, 13230068, 13239560,
        13239621, 13239632, 13239633, 13239685, 13247739, 13247744, 13247762, 13247770, 13493115, 13493116,
        13493165, 13493166, 13493175, 13493176, 13493177, 13493178, 13495722, 13495724, 13495726, 13495732,
        13495734, 13495736, 13496531, 13496534, 13496541, 13496542, 14347280, 14347968, 14347992, 14348001,
        14348003, 14349334, 14349362, 14349646, 14349647, 14352840, 14353880, 14354170, 14354239, 14354244,
        14354431, 14354491, 14354496, 14355547, 14356500, 14356834, 14356885, 14357010, 14357012, 14358881,
        14361871, 14361999, 14362001, 14411074, 14411107, 14411112, 14411113, 14411126, 14412991, 14412992,
        14412994, 14412999, 14768017, 14768025, 14768543, 14768559, 14768691, 14768694, 14768697, 14768698,
        14769069, 14769076, 14783873, 14783883, 14783884, 14783921, 14783925, 14783931, 14783932, 14783953,
        14827072, 14827126, 14827136, 14827140, 14827168, 14828475, 14828478, 14828480, 14828481, 14829039,
        14829065, 14829071, 14829072, 14829088, 14830129, 14830130, 14830131, 14830132, 15112902, 15112926,
        15112931, 15112932, 15112945, 15113667, 15113668, 15113669, 15113670, 15114111, 15114135, 15114140,
        15114141, 15114154, 15114874, 15114875, 15114876, 15139817, 15139841, 15139846, 15139847, 15139860,
        15140580, 15140581, 15140582, 15165754, 15165778, 15165783, 15165784, 15165797, 15166517, 15166518,
        15166519, 15322359, 15322383, 15322388, 15322389, 15322402, 15323116, 15323117, 15468352, 15468376,
        15468381, 15468382, 15468395, 15469107, 15469108, 15602389, 15602413, 15602418, 15602419, 15602432,
        15603146, 15603147, 15748288, 15748555, 15748611, 15748622, 15748768, 15756088, 15756462, 15756537,
        15756615, 15756782, 15768181, 15768461, 15768494, 15768499, 15768607, 15775727, 15775741, 15811073,
        15811127, 15811142, 15811144, 15811177, 15812907, 15812911, 15848140, 15848185, 15848193, 15848195,
        15848214, 15849726, 15849727, 16226784, 16226889, 16226912, 16226917, 16226974, 16230065, 16230070,
        16424437, 16553225, 16553363, 16553387, 16553388, 16553452, 16556842, 17676018, 17676172, 17676225,
        17676234, 17676352, 17681872, 18921863, 18921942, 18921953, 18921957, 18921996, 18924065, 21165382,
        21165405, 21165410, 21165411, 21165424, 21166079, 21166396, 21166419, 21166424, 21166425, 21166438,
        21167093, 21262299, 21262327, 21262335, 21262336, 21262351, 21264859, 21264894, 21264900, 21264901,
        21264919, 21265804, 21354723, 21354746, 21354751, 21354752, 21354765, 21355407, 21377386, 21377409,
        21377414, 21377415, 21377428, 21378070, 21400065, 21400102, 21400108, 21400109, 21400130, 21401102,
        21436389, 21436412, 21436417, 21436418, 21436431, 21437063, 21460489, 21460512, 21460517, 21460518,
        21460531, 21461161, 21503170, 21503193, 21503198, 21503199, 21503212, 21503840, 21507511, 21507534,
        21507539, 21507540, 21507553, 21508181, 21570486, 21570530, 21570543, 21570546, 21570570, 21573361,
        21573384, 21573389, 21573390, 21573403, 21574031, 21986899, 21986935, 21986942, 21986944, 21986962,
        21987831, 22841855, 22841857, 22841862, 22841908, 22980242, 22980262, 23000520, 23000614, 23006438,
        23088950, 23088989, 23126954, 23130977, 23132376, 23132380, 23132394, 23132400, 23132419, 23132436,
        23132443, 23132467, 23143902, 23151051, 23151417, 23151483, 23153361, 23156744, 23157674, 23163523,
        23164102, 23165784, 23165792, 23165803, 23165816, 23169296, 23169685, 23170263, 23171339, 23171413,
        23186852, 23186853, 23186855, 23186856, 23186857, 23186858, 23186859, 23186860, 23186861, 23186862,
        23186863, 23186865, 23186866, 23186867, 25128112, 25128113, 25128114, 25128115, 25824286, 25824287,
        25824288, 25824289, 25824290, 25824291, 25824292, 25824293, 25824294, 25824295, 25824296, 25824297,
        25824298, 25824299, 25824300, 25824301, 25824302, 25824303, 25824304, 25824305, 25824306, 25824307,
        26163196, 26163197, 26324439, 26335221, 26335223, 26335290, 26400228, 26400232, 26425470, 26458934,
        26498842, 36694633, 36694634, 36694635, 36694636, 36694637, 36694638, 36694639, 36694658, 36694659,
        36694662, 36694702, 41407382, 41407398, 42089964, 42089965, 42089993, 42090024, 42090025, 42090075,
        61807458, 61807459, 61807916, 61807986, 61808447, 61808525, 61808544, 61809440, 71537314, 75726842,
        76230167, 76230170, 82362090, 82814525, 82823514, 82823762, 82825186, 82830963, 84604440, 84613161,
        84614095, 87016407, 88544681, 88544689, 88544692, 88544700, 88544990, 88544996, 88545009, 90064880,
        90064881, 90065527, 90065624, 90066295, 90066391, 90066429, 90067738, 90069684, 91881028, 91881039,
        91908978, 91922901, 91994984, 92069057, 92080987, 92089266, 92089274, 92089295, 92089337, 92089338,
        92089339, 92089340, 92097780, 92097810, 92097811, 92097856, 92098204, 92104884, 92107095, 92107117,
        92107130, 92117291, 92117349, 92117350, 92117354, 94979980, 94979982, 94980926, 94980983, 94981010,
        94981831, 94982968, 97703991, 97704017, 97704022, 97704023, 97704025, 97704026, 97704027, 97704028,
        102641472, 102641923, 102641958, 102798616, 102798775, 103595780, 103595786, 103595863, 104847386, 104847476,
        104847522, 108342684, 108342685, 108343820, 108343909, 108343940, 108345072, 108346747, 108346993, 108347667,
        108347671, 108347677, 108347761, 108347763, 108347778, 114291920, 115530410, 116206377, 116295060, 120486470,
        130954898, 130954906, 130956731, 130959564, 130959724, 130963703, 130971584, 130972451, 130975832, 130975843,
        130975877, 130976278, 130976331, 141223355, 143230254, 151991567, 151992032, 151992149, 154967359, 159168406,
        159168407, 159168987, 159169831, 159169865, 159170464, 159171115, 159173117, 159173421, 159174586, 159174590,
        159174600, 159174755, 159174789, 163250159, 163250254, 163250256, 163250260, 163535444, 163535445, 163535447,
        163628510, 163665088, 163665365, 163665427, 163665514, 163665605, 163665682, 163665692, 163665701, 163706506,
        163706524, 163749427, 163749464, 163760606, 163760609, 163770660, 163783298, 163784122, 163805287, 163920407,
        163920417, 164166371, 164167234, 164214345, 164218068, 164219288, 164259703, 164259763, 164290915, 164291125,
        164291891, 164291902, 164291904, 164291910, 164291919, 164291925, 164291936, 164291958, 164291964, 164291967,
        164292209, 164292451, 164292525, 164292543, 164292553, 164292614, 164292646, 164292652, 164292736, 164292741,
        164293402, 164304146, 164304315, 164304688, 164306670, 164306685, 164307356, 164308521, 164309049, 164309050,
        164309051, 164309052, 164309053, 164309073, 164309074, 164309084, 164309088, 164309094, 164309095, 164309096,
        164309097, 164309098, 176671226, 176671381, 176673832, 176673850, 176674623, 176675858, 176677120, 176677121,
        176677127, 176677129, 176677134, 176677176, 176677177, 176677251, 176677254, 176677270, 176677279, 176677283,
        176677284, 176677286, 177506689, 186447705, 191110278, 192770338, 192770340, 194934468, 194934469, 194934472,
        194934476, 199106602, 199112487, 199114960, 199114995, 199115345, 199115394, 199115399, 201104746, 203365948,
        204770346, 207474403, 207474439, 207474443, 207474481, 207474488, 207474498, 208051880, 217869977, 217869978,
        217869979, 217869980, 218021557, 218021897, 218022653, 218027600, 218027661, 218029440, 218032619, 218038901,
        218038906, 218038962, 218039009, 218039303, 218039307, 218039770, 218039791, 218039885, 218039921, 218039935,
        218039941, 218039955, 219914349, 219914867, 219935033, 219936170, 219953596, 219954046, 219954049, 219954076,
        219954132, 219954295, 219954308, 219954337, 219954541, 219972744, 219973428, 219988610, 219989224, 219989234,
        219989236, 220007263, 220029628, 220029633, 220029639, 220135026, 220195737, 220313432, 220313474, 220313480,
        220343256, 225051548, 225051566, 225051644, 225051741, 225052114, 225052613, 225052629, 225052677, 225052711,
        225052714, 225052720];
    v_r_abrangencia_978 bigint[] := ARRAY[
        2574839, 3652370, 4052675];
    v_r_abrangencia_1011 bigint[] := ARRAY[
        3048822, 3621774];
    v_r_itinerancia_978 bigint[] := ARRAY[
        1261, 1262, 1444, 7826, 7827, 9240, 11815, 11820, 14734, 14971,
        16155, 18693, 21518, 22664, 23192, 25858, 26773, 30855, 32235, 34819,
        36555, 37631, 39597, 41824, 46364];
    v_r_itinerancia_1011 bigint[] := ARRAY[
        1501, 2458, 3607, 3950, 4031, 6751, 6752, 8774, 13071, 14972,
        16068, 18231, 20294, 22093, 22523, 24934, 25357, 25388, 27295, 29122,
        30857, 32199, 36111, 39483, 40920, 41459, 42470, 43614];
    v_r_documento_978 bigint[] := ARRAY[
        5996, 5997, 5998, 5999, 6000];
    v_r_documento_1011 bigint[] := ARRAY[
        332, 333, 751, 752];
    v_r_fechamento_reabertura_978 bigint[] := ARRAY[
        14695, 16177, 18746, 21404, 23699];
    v_r_fechamento_reabertura_1011 bigint[] := ARRAY[
        14728, 16144, 18778, 21436, 23731];
    v_r_registrocoletivo_ue_978 bigint[] := ARRAY[
        10803, 14627];
    v_r_registrocoletivo_ue_1011 bigint[] := ARRAY[
        1636, 6202, 14882];
    v_r_consolidado_atendimento_naapa_978 bigint[] := ARRAY[
        28007];
    v_r_consolidado_encaminhamento_naapa_978 bigint[] := ARRAY[
        24493, 24495];
    v_r_consolidado_encaminhamento_naapa_1011 bigint[] := ARRAY[
        24550];
    v_qtd  bigint;
    v_hash text;
    v_ids  bigint[];
BEGIN
    -- ------------------------------------------------------------ 1. registros ue
    SELECT count(*) INTO v_qtd FROM ue
     WHERE (id, ue_id) IN ((1011,'309281'), (4642,'091626'), (6011,'307368'),
                           (978,'307708'), (6073,'019202'), (1687,'307708'));
    IF v_qtd <> 6 THEN
        RAISE EXCEPTION 'Códigos dos registros ue mudaram desde a análise (% de 6 conferem)', v_qtd;
    END IF;

    SELECT count(*) INTO v_qtd FROM ue u JOIN dre d ON d.id = u.dre_id
     WHERE u.id IN (4642, 6011, 6073) AND d.dre_id = '109000';
    IF v_qtd <> 3 THEN
        RAISE EXCEPTION 'Destinos 4642/6011/6073 deveriam estar na DRE 109000 (PJ)';
    END IF;

    -- ------------------------------------------------------------ 2. cada lista inteira está na origem
    SELECT count(*) INTO v_qtd FROM turma WHERE id = ANY (v_t_1011_4642) AND ue_id = 1011;
    IF v_qtd <> 92 THEN RAISE EXCEPTION 'turma 1011->4642: esperado 92 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM turma WHERE id = ANY (v_t_4642_6011) AND ue_id = 4642;
    IF v_qtd <> 41 THEN RAISE EXCEPTION 'turma 4642->6011: esperado 41 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM turma WHERE id = ANY (v_t_978_6073) AND ue_id = 978;
    IF v_qtd <> 176 THEN RAISE EXCEPTION 'turma 978->6073: esperado 176 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM turma WHERE id = ANY (v_t_978_1687) AND ue_id = 978;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'turma 978->1687: esperado 1 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM pendencia WHERE id = ANY (v_p_1011_4642) AND ue_id = 1011;
    IF v_qtd <> 278 THEN RAISE EXCEPTION 'pendencia 1011->4642: esperado 278 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM pendencia WHERE id = ANY (v_p_978_6073) AND ue_id = 978;
    IF v_qtd <> 782 THEN RAISE EXCEPTION 'pendencia 978->6073: esperado 782 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM abrangencia WHERE id = ANY (v_r_abrangencia_978) AND ue_id = 978;
    IF v_qtd <> 3 THEN RAISE EXCEPTION 'abrangencia 978->6073: esperado 3 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM abrangencia WHERE id = ANY (v_r_abrangencia_1011) AND ue_id = 1011;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'abrangencia 1011->4642: esperado 2 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM itinerancia WHERE id = ANY (v_r_itinerancia_978) AND ue_id = 978;
    IF v_qtd <> 25 THEN RAISE EXCEPTION 'itinerancia 978->6073: esperado 25 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM itinerancia WHERE id = ANY (v_r_itinerancia_1011) AND ue_id = 1011;
    IF v_qtd <> 28 THEN RAISE EXCEPTION 'itinerancia 1011->4642: esperado 28 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM documento WHERE id = ANY (v_r_documento_978) AND ue_id = 978;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'documento 978->6073: esperado 5 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM documento WHERE id = ANY (v_r_documento_1011) AND ue_id = 1011;
    IF v_qtd <> 4 THEN RAISE EXCEPTION 'documento 1011->4642: esperado 4 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM fechamento_reabertura WHERE id = ANY (v_r_fechamento_reabertura_978) AND ue_id = 978;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'fechamento_reabertura 978->6073: esperado 5 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM fechamento_reabertura WHERE id = ANY (v_r_fechamento_reabertura_1011) AND ue_id = 1011;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'fechamento_reabertura 1011->4642: esperado 5 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM registrocoletivo_ue WHERE id = ANY (v_r_registrocoletivo_ue_978) AND ue_id = 978;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'registrocoletivo_ue 978->6073: esperado 2 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM registrocoletivo_ue WHERE id = ANY (v_r_registrocoletivo_ue_1011) AND ue_id = 1011;
    IF v_qtd <> 3 THEN RAISE EXCEPTION 'registrocoletivo_ue 1011->4642: esperado 3 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM consolidado_atendimento_naapa WHERE id = ANY (v_r_consolidado_atendimento_naapa_978) AND ue_id = 978;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'consolidado_atendimento_naapa 978->6073: esperado 1 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM consolidado_encaminhamento_naapa WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_978) AND ue_id = 978;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'consolidado_encaminhamento_naapa 978->6073: esperado 2 na origem, encontrado %', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM consolidado_encaminhamento_naapa WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_1011) AND ue_id = 1011;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'consolidado_encaminhamento_naapa 1011->4642: esperado 1 na origem, encontrado %', v_qtd; END IF;

    -- ------------------------------------------------------------ 3. conjunto exato na origem
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM turma WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        237678, 237679, 237680, 237681, 237682, 237683, 237684, 237685, 237686, 237687,
        237688, 237689, 257505, 257506, 257507, 257508, 257509, 257510, 257511, 257512,
        257513, 257514, 257515, 257516, 1051939, 1051998, 1052046, 1052098, 1052144, 1052199,
        1052247, 1052297, 1052347, 1052393, 1052447, 1052492, 3196336, 3196340, 3196352, 3196356,
        3196376, 3196379, 3196385, 3196386, 3196387, 3196389, 3196390, 3196393, 4593380, 4662559,
        4662560, 4662561, 4662562, 4662563, 4662564, 4662565, 4662566, 4662567, 4662568, 4662569,
        5261694, 5261695, 5261696, 5261697, 5261698, 5261699, 5261700, 5261701, 5261702, 5261703,
        5261704, 5261705, 5296288, 5296289, 5296290, 5296291, 5296292, 5296293, 5296294, 5296295,
        5296296, 5296297, 5296298, 5296299, 5296300, 5296301, 5296302, 5296303, 5296304, 5296305,
        5296306, 5296307]::bigint[] THEN
        RAISE EXCEPTION 'turma 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM turma WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        237854, 237855, 237856, 237857, 237858, 237859, 237860, 237861, 237862, 237863,
        237864, 237865, 237866, 237867, 256182, 256183, 256184, 256185, 256186, 256187,
        256188, 256189, 256190, 256191, 256192, 256193, 256194, 256195, 1019512, 1019555,
        1019610, 1019642, 1019689, 1019739, 1019778, 1019824, 1019874, 1019925, 1019972, 1020019,
        1020069, 1020118, 3123474, 3124021, 3124022, 3125628, 3125629, 3181934, 3181935, 3181937,
        3181940, 3181944, 3181949, 3181953, 3181955, 3181975, 4143495, 4143497, 4145275, 4145276,
        4145277, 4145278, 4290238, 4290239, 4290240, 4290241, 4290242, 4290243, 4290244, 4290245,
        4290246, 4290247, 4340211, 4340213, 4340214, 4340215, 4340216, 4340217, 4340218, 4353103,
        4353104, 4353105, 4353106, 4365051, 4365052, 4365053, 4365054, 4365055, 4365056, 4365057,
        4365058, 4365059, 4589267, 4591549, 4591550, 4591551, 4591552, 4647174, 4647175, 4647176,
        4647177, 4647178, 4647179, 4647180, 4647181, 4647182, 4647183, 4647184, 4647185, 4647186,
        4647187, 4647188, 4647189, 4647190, 4647191, 4647192, 4647193, 4647194, 4647195, 4647196,
        4647197, 4647198, 4647199, 4647200, 4647201, 4647202, 4647203, 4971371, 4971372, 4971373,
        4971374, 4971375, 4971376, 4971377, 4971378, 4971379, 4971380, 4971381, 4971382, 4971383,
        4971384, 4971385, 4971386, 4971387, 4971388, 4971389, 4971390, 8120835, 8289863, 8289864,
        8289865, 8289866, 8289867, 8289868, 8289869, 8289870, 8289871, 8289872, 8289873, 8289874,
        8289875, 8289876, 8289877, 8289878, 8289879, 8289880, 8289881, 8289882, 8289883, 8289884,
        8289885, 8289886, 8289887, 8289888, 8289889, 8289890, 8606772]::bigint[] THEN
        RAISE EXCEPTION 'turma 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM abrangencia WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        2574839, 3652370, 4052675]::bigint[] THEN
        RAISE EXCEPTION 'abrangencia 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM abrangencia WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        3048822, 3621774]::bigint[] THEN
        RAISE EXCEPTION 'abrangencia 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM itinerancia WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        1261, 1262, 1444, 7826, 7827, 9240, 11815, 11820, 14734, 14971,
        16155, 18693, 21518, 22664, 23192, 25858, 26773, 30855, 32235, 34819,
        36555, 37631, 39597, 41824, 46364]::bigint[] THEN
        RAISE EXCEPTION 'itinerancia 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM itinerancia WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        1501, 2458, 3607, 3950, 4031, 6751, 6752, 8774, 13071, 14972,
        16068, 18231, 20294, 22093, 22523, 24934, 25357, 25388, 27295, 29122,
        30857, 32199, 36111, 39483, 40920, 41459, 42470, 43614]::bigint[] THEN
        RAISE EXCEPTION 'itinerancia 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM documento WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        5996, 5997, 5998, 5999, 6000]::bigint[] THEN
        RAISE EXCEPTION 'documento 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM documento WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        332, 333, 751, 752]::bigint[] THEN
        RAISE EXCEPTION 'documento 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM fechamento_reabertura WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        14695, 16177, 18746, 21404, 23699]::bigint[] THEN
        RAISE EXCEPTION 'fechamento_reabertura 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM fechamento_reabertura WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        14728, 16144, 18778, 21436, 23731]::bigint[] THEN
        RAISE EXCEPTION 'fechamento_reabertura 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM registrocoletivo_ue WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        10803, 14627]::bigint[] THEN
        RAISE EXCEPTION 'registrocoletivo_ue 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM registrocoletivo_ue WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        1636, 6202, 14882]::bigint[] THEN
        RAISE EXCEPTION 'registrocoletivo_ue 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM consolidado_atendimento_naapa WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        28007]::bigint[] THEN
        RAISE EXCEPTION 'consolidado_atendimento_naapa 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM consolidado_encaminhamento_naapa WHERE ue_id = 978;
    IF v_ids <> ARRAY[
        24493, 24495]::bigint[] THEN
        RAISE EXCEPTION 'consolidado_encaminhamento_naapa 978: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    SELECT coalesce(array_agg(id ORDER BY id), '{}') INTO v_ids FROM consolidado_encaminhamento_naapa WHERE ue_id = 1011;
    IF v_ids <> ARRAY[
        24550]::bigint[] THEN
        RAISE EXCEPTION 'consolidado_encaminhamento_naapa 1011: a origem tem linhas fora da lista ou faltando (encontrado % linhas)', cardinality(v_ids);
    END IF;
    -- pendência: a listagem completa de 978/1011 foi feita com ids até 281567698;
    -- aqui só se varre o que foi criado depois (índice da PK).
    SELECT count(*) INTO v_qtd FROM pendencia WHERE id > 281567698 AND ue_id IN (978, 1011);
    IF v_qtd > 0 THEN RAISE EXCEPTION '% pendência(s) nova(s) em 978/1011 depois da análise; reanalisar', v_qtd; END IF;

    -- ------------------------------------------------------------ 4. impressão digital antes
    SELECT md5(string_agg(k || ':' || id || ':' || ue_id, ',' ORDER BY k, id)), count(*)
      INTO v_hash, v_qtd FROM (
                  SELECT 1 AS k, id, ue_id FROM turma WHERE id = ANY (v_t_1011_4642 || v_t_4642_6011 || v_t_978_6073 || v_t_978_1687)
        UNION ALL SELECT 2 AS k, id, ue_id FROM pendencia WHERE id = ANY (v_p_1011_4642 || v_p_978_6073)
        UNION ALL SELECT 3 AS k, id, ue_id FROM abrangencia WHERE id = ANY (v_r_abrangencia_978 || v_r_abrangencia_1011)
        UNION ALL SELECT 4 AS k, id, ue_id FROM itinerancia WHERE id = ANY (v_r_itinerancia_978 || v_r_itinerancia_1011)
        UNION ALL SELECT 5 AS k, id, ue_id FROM documento WHERE id = ANY (v_r_documento_978 || v_r_documento_1011)
        UNION ALL SELECT 6 AS k, id, ue_id FROM fechamento_reabertura WHERE id = ANY (v_r_fechamento_reabertura_978 || v_r_fechamento_reabertura_1011)
        UNION ALL SELECT 7 AS k, id, ue_id FROM registrocoletivo_ue WHERE id = ANY (v_r_registrocoletivo_ue_978 || v_r_registrocoletivo_ue_1011)
        UNION ALL SELECT 8 AS k, id, ue_id FROM consolidado_atendimento_naapa WHERE id = ANY (v_r_consolidado_atendimento_naapa_978)
        UNION ALL SELECT 9 AS k, id, ue_id FROM consolidado_encaminhamento_naapa WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_978 || v_r_consolidado_encaminhamento_naapa_1011)
    ) x;
    IF v_qtd <> 1456 OR v_hash <> '65f27e317746c891ffa18d16609bddba' THEN
        RAISE EXCEPTION 'Impressão digital antes diverge (% linhas, hash %); nada gravado', v_qtd, v_hash;
    END IF;

    -- ------------------------------------------------------------ 5. UPDATEs por id
    UPDATE turma SET ue_id = 4642 WHERE id = ANY (v_t_1011_4642) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 92 THEN RAISE EXCEPTION 'turma 1011->4642: esperado 92, alterado %', v_qtd; END IF;
    RAISE NOTICE 'turma 1011 -> 4642: % linhas', v_qtd;
    UPDATE turma SET ue_id = 6011 WHERE id = ANY (v_t_4642_6011) AND ue_id = 4642;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 41 THEN RAISE EXCEPTION 'turma 4642->6011: esperado 41, alterado %', v_qtd; END IF;
    RAISE NOTICE 'turma 4642 -> 6011: % linhas', v_qtd;
    UPDATE turma SET ue_id = 6073 WHERE id = ANY (v_t_978_6073) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 176 THEN RAISE EXCEPTION 'turma 978->6073: esperado 176, alterado %', v_qtd; END IF;
    RAISE NOTICE 'turma 978 -> 6073: % linhas', v_qtd;
    UPDATE turma SET ue_id = 1687 WHERE id = ANY (v_t_978_1687) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'turma 978->1687: esperado 1, alterado %', v_qtd; END IF;
    RAISE NOTICE 'turma 978 -> 1687: % linhas', v_qtd;
    UPDATE pendencia SET ue_id = 4642 WHERE id = ANY (v_p_1011_4642) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 278 THEN RAISE EXCEPTION 'pendencia 1011->4642: esperado 278, alterado %', v_qtd; END IF;
    RAISE NOTICE 'pendencia 1011 -> 4642: % linhas', v_qtd;
    UPDATE pendencia SET ue_id = 6073 WHERE id = ANY (v_p_978_6073) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 782 THEN RAISE EXCEPTION 'pendencia 978->6073: esperado 782, alterado %', v_qtd; END IF;
    RAISE NOTICE 'pendencia 978 -> 6073: % linhas', v_qtd;
    UPDATE abrangencia SET ue_id = 6073 WHERE id = ANY (v_r_abrangencia_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 3 THEN RAISE EXCEPTION 'abrangencia 978->6073: esperado 3, alterado %', v_qtd; END IF;
    RAISE NOTICE 'abrangencia 978 -> 6073: % linhas', v_qtd;
    UPDATE abrangencia SET ue_id = 4642 WHERE id = ANY (v_r_abrangencia_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'abrangencia 1011->4642: esperado 2, alterado %', v_qtd; END IF;
    RAISE NOTICE 'abrangencia 1011 -> 4642: % linhas', v_qtd;
    UPDATE itinerancia SET ue_id = 6073 WHERE id = ANY (v_r_itinerancia_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 25 THEN RAISE EXCEPTION 'itinerancia 978->6073: esperado 25, alterado %', v_qtd; END IF;
    RAISE NOTICE 'itinerancia 978 -> 6073: % linhas', v_qtd;
    UPDATE itinerancia SET ue_id = 4642 WHERE id = ANY (v_r_itinerancia_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 28 THEN RAISE EXCEPTION 'itinerancia 1011->4642: esperado 28, alterado %', v_qtd; END IF;
    RAISE NOTICE 'itinerancia 1011 -> 4642: % linhas', v_qtd;
    UPDATE documento SET ue_id = 6073 WHERE id = ANY (v_r_documento_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'documento 978->6073: esperado 5, alterado %', v_qtd; END IF;
    RAISE NOTICE 'documento 978 -> 6073: % linhas', v_qtd;
    UPDATE documento SET ue_id = 4642 WHERE id = ANY (v_r_documento_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 4 THEN RAISE EXCEPTION 'documento 1011->4642: esperado 4, alterado %', v_qtd; END IF;
    RAISE NOTICE 'documento 1011 -> 4642: % linhas', v_qtd;
    UPDATE fechamento_reabertura SET ue_id = 6073 WHERE id = ANY (v_r_fechamento_reabertura_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'fechamento_reabertura 978->6073: esperado 5, alterado %', v_qtd; END IF;
    RAISE NOTICE 'fechamento_reabertura 978 -> 6073: % linhas', v_qtd;
    UPDATE fechamento_reabertura SET ue_id = 4642 WHERE id = ANY (v_r_fechamento_reabertura_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 5 THEN RAISE EXCEPTION 'fechamento_reabertura 1011->4642: esperado 5, alterado %', v_qtd; END IF;
    RAISE NOTICE 'fechamento_reabertura 1011 -> 4642: % linhas', v_qtd;
    UPDATE registrocoletivo_ue SET ue_id = 6073 WHERE id = ANY (v_r_registrocoletivo_ue_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'registrocoletivo_ue 978->6073: esperado 2, alterado %', v_qtd; END IF;
    RAISE NOTICE 'registrocoletivo_ue 978 -> 6073: % linhas', v_qtd;
    UPDATE registrocoletivo_ue SET ue_id = 4642 WHERE id = ANY (v_r_registrocoletivo_ue_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 3 THEN RAISE EXCEPTION 'registrocoletivo_ue 1011->4642: esperado 3, alterado %', v_qtd; END IF;
    RAISE NOTICE 'registrocoletivo_ue 1011 -> 4642: % linhas', v_qtd;
    UPDATE consolidado_atendimento_naapa SET ue_id = 6073 WHERE id = ANY (v_r_consolidado_atendimento_naapa_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'consolidado_atendimento_naapa 978->6073: esperado 1, alterado %', v_qtd; END IF;
    RAISE NOTICE 'consolidado_atendimento_naapa 978 -> 6073: % linhas', v_qtd;
    UPDATE consolidado_encaminhamento_naapa SET ue_id = 6073 WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_978) AND ue_id = 978;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 2 THEN RAISE EXCEPTION 'consolidado_encaminhamento_naapa 978->6073: esperado 2, alterado %', v_qtd; END IF;
    RAISE NOTICE 'consolidado_encaminhamento_naapa 978 -> 6073: % linhas', v_qtd;
    UPDATE consolidado_encaminhamento_naapa SET ue_id = 4642 WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_1011) AND ue_id = 1011;
    GET DIAGNOSTICS v_qtd = ROW_COUNT;
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'consolidado_encaminhamento_naapa 1011->4642: esperado 1, alterado %', v_qtd; END IF;
    RAISE NOTICE 'consolidado_encaminhamento_naapa 1011 -> 4642: % linhas', v_qtd;

    -- ------------------------------------------------------------ 6. pós-checagem
    SELECT md5(string_agg(k || ':' || id || ':' || ue_id, ',' ORDER BY k, id)), count(*)
      INTO v_hash, v_qtd FROM (
                  SELECT 1 AS k, id, ue_id FROM turma WHERE id = ANY (v_t_1011_4642 || v_t_4642_6011 || v_t_978_6073 || v_t_978_1687)
        UNION ALL SELECT 2 AS k, id, ue_id FROM pendencia WHERE id = ANY (v_p_1011_4642 || v_p_978_6073)
        UNION ALL SELECT 3 AS k, id, ue_id FROM abrangencia WHERE id = ANY (v_r_abrangencia_978 || v_r_abrangencia_1011)
        UNION ALL SELECT 4 AS k, id, ue_id FROM itinerancia WHERE id = ANY (v_r_itinerancia_978 || v_r_itinerancia_1011)
        UNION ALL SELECT 5 AS k, id, ue_id FROM documento WHERE id = ANY (v_r_documento_978 || v_r_documento_1011)
        UNION ALL SELECT 6 AS k, id, ue_id FROM fechamento_reabertura WHERE id = ANY (v_r_fechamento_reabertura_978 || v_r_fechamento_reabertura_1011)
        UNION ALL SELECT 7 AS k, id, ue_id FROM registrocoletivo_ue WHERE id = ANY (v_r_registrocoletivo_ue_978 || v_r_registrocoletivo_ue_1011)
        UNION ALL SELECT 8 AS k, id, ue_id FROM consolidado_atendimento_naapa WHERE id = ANY (v_r_consolidado_atendimento_naapa_978)
        UNION ALL SELECT 9 AS k, id, ue_id FROM consolidado_encaminhamento_naapa WHERE id = ANY (v_r_consolidado_encaminhamento_naapa_978 || v_r_consolidado_encaminhamento_naapa_1011)
    ) x;
    IF v_qtd <> 1456 OR v_hash <> '55b4c939f371f8d25f5bde026125d57b' THEN
        RAISE EXCEPTION 'Impressão digital depois diverge (% linhas, hash %); nada gravado', v_qtd, v_hash;
    END IF;

    SELECT count(*) INTO v_qtd FROM turma WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % turmas em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM abrangencia WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de abrangencia em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM itinerancia WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de itinerancia em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM documento WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de documento em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM fechamento_reabertura WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de fechamento_reabertura em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM registrocoletivo_ue WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de registrocoletivo_ue em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM consolidado_atendimento_naapa WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de consolidado_atendimento_naapa em 1011/978', v_qtd; END IF;
    SELECT count(*) INTO v_qtd FROM consolidado_encaminhamento_naapa WHERE ue_id IN (1011, 978);
    IF v_qtd > 0 THEN RAISE EXCEPTION 'Pós-checagem: ainda há % linhas de consolidado_encaminhamento_naapa em 1011/978', v_qtd; END IF;
END $$;

-- Depois da migração:
-- 1. 1011 e 978 ficam sem turmas porque são duplicatas: tudo o que havia neles
--    era histórico das EMEIs 091626/019202. As escolas que hoje usam esses
--    códigos têm registro próprio (309281 = 4643; 307708 = 1687) e não perdem
--    nada. NÃO apagar nem trocar o código de 1011/978 neste hotfix: ainda têm
--    linhas em consolidado_dashboard_frequencia (978: 12.220; 1011: 10.235) e a
--    remoção da duplicidade é a correção estrutural (etapa 2).
--    Atenção: o SGP busca UE por código sem ORDER BY; hoje o código 307708
--    devolve o registro 978 (não o 1687). Isso já ocorre antes deste script.
-- 2. Conferência (somente leitura):
--    SELECT ue_id, ano_letivo, count(*) FROM turma WHERE ue_id IN (978,1011,4642,6011,6073,1687)
--     GROUP BY 1,2 ORDER BY 1,2;
