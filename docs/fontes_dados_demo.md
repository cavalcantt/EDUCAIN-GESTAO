# Fontes dos dados de demonstração

Os dados são fictícios, mas montados sobre informação real e pesquisada.
Quando forem para o banco, estas são as referências a conferir ou substituir
pelos dados oficiais da rede.

## Calendário escolar (`lib/dados/calendario_gestao.dart`)

| Dado | Valor usado | Fonte |
|---|---|---|
| Ano letivo 2026 | 02/02 a 18/12 | Resolução SEDUC-SP nº 125, de 22/09/2025, art. 2º |
| 1º semestre / 2º semestre | 02/02–06/07 · 24/07–18/12 | idem |
| Bimestres | 04/02–22/04 · 23/04–06/07 · 24/07–02/10 · 05/10–18/12 | idem, incisos VII a X |
| Férias docentes | 02/01–16/01 · 07/07–21/07 | idem, inciso V |
| Recesso escolar | 17/01–31/01 · 19/12–31/12 | idem, inciso VI |
| Planejamento / replanejamento | 19–20/02 · 22–23/07 | idem, art. 3º |
| Conselho de classe | até o fim de cada bimestre | idem, art. 3º |
| Fluxo de aprovação | direção até 31/12/2025; supervisor e homologação até 23/01/2026 | idem, art. 6º |
| Adesão da rede municipal | rede municipal pode aderir pela SED | idem, art. 4º |
| Feriados nacionais | 1/1, Sexta-feira Santa, 21/4, 1/5, 7/9, 12/10, 2/11, 15/11, 20/11, 25/12 | Leis 662/1949, 6.802/1980, 14.759/2023 |
| Feriado estadual | 9/7 | Lei SP 9.497/1997 |
| Feriado municipal | 6/6 (aniversário de Guararapes) | proximoferiado.net/feriados/sp/guararapes |
| Pontos facultativos | Carnaval, Corpus Christi, 28/10 | idem |
| Fundação 8/12 (padroeira) | **não** marcado como feriado — confirmar com a Prefeitura | Alesp, PL 327/2017 |

Resultado: 204 dias letivos em 2026 (mínimo de 200 pela LDB, art. 24).

Os calendários da Prefeitura de Guararapes para 2026 não foram encontrados
on-line; o modelo supõe a adesão ao calendário estadual. Datas de reunião de
pais e o histórico de tramitação das unidades são fictícios, dentro dos
prazos da resolução.

## Prontuário do aluno (`lib/dados/prontuario_gestao.dart`)

| Dado / regra | Fonte |
|---|---|
| Busca de endereço pelo CEP | ViaCEP (viacep.com.br) — consulta real, não é dado fictício |
| Ruas, bairros e CEPs dos exemplos | ViaCEP, consulta "SP/Guararapes" (ex.: R. Duque de Caxias, 16700-131, Jd. Dom Luiz Orione I) |
| DDD dos telefones de exemplo | 18 (telefone oficial da Prefeitura: (18) 3606-8000, no edital) |
| RA: número + dígito + UF | Secretaria Escolar Digital (SED-SP) |
| Validação do CPF | dígitos verificadores da Receita Federal (já existia em `mascaras.dart`) |
| Validação do Cartão SUS (CNS) | regra do DATASUS: começa com 1, 2, 7, 8 ou 9 e soma ponderada múltipla de 11 |
| Validação do NIS/PIS | pesos 3-2-9-8-7-6-5-4-3-2 (Caixa) |
| Matrícula da certidão (32 dígitos) | Provimento CNJ 63/2017 — só tamanho e ano; o algoritmo dos dígitos verificadores não é público, então não é conferido |
| Tipos de veículo do transporte | Programa Caminho da Escola (FNDE) |
| Passe escolar × frota própria | item 494 do TR |
| Dispensa de Educação Física | Lei 10.793/2003 (aluno trabalhador, militar, prole etc.) |
| Disciplinas da dispensa | componentes curriculares da BNCC |
| Deficiências | tabela do Educacenso (Inep) |
| E-mails de exemplo | domínio reservado example.com (RFC 2606) — nenhum e-mail real |

## Turmas e alunos do 5º ano A (`lib/dados/turmas_gestao.dart`, `demo_gestao.dart`)

| Dado | Fonte |
|---|---|
| Nomes dos alunos gerados | IBGE, Censo 2022 (nomes mais frequentes; Miguel, Helena, Heitor, Theo e Gael entre os nascidos na década atual) e API de nomes do IBGE |
| Sobrenomes | IBGE, Censo 2022: os 10 mais comuns (Silva, Santos, Oliveira, Souza, Pereira, Ferreira, Lima, Alves, Rodrigues, Costa) |
| Cor/raça dos gerados | proporção nacional do Censo 2022 (parda 45,3%, branca 43,5%, preta 10,2%, indígena 0,8%, amarela 0,4%) |
| Idade para o 5º ano em 2026 | corte etário de 31/3 (Resolução CNE/CEB nº 2/2018) |
| Endereços dos gerados e base de bairros/ruas | ViaCEP, logradouros reais de Guararapes |
| Horário dos turnos (4h20) | LDB, art. 34: jornada de pelo menos 4 horas no ensino fundamental |
| Salas e número da turma no cadastro | fictícios |

## Indicação e distâncias (`lib/dados/indicacoes_gestao.dart`)

| Dado | Fonte |
|---|---|
| Coordenadas de 11 escolas e 8 ruas | OpenStreetMap (Nominatim), consultado em 01/11/2026 — precisão de **logradouro** (centro da rua, não o número) |
| Escolas sem coordenada (esc-02, 05, 06, 08, 13 e 14) | o OSM não encontrou a rua; ficam "sem geolocalização" de propósito |
| Distância | linha reta (fórmula de haversine) |
| Inscrições de fora da rede | nomes do Censo 2022 e ruas reais; pessoas fictícias |

## Central de vagas (`lib/dados/vagas_gestao.dart`)

| Dado / regra | Fonte |
|---|---|
| Prioridade: criança com deficiência | Lei 13.146/2015 (LBI); MEC, programa Gestão Presente |
| Prioridade: filho(a) de mulher sob medida protetiva | Lei 13.882/2019 (Lei Maria da Penha, art. 9º, §7º) |
| Irmão na mesma unidade (pontua só nela) | MEC, Gestão Presente |
| Desempate: mais velha, depois inscrição mais antiga | MEC, Gestão Presente |
| CadÚnico e responsável trabalhador | **critérios municipais de exemplo** (não há regra federal; editáveis) |
| Data-base por série (corte 31/3) | Resolução CNE/CEB nº 2/2018 |
| Metragem por aluno (1,5 m² infantil / 1,2 m² fundamental) | parâmetros municipais comuns — **referência, não norma federal** |
| Mapa | OpenStreetMap (o edital pede Google Maps: exige chave paga) |
| Crianças da lista | nomes do Censo 2022, ruas reais; pessoas fictícias |

## Diário de classe (`lib/dados/diario_gestao.dart`)

| Dado / regra | Fonte |
|---|---|
| Frequência mínima 75% (fundamental) | LDB, art. 24, VI |
| Frequência mínima 60% (educação infantil) | LDB, art. 31, IV |
| Níveis de hipótese de escrita | psicogênese da língua escrita (Ferreiro e Teberosky) |
| Componentes do polivalente | BNCC |
| Média mínima 5,0 | **exemplo** — definida pelo regimento da rede |
| Prazo de digitação (10 dias após o bimestre) | **exemplo** — a rede define |
| IMC | só o cálculo (peso ÷ altura²); sem classificação por idade |
| Chamadas, notas e medidas do 5º ano A | fictícias, geradas sobre os dias letivos do calendário-modelo |

## PEI e projeção do quadro (`lib/dados/pei_gestao.dart`, `quadro_gestao.dart`)

| Dado | Origem |
|---|---|
| Campos do Planejamento e da Avaliação | exatamente os itens 265 e 273 do TR |
| Fluxo de validação (coordenação → supervisão) | itens 285 a 320 do TR |
| Elegibilidade | aluno com deficiência/transtorno do Educacenso ou AEE cadastrado (item 252) |
| PEIs do Enzo (TEA, 5º ano A) | fictícios; textos de planejamento comuns em PEI de TEA (rotina visual, prancha de comunicação) |
| Projeção de 2027 da esc-01 | fictícia, a partir das turmas atuais |

## Espaços físicos (`lib/dados/espacos_gestao.dart`)

| Dado | Origem |
|---|---|
| Endereço da sede (Rua João Batistela, 715) | real — local da PoC informado no edital |
| Feriados da validação | os mesmos de Guararapes do calendário (pesquisados) |
| Espaços, capacidades, equipamentos, plaquetas e reservas | fictícios |
| Parâmetros (24 h, 90 dias, 30–480 min, 3 por CPF) | exemplo — a Secretaria configura |
| Validação do CPF da comunidade | dígitos verificadores da Receita Federal |

## Almoxarifado e patrimônio (`lib/dados/almoxarifado_gestao.dart`)

| Dado | Origem |
|---|---|
| Regras de lote, estorno, janela de 30 dias, duas etapas, ponto de pedido e curva ABC (20% → A, 30% → B) | itens 978 a 1071 do TR |
| Cadeira escolar "CJA-04" | classe de tamanho de conjunto aluno da ABNT NBR 14006 (usada nas atas do FNDE) |
| Endereço do almoxarifado na guia (Rua João Batistela, 715) | real — sede informada no edital |
| Produtos, saldos, preços, solicitações e bens patrimoniais | fictícios |
| IP e user-agent na auditoria | "registrado pelo servidor" — só existe com backend |

## Qualidade dos serviços — limpeza (`lib/dados/qualidade_gestao.dart`)

| Dado | Origem |
|---|---|
| Conceitos e pontos (Ótimo 100, Bom 80, Regular 50, Ruim 30) | Anexo VII "Avaliação da Qualidade dos Serviços de Limpeza, Asseio e Conservação Predial" — edital da Fundação Florestal do Estado de SP, SEI 262.00006316/2025-17 (modelo paulista) |
| Nota = soma dos pontos ÷ itens vistoriados (N/A fora) | mesmo anexo (Relatório VII.1) e itens 1271 a 1273 do TR |
| Faixas da fatura (≥90 → 100%, ≥70 → 90%, ≥60 → 80%, ≥50 → 65%, <50 → 50%) | mesmo anexo, quadro "Resultado final" |
| Catálogo de itens (especificações técnicas, todos os ambientes, sanitários, áreas livres, equipamentos, uniformes) | mesmo anexo, itens 4.2 a 4.7; conferido com a Planilha de Avaliação de Qualidade de Limpeza do DNOCS |
| Mínimo de 20 itens para finalizar | exemplo — a Secretaria configura (item 1266) |
| Respostas, notas, escolas bloqueadas (esc-13, esc-14) e estorno da esc-02 | fictícios |

## Portfólio infantil (`lib/dados/portfolio_gestao.dart`)

| Dado | Origem |
|---|---|
| Campos de experiência (5) | BNCC — Resolução CNE/CP nº 2/2017 |
| Campo complementar de computação | Normas de Computação na Educação Básica — complemento à BNCC (Resolução CNE/CEB nº 1/2022) |
| Série efetiva pela data de nascimento (corte 31/3) | Resolução CNE/CEB nº 2/2018 (a mesma régua da central de vagas) |
| Siglas M1, M2, E1, E2 | o TR não define; leitura adotada: Maternal I, Maternal II, Pré I, Pré II (sondagem da escrita só no E2 = 5 anos) |
| Produções por semestre, grafismo, autorretrato, escrita do nome, sondagem | itens 374 a 381 do TR |
| Hipóteses da sondagem | Ferreiro & Teberosky (as mesmas do diário) |
| Dias letivos de cada semestre | contados no calendário modelo 2026 da rede (Resolução SEDUC-SP 125/2025) |
| 12 crianças do Pré I A (esc-13), nomes | gerados com os nomes mais comuns do Censo 2022 (IBGE); fictícias |
| Relatórios, legendas, códigos e assinaturas | fictícios |

## Supervisão escolar (`lib/dados/supervisao_gestao.dart`)

| Dado | Origem |
|---|---|
| Estrutura do Termo de Visita (data, horário, interlocutores, ações, assinaturas) | registro oficial do supervisor de ensino na rede paulista (Termo de Visita/Acompanhamento), descrito em pesquisas da UNESP, Unicamp e Uninove |
| Itens do checklist de documentação | documentos com exigência legal ou de programa: proposta pedagógica e busca ativa (LDB, art. 12), Educacenso, Sistema Presença (Bolsa Família), PDDE (FNDE), cardápio do PNAE por nutricionista (Lei 11.947/2009), AVCB |
| Fluxos (checklist em 3 etapas, termo em 4, reset ao editar, justificativa na recusa) | itens 1332 a 1386 do TR |
| Supervisores (Márcia Antunes Prado, Roberto Lemes Fonseca), vínculos, respostas e termo tv-1 | fictícios |

## Frequência dos servidores (`lib/dados/frequencia_gestao.dart`)

| Dado | Origem |
|---|---|
| Faltas abonadas: até 6 por ano, 1 por mês | Lei 10.261/1968 (SP), art. 110 §1º, redação da LC 294/1982 — referência; o município parametriza (a LC 1.361/2021 mexeu nesse regime no estado) |
| Licença gala e nojo de 8 dias | Lei 10.261/1968 (SP), art. 78 — referência |
| Tempo bruto, líquido (efetivo exercício) e de unidade escolar | conceitos da contagem de tempo paulista (Ficha 100; POP de contagem de tempo da Secretaria da Saúde-SP) |
| Teto da falta aula (49% da carga do dia), gratificação de assiduidade (só QM e QAE; integral com frequente, abonada, gala e nojo; parcial com férias, licença-prêmio e recesso) | itens 744 e 763 do TR |
| Professores | os do cadastro de exemplo; vínculo efetivo → QM |
| Servidores do apoio, faltas, banco de horas, HTPC, substituição, valor da gratificação (R$ 300) | fictícios |

## VAAR e integração SED (`lib/dados/vaar_gestao.dart`, `lib/dados/sed_gestao.dart`)

| Dado | Origem |
|---|---|
| Condicionalidades e redução de desigualdades | Lei 14.113/2020 (Fundeb), art. 14 |
| Retido por frequência abaixo de 75% | LDB, art. 24, VI |
| 1º e 2º anos "em continuidade" | Resolução CNE/CEB nº 7/2010, art. 30, §1º (três anos iniciais como ciclo sem interrupção) |
| Grupos de cor/raça | classificação do IBGE (Censo) |
| Alunos, notas e frequências | os do cadastro de exemplo (fictícios) |
| Códigos e nomes dos serviços NCA | itens 1497 a 1537 do TR |
| Caminhos da API da SED | **não confirmados**: ficam em branco e são configurados com a documentação da SEDUC na homologação |

## Atribuição e pessoal (`lib/dados/atribuicao_gestao.dart`)

| Dado | Origem |
|---|---|
| Fluxo (inscrição só de efetivos, análise da unidade, recurso julgado pelo administrador, classificação, lotação automática) | itens 667 a 679 do TR |
| Tempos da contagem (função, cargo atual, cargo anterior, UE) | Ficha 100 do módulo de frequência, até 31/12 do ano anterior |
| Pesos por dia (0,001 / 0,005 / 0,002 / 0,001) e valores dos títulos (doutorado 5, mestrado 3, especialização 1, aperfeiçoamento 0,5, extensão 0,1, teto 1, mínimo 30 h, validade 5 anos) | **exemplo** — o TR manda usar os "valores em resolução"; a SME informa a resolução vigente do município |
| Certificados, prontuários e inscrições | fictícios |

## Controle de Eventos (`lib/dados/eventos_gestao.dart`)

| Dado | Origem |
|---|---|
| Regras (autorizados, CPF + nascimento, QR por hash, presença diária, captcha) | itens 30 a 64 do TR |
| Hash da inscrição | SHA-256 (pacote `crypto`) |
| CPF de exemplo (529.982.247-25, 111.444.777-35, 390.533.447-05) | números de teste com dígitos verificadores válidos, sem titular real conhecido |
| Eventos, pessoas e PIN do operador (4321) | fictícios |

## Portal da família e tarefas (`lib/dados/familia_gestao.dart`, `lib/dados/tarefas_gestao.dart`)

| Dado | Origem |
|---|---|
| Frequência e boletim | diário de classe de exemplo (5º ano A, esc-01) |
| Cardápio | exemplo; no PNAE o cardápio é elaborado pela nutricionista responsável técnica (Lei 11.947/2009, art. 12) |
| Conta de demonstração (CPF 529.982.247-25 / senha "familia") e comunicados | fictícios |
| Tarefa "Frações no dia a dia" | fictícia |

## Seleção de profissionais e relatórios gerais (`lib/dados/selecao_gestao.dart`, `lib/telas/relatorios_gerais_screen.dart`)

| Dado | Origem |
|---|---|
| Desempate por idade mais elevada | Estatuto da Pessoa Idosa — Lei 10.741/2003, art. 27, parágrafo único |
| Fluxos (edital, anexos, recursos em 3 fases, ensalamento, gabaritos, classificação) | itens 798 a 809 e 1109 a 1147 do TR |
| Boleto | documento de demonstração (prefixo 001 + dados da inscrição); o oficial depende do convênio bancário |
| Regiões das escolas (Região 01 a 03) | exemplo — a SME define |
| Processos, candidatos, taxas e gabaritos | fictícios |

## Unidade escolar, processos e geolocalização (`lib/dados/unidade_gestao.dart`, `lib/dados/processos_gestao.dart`, `lib/dados/rotas_gestao.dart`)

| Dado | Origem |
|---|---|
| Rota a pé e de carro | OSRM dos servidores da FOSSGIS (routing.openstreetmap.de, perfis routed-foot e routed-car), sobre dados do OpenStreetMap |
| Estimativa sem roteador | linha reta (haversine) × 1,3 de sinuosidade urbana; 5 km/h a pé e 30 km/h de carro (valores de referência, não medidos no município) |
| Acúmulo de cargo | CF, art. 37, XVI (compatibilidade de horários); limite de 64 h semanais e os 3 integrantes da comissão são exemplo — a norma municipal define |
| Ato de criação "Decreto 0000/2010", telefone (18) 3606-0001, APM e membro | fictícios |
| Setores da SME (Gabinete, Supervisão, RH, Pedagógico, Compras, Jurídico) | exemplo — a SME define |
| Peças e tamanhos de uniforme | numeração infantil usual (2 a 16) e adulta (P a GG); exemplo |
| Notas da manutenção (1 a 5) | itens 1073 e 1074 do TR |

## Transporte, alimentação e bibliotecas (`lib/dados/transporte_gestao.dart`, `lib/dados/alimentacao_gestao.dart`, `lib/dados/biblioteca_gestao.dart`)

| Dado | Origem |
|---|---|
| Composição dos alimentos por 100 g (energia, proteína, lipídio, carboidrato, fibra, cálcio, ferro, sódio, vitamina C) | TACO 4ª ed. revisada e ampliada (NEPA/UNICAMP, 2011), Tabela 1 — PDF no site do CFN; "Tr" e "NA" lidos como 0 |
| Sódio do sal refinado (39.340 mg/100 g) | estequiometria do NaCl (22,99 / 58,44); a TACO não traz o valor |
| Valores de referência por refeição (20% e 30% das necessidades) | Res. CD/FNDE 6/2020, Anexo IV, na redação da Res. CD/FNDE 20/2020 (DOU 03/12/2020) — ex.: 6 a 10 anos, 20%: 329 kcal, 45–53 g carboidrato, 8–12 g proteína, 9–13 g lipídio |
| Nutricionista responsável pelo cardápio | Lei 11.947/2009, art. 12 |
| Preços, estoques, validades, receitas e cardápio | fictícios |
| Motorista: CNH D ou E, 21 anos | CTB, art. 138 |
| Curso especializado de transporte escolar (50 h, validade de 5 anos) | Res. CONTRAN 789/2020 (Anexo II) — conferido em fontes secundárias (TCE-PR; comentários ao art. 138) |
| Paradas das rotas | ruas reais de Guararapes com coordenadas do OpenStreetMap; números das casas fictícios |
| Km útil/ocioso | linha reta × 1,3 entre os pontos (estimativa) |
| Veículos, placas, RENAVAM, chassi, garagem, motoristas, viagens | fictícios |
| ISBN (dígito verificador) | ISO 2108 (ISBN-10 módulo 11; ISBN-13 módulo 10) |
| CDD com prefixo B (B869.3) e CDU 821.134.3(81) | uso corrente para literatura brasileira |
| Obras do acervo | domínio público: Machado de Assis (†1908) e Monteiro Lobato (†1948) — Lei 9.610/1998, art. 41; editoras e tombos fictícios |
| Prazos de empréstimo, limites e renovações por grupo | exemplo — a SME define |
