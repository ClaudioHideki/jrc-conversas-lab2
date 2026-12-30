<!-- jrc-operational-init:v1 -->
# Backlog operacional — JRC Conversas LAB2 — Grupo JRC

- **Acesso individual à operadora.** [Vínculo por usuário e TOTP](docs/adr/20261230-brd-operadora-individual.md) implementados e testados com dados sintéticos. Pendentes a suíte Rails integrada e a confirmação do formato de status 2FA do bRd em homologação.

- **JRC Operadora no Control Desk.** [Integração original](docs/adr/20261229-brd-operadora.md) e [delegação por usuário, unidade e operação](docs/adr/20261230-brd-operadora-delegacao.md). A delegação passou nos testes sintéticos de serviços e Vue. Pendentes a CI Rails integrada, a homologação autenticada e a validação externa em central de testes.

- **Inicialização do Dokploy.** [Teste obrigatório de instalação e atualização](docs/adr/20261229-dokploy-init.md). Preservar a primeira exceção do init se houver recorrência.

- [ ] **Operadora, conta 1 e caixa 62.** O Control Desk em `87610d89e` inclui a delegação sobre `d1872d767`. O receptor de `ab27e427` estava em outro ramo. A integração preserva ambos e os testes de instalação e atualização do Dokploy. A [suíte Rails](.github/workflows/jade-meta-62.yml) confere as duas revisões, a preservação do Control Desk, a migração em banco descartável e seis arquivos de regressão. Aguardar o resultado da CI e a imagem aprovada. Antes da implantação, reconferir a base vigente em Rails e Sidekiq e preservar qualquer alteração posterior. Antes da ativação, confirmar a ausência de vínculo de instância, o webhook assinado e a revisão configurada no Broker. Registrar o aceite de ponta a ponta separadamente.

- **Telas unificadas do PABX.** [Decisão e testes sintéticos](docs/adr/20261229-brd-telas-unificadas.md). Pendente validar a aplicação completa em CI e o acesso autenticado com os perfis da unidade.

- **Números do PABX.** [Exibição administrativa dos DIDs](docs/adr/20261229-brd-exibicao-did.md). Conferir em CI com as versões fixadas e validar o acesso autenticado por perfil antes de liberar a versão.

- **Filas e destinos bRd.** [Revisão de importação e horários](docs/adr/20261229-brd-filas-horarios.md). Repetir em CI isolada com as dependências fixadas e os 31 casos protegidos de áudio institucional. Validar o fluxo autenticado antes de uma homologação externa.

- **Integração bRd por operação.** [Escopo e limites da validação sintética](docs/adr/20261229-brd-integracao.md). Validar os requests, as reservas concorrentes e o fluxo autenticado em CI isolada. Faltam 11 operações de identidade, OAuth e credenciais, além de respostas externas e opções específicas de ramal.

- **Consulta automática dos cartões.** [Implementação e validação sintética concluídas](docs/adr/20261228-brd-consulta-automatica.md). Revalidar os ajustes de lint da consulta em CI. Na homologação externa, conferir a leitura por unidade e as mensagens de configuração com o fornecedor autorizado.

- **Homologação consolidada bRd.** [Conferir os contratos por unidade](docs/adr/20261228-brd-consolidado.md), validar os destinos T, os atributos de filas, a autorização de troncos e o mapeamento CDR e obter uma referência de gravação homologada antes de permitir a reprodução.

- **Ramais paginados.** [Correção local e regressão sintética](docs/adr/20261228-brd-extension-pages.md). Após autorização, validar a consulta da unidade, conferir a contagem e revisar as diferenças antes de importar. A CI isolada usa dados sintéticos. Publicação e implantação pendentes.

- **Publicação no PABX.** Em central de teste autorizada, conferir os identificadores devolvidos e a leitura dos campos alterados. Validar a composição final de filas e URAs com o responsável pela operação. Manter bloqueado o reenvio de resultados inconclusivos.

- **Sincronização por unidade.** Conferir as respostas de DIDs e os períodos de expediente em homologação externa. A cópia de arquivos depende do contrato de mídia e das inspeções da biblioteca.

- **Catálogo do PABX.** Consulta sob demanda e vínculo local de filas com revisão. Os testes isolados cobrem a seleção de unidade, o acesso revogado e os vínculos concorrentes. Conferir os seis formatos em homologação antes de habilitar a leitura real.

- **Control Desk e bRd.** Integrar à base 7dd3fe12 a conferência da URA por revisão, o inventário de leitura autorizado e o ensaio de fila do 7ba02ae6. Validar o isolamento antes de qualquer consulta. A telefonia real continua pendente de homologação.

- **Control Desk, layout interno.** A Figura 2 e as seções usam a área de conteúdo do Control Desk. O menu principal e a barra superior permanecem iguais aos de produção em f4bbc75d, inclusive dentro do Control Desk. A navegação do Call Center fica no cabeçalho interno. As permissões, alçadas, integrações e a Central de Aprovações continuam sob controle dos módulos nativos. A validação integrada e o aceite visual da imagem permanecem pendentes.

- **Integração de 14/12/2026.** O histórico do Webphone e os ramais supervisionados foram adaptados ao discador da main. A migração reconhece a coluna e o índice já criados pela imagem anterior. Os testes do Backoffice agora verificam a consulta compartilhada e o recorte pessoal. O teste do WhatsApp seleciona um agente antes de confirmar. A implantação segue manual.

- [x] Implementar autorização individual do histórico no Webphone e testar com dados fictícios. [ADR 0007](docs/adr/0007-webphone-historico-por-agente.md).
- [ ] Validar o contrato do CDR, as gravações e a configuração na conta que receberá o histórico.
- [x] Exibir ramais da equipe e histórico em Nova ligação, conforme a supervisão por fila.
- [ ] Validar com o PABX uma fonte de registro SIP remoto para Ramais da equipe.

- **Canal automático de pesquisas, 09/12/2026.** Prioriza WhatsApp e usa e-mail elegível quando o WhatsApp estiver indisponível antes do envio. [Decisão](docs/adr/0017-pesquisa-automatica-service-desk.md).

- **Pesquisas de satisfação do Service Desk, 08/12/2026.** Configuração por unidade, disparo após o encerramento confirmado, links revogáveis sem validade e painel com carregamento automático. [Escopo e compatibilidade](docs/adr/0017-pesquisa-automatica-service-desk.md).

- [x] **Ativos, SLA e Aprovações, 08/12/2026.** Cadastro com patrimônio, série, identificação técnica, aquisição e garantia. Médias de SLA observado em minutos na tela e no CSV específico. A proposta usa os controles nativos de produto, preço e desconto. A Central reúne solicitações e regras em tabelas, com a mesma operação de solicitação em diálogo. [Escopo e compatibilidade](docs/adr/0016-cadastro-ativos-sla-aprovacoes.md).

- [x] Confirmar e revogar destinatários do Service Desk no escopo do chamado e da caixa. [Procedimento operacional](docs/jrc_consolidation/service-desk-reply-identity-runbook.md).

- [x] **Abas do chamado, 07/12/2026.** Atendimento abre com descrição, interações autorizadas e solução registrada. Conversas mantém o envio existente com uma apresentação mais compacta. Detalhes reúne os campos e as ações de edição em seções verticais.

- [x] **Fluxo do Atendimento, 07/12/2026.** A aba apresenta notas e etapas do chamado em uma linha cronológica até o encerramento registrado. Os 75 testes Vue passaram, incluindo a exclusão de conversas vinculadas e notificações automáticas desse fluxo. O teste de requisição permanece pendente porque o Docker local retornou HTTP 500. Publicação e aceite em produção pendentes.

- [x] **Cadastro e abertura da primeira conversa no chamado, 03/12/2026.** A aba Conversas permite completar o telefone ou o e-mail do solicitante vinculado. O botão Abrir conversa usa a caixa autorizada selecionada, preserva o rascunho e cria o vínculo sem enviar uma mensagem. A validação local passou com 142 exemplos Rails e 91 testes Vue. Publicação e implantação pendentes.

- [x] **Destinatário ausente com telefone visível no chamado, 03/12/2026.** O chamado mostrava os dados adicionais do solicitante, mas a resposta exigia telefone ou e-mail no campo principal do contato. A seleção de caixas agora usa os mesmos dados exibidos no chamado. Quando o campo principal está vazio, a abertura ou resposta preenche o cadastro da própria pessoa, com autorização de edição e após conferir se o endereço pertence a outro contato. Os três cenários específicos falharam na base `48e00a66`. Com a correção, passaram 139 exemplos Rails e 90 testes Vue com dados sintéticos. Publicação e validação em produção pendentes.

- [x] **Respostas do Service Desk pelo canal escolhido, 03/12/2026.** O filtro do chamado excluía caixas WhatsApp diretas com configuração local verificada. O histórico também exibia o status inicial de uma mensagem como aceite do provedor. A aba Conversas utiliza o envio normal da caixa autorizada, mantém o vínculo com o solicitante e exibe o estado de entrega a partir dos recibos disponíveis. Passaram 67 exemplos Rails e 90 testes Vue com dados sintéticos. O recibo do envio original em produção permanece pendente.

- [x] **Timeout nas listas e contadores do Atendimento em 01/12/2026.** Na base `dd4c36aa`, a checagem do Broker usava 15 segundos de espera por leitura HTTP, o mesmo limite da requisição Rails. A consulta `/context` e a prova `/routing-context` agora dividem um segundo. Se a prova expirar, o compartilhamento dependente do Broker fica indisponível e a leitura autorizada pelos vínculos locais continua. Em HTTPS sintético com Ruby 3.4.12, a primeira chamada lenta e as duas chamadas lentas foram encerradas em cerca de um segundo, a prova válida rápida foi aceita e o POST simulado completou após um segundo. Cobertura RSpec adicionada para lista, contadores e política, ainda sem execução Rails neste ambiente. CI, imagem, implantação e aceite operacional pendentes.

- [x] **Atendimento com conversa aberta, 27/11/2026.** No Chrome, com 690 px de altura disponível, medir o painel interno alternava a altura útil entre 610 e 634 px e deslocava a lista e a conversa em 18 px. A densidade agora usa a altura externa do Atendimento. A regressão Playwright em `voice-v4.spec.ts` falhou na base `517f2785` e passou após a correção, incluindo redimensionamento para 600 e 800 px. Passaram os cinco cenários desktop de voz e Atendimento e os 183 testes Vue de inbox. CI remota, imagem, implantação e aceite no Grupo JRC pendentes.

- Contact Center / Chamada ativa usa os controles do softphone para a sessão SIP deste navegador. Um atendimento selecionado exige correspondência de conta, provedor e identificador da sessão. A Central de Relatórios reúne Atendimento, CRM, Service Desk e Projetos com os filtros, exportações e regras de acesso de cada módulo. Validação local com 109 testes Vue e SIP e Chrome com chamadas sintéticas, abas e diálogos. O painel de ramais é mantido no repositório separado do monitor.

- [x] **Navegação e layouts do CRM — validação local em 2026-11-28:** Ordenação A–Z em Contatos usa a listagem paginada. Na última etapa do negócio, Salvar e abrir agenda grava a atividade no mesmo fluxo de criação e navega para a data selecionada. O menu agrupa todos os destinos existentes e abre diretamente Pipelines e etapas. Nova proposta, Gestão de equipe e Relacionamento/CS usam informações dos registros existentes. Validação direcionada com 166 testes Vue e seis fluxos no Chrome com dados sintéticos. CI, imagem e implantação nesta revisão estão pendentes.

- [x] **Negócios e Empresa 360° — validação local em 2026-11-28:** Negócios só montava a lista e abria o carregamento do detalhe em um painel lateral. A Empresa 360° abria o formulário por navegação ao Service Desk. A tela de Negócios agora alterna Lista e Kanban no mesmo endereço, abre o mesmo detalhe e usa a mesma largura nos diálogos. A tela completa da empresa tem a ação Fechar. Na Empresa 360°, crie um chamado sintético, feche o comprovante e confirme que o painel da mesma empresa continua aberto com o contador atualizado. Cenários executados no Chrome com respostas sintéticas e 163 testes Vue direcionados aprovados. Validação na branch local. CI, imagem e implantação pendentes.

- [x] **SD-SAVE-403-20261123 — implementação e validação locais:** Causa comprovada na API isolada, `IntakeRuleApplication#record_sla!` na linha 28 da base b6cfb57 exigia permissão manual para aplicar SLA publicado. Persistência compartilhada, autorização manual preservada e frontend mantém formulário após 403. 1.068 cenários Rails cobertos com revalidação dos 19 de abertura após corrigir a expectativa nativa 404; 22 concorrentes e 1.153 Vue aprovados, além de 74 verificações finais direcionadas. Sem push, merge ou deploy; homologação produtiva pendente. [Relatório](docs/jrc_consolidation/service-desk-save-403-validacao-20261123.md); [ADR0009](docs/adr/0009-sla-publicado-na-criacao-autorizada.md).

  Ajuste final de destinatários: fila padrão de serviço inativa não antecede o destino interno válido; destinatários exigem autenticação nativa ativa. 176 Rails e 87 Vue revalidados, incluindo 25 casos de abertura e escolhas de outras equipes/filas, padrão desabilitado, replay e negação de destinos inválidos. Sem exceções por usuário ou novas permissões.

- [x] **ABERTURA-AGENTES-20261119:** Publicado o produto ab6bba04 sobre a imagem f494fd38. Abertura interna em nome próprio sem dependência do diretório comercial, escolha de destinatários de outros departamentos da unidade e recuperação de rota com nova autorização. 51 testes Vue locais, CI44573517512 e build44577404793 aprovados; 1309 exemplos Rails principais, concorrência de 21 + 2 + 2 exemplos, 1622 testes frontend e 24 cenários de navegador. Digest `51eda0b1` conferido diretamente no GHCR, linux/amd64 e revisão exata; smokes antes/depois da publicação. Sem implantação ou mudança de permissões produtivas; aceite da sessão do Ronald pendente após atualização. [Imagem e evidências](docs/jrc_consolidation/abertura-chamados-agentes-release-20261119.md); [ADR0008](docs/adr/0008-abertura-interna-por-destinatario.md).

- [x] **INBOX-RESPONSIVO-20261118:** Publicado o produto f494fd38 sobre a base e6bd4cc9, preservando o runtime d3d66232. Layout compacto, contexto em popup e Ampliar conversa com rascunho preservado. 200 testes locais, quatro resoluções Chrome e build44363528959 aprovados; 2759 testes frontend, 168 Rails e smokes antes/depois da publicação. Digest e1502e54 confirmado diretamente no GHCR, linux/amd64 e revisão exata. Corrigido o hostname do espelho Ubuntu que havia interrompido o primeiro build, sem remover gates. Sem implantação. [Evidências e imagem](docs/jrc_consolidation/inbox-responsive-release-20261118.md); [ADR0007](docs/adr/0007-visualizacao-responsiva-da-conversa.md).

- [ ] **OPUS-MIME-20261117:** Alinhar Marcel/Broker em LIVE e histórico com assinatura Ogg/Opus, mantendo envelope/hash. RED44154858796:74/75 nativos; correção e GREEN pendentes. Base runtime6886261 + main89779191 preservadas. Ver ADR0006. Sem deploy ou novo envio real nesta etapa.

## Estado vigente — publicação de 16/11/2026

- [x] **RETENTION-RELEASE-20261116:** Proteção de histórico/recibos, main funcionald468, imagem e deploy Grupo JRC concluídos; [evidências e digests](docs/jrc_consolidation/release-20261116-result.md).
- [x] **CLOCK-FIXTURES / RELEASE-LINT / CLOUD-REPLY-20261116:** CI final e construção aprovadas sem afrouxar escopo por conta ou assertions. Smokes da imagem por digest aprovados.
- [x] **PROPOSTA-POPUP / SEGMENTO-20261116:** Incrementos preservados na imagem consolidada e implantada.
- [ ] **ACCEPTANCE-20261116:** Entrega física, grupos, distribuição e mídia antiga permanecem pendentes. Capabilities200 e Minhas25→34 confirmam etapas específicas, não sincronização integral.

## Registro anterior da preparação (histórico)

- [ ] **ENCERRAMENTO-ENVIO-20261117:** Corrigir o cliente HTTP que rejeita a intenção manual antes do POST na imagem 68862610 já implantada. Dois cenários de formulário com cliente real reproduziram zero envios, com e sem motivo. Preservar o encerramento sem requisitos extras, tempo/SLA reais e confirmações independentes; concluir testes e nova imagem sobre a base publicada. [ADR0005](docs/adr/0005-encerramento-manual-sem-bloqueio-sla.md).

- [x] **ENCERRAMENTO-LIVRE-SLA-20261117:** Publicado o produto 68862610 sobre a imagem a5d5e1a. Encerramento manual por funcionários com acesso ao chamado sem requisitos extras; tempo real e SLA configurado preservados, cálculo pendente quando não há configuração válida. CI44139348538 e build44142694078 aprovados; 29 testes Vue locais, suíte principal Rails1303, frontend1617 na integração/2757 no build e24 cenários de navegador. Digest53b9ebc6 conferido diretamente no GHCR, linux/amd64 e revisão exata confirmados; smokes antes/depois da publicação aprovados. Sem implantação. [Evidências e imagem](docs/jrc_consolidation/encerramento-livre-sla-release-20261117.md); [ADR0005](docs/adr/0005-encerramento-manual-sem-bloqueio-sla.md).

- [x] **CHAMADOS-PROJETOS-20261117:** Publicado o produto a5d5e1a sobre a imagem d468beb8. Escolha de empresa/unidade e destinatário elegível na abertura interna; criação por agentes habilitados respeitando negações explícitas; projetos somente do responsável/participante, administradores veem toda a conta; indicadores corrigidos e encerrados em popup paginado. CI44095082428 e build44098840211 aprovados; 97 testes locais, suíte principal Rails1299, frontend1615 na integração/2755 no build e24 cenários de navegador. Digest7fbe9fc9 confirmado diretamente no GHCR, linux/amd64 e label da revisão conferidos; smokes antes/depois da publicação aprovados. Sem implantação. [Resultado e referência exata](docs/jrc_consolidation/chamados-projetos-release-20261117.md); [ADR0004](docs/adr/0004-chamados-destinatarios-projetos-escopo.md).

- [ ] **CLOUD-REPLY-FIXTURE-20261116:** O build `43981129768`, job `133697571732`, SHA `1ea2f455`, encontrou RED de 1/168 exemplos no reply Cloud (`incoming_message_whatsapp_cloud_service_spec.rb:346`). A fixture criava a conversa sem conta explícita, divergindo da caixa/contato, e o clock corretamente escopado por conta recusou a mensagem recebida. Adicionada somente `account: whatsapp_channel.account` nessa conversa, preservando as assertions de conteúdo e referências da resposta e sem alterar a factory global ou o produto. Os 11 exemplos Cloud entram também no gate inicial CSAT/clock/Webhooks, elevando o mínimo de 28 para 39. Artifact RED `14282453508`; aguardar GREEN de CI e nova construção autorizada, pois o build foi interrompido antes de publicar imagem.

- [ ] **RELEASE-LINT-20261116:** SHA `3d30b82f` aprovou o gate curto Rails (28 + 33 + 74 + 6 + 439 + 156 + 38 exemplos) e Broker/Flow (4 + 1.023 + 4 Rails, 164 frontend). O gate Projetos `43976142193`, job `133680673748`, passou 2 + 1.294 + 21 + 2 exemplos Rails e bloqueou no RuboCop `--only Lint`: 1.096 arquivos inspecionados, somente três ocorrências de `Lint/AmbiguousBlockAssociation`, nas assertions de retenção e de pontuação de relacionamento. Adicionados apenas parênteses explícitos para os três argumentos com bloco, sem alterar expectativas, produto ou regras do gate. Artifact RED `14281770697`; aguardar nova CI no SHA corrigido antes de liberar a imagem.

- [ ] **CLOCK-FIXTURES-20261116:** O refresh do relógio preserva a associação compartilhada e atributos pendentes, mantendo a leitura por `account_id` + `conversation_id`. CI `43973873010`, SHA `ddc7bfd8`, aprovou CSAT/clock 8, retenção 33, nativo 74, badges 6, genéricos 439, histórico/mídias/Minhas/outbound 156 e busca 38, todos sem falhas. O gate amplo `43974827085`, job `133675987354`, identificou 20 falhas em 1.023 exemplos: a fixture de `Webhooks::Trigger` criava a conversa em conta diferente da caixa/mensagem. Corrigida somente essa fixture com conta explícita e incluídos seus 20 exemplos no gate curto CSAT/clock, agora mínimo 28. Não alterar a factory global de conversas nem afrouxar o filtro de conta do produto. Concluir CI no SHA corrigido antes de liberar a imagem; nenhuma validação física ou implantação é inferida desses testes.

- [ ] **RETENTION-RELEASE-20261116:** Pedido posterior autoriza concluir testes, imagens, main e deploy Grupo JRC. Consolidou a retirada de filtros de segmento e o popup de propostas; preserva a frente Call Center em WIP fora desta release. ADR0003 protege destruição de histórico antes de efeitos, sem apagar recibos/KEEP. RED inicial:21 exemplos/16 falhas; primeira correção:22 exemplos/1 falha adicional comprovada em AccountDeletionService,21 aprovados incluindo corrida PostgreSQL. Correção final e CI em andamento. Aceite físico WhatsApp continua separado.

- [ ] **WHATSAPP-RELIABILITY-20261116:** Candidata de estados outbound honestos e recibo LIVE imutável, mídia em custódia privada, reuso estrito LIVE/V2 e clocks separados para cronologia/não lidas. Desenho: [ADR0002](docs/adr/0002-recibo-live-custodia-broker.md); execução: [plano local](docs/jrc_consolidation/live_ingress_receipt_plan_20261116.md). Usuário autorizou branch de testes no GitHub Actions; CI e E2E sintético em fechamento, sem merge/imagens/deploy/envio físico. Helper e componente de publicação passaram 10/10 localmente; runtime Rails3.4.12 e build elegível devem ser verificados na CI. Lifecycle hard delete permanece gate de release; a autoridade de bots legados não foi removida por suposição.
- [ ] **PROPOSTA-POPUP-20261116:** Detalhes comerciais em popup nativo, com X/Esc/fundo e preservação do rascunho. 46 testes locais aprovados; concluir CI e imagem. Escopo: [ADR](docs/adr/20261116-proposta-popup.md).

- [ ] **CC-RECORDING-PRIORITY-20261215:** Preparada extensão compatível das políticas nativas com critérios de fila/equipe, menor prioridade vencedora, bloqueio de empates, prévia e revisão contextual. Preserva v1/v2, permissões, unidade, auditoria redigida e CAS. Catálogos externos permanecem bloqueados. Testes direcionados e três disputas PostgreSQL preparados; a primeira QA parou na referência obsoleta de infraestrutura e a segunda no lint do novo código, sem executar Rails/Vue. Correção de lint e editor nativo de critérios/prioridades agrupados, com prévia contextual, revisão obrigatória, catálogo paginado e bloqueio de repetição após resultado incerto. A validação atual e o Chrome continuam pendentes. [Decisão e limites](docs/adr/20261215-recording-policy-priority-and-native-scope.md).


- [ ] **CC-IVR-LOCAL-RESTORATION-20261214:** Candidata de preparação local de restauração a partir da versão nativa completa de URA: comparação, justificativa, confirmação, nova versão imutável, origem auditada, nonce idempotente e revisão esperada. Reutiliza IvrDraftWrite e os controles nativos; não restaura a partir da auditoria sanitizada e não publica/reverte no PABX. Preserva carregar/exportar versões e os fluxos existentes. Preparados 15 testes API/PostgreSQL (três corridas reais), sete Vue e extensão do detalhe de auditoria. Código em andamento, ainda sem execução de lint, Rails, Vue ou Chrome; não representa aceite dos requisitos.

- [ ] **CC-REVIEW-ESCAPED-COMPARISON-20261215:** A QA 49434688068 preservou as 160 identidades Rails positivas (54 executadas, 106 comprovadamente inalteradas) e executou 258/258 Vue. RuboCop sem novas infrações; restaram três diretivas v-text proibidas pelo projeto. Substituídas por interpolação escapada e blocos de código curtos, mantendo exatamente o conteúdo, sem v-html, exclusões de lint ou aumento de timeout. Chrome ainda depende da aprovação do lint atual.

- [ ] **CC-CONFIGURATION-REVIEW-NATIVE-20261215:** A QA 49432716159 comprovou 160/160 Rails e 258/258 Vue, zero falhas/pendências/erros externos. Oito apontamentos restantes de lint foram corrigidos preservando a mesma seleção de erro por cenário, todas as expectativas executadas e o texto seguro da comparação. O aceite Chrome continua pendente e o produto completo não está liberado.

- [ ] **CC-CONFIGURATION-REVIEW-QA-20261215:** A QA privada 49430266985 executou 160 Rails (158 aprovados, duas expectativas de revogação a corrigir) e 258 Vue (257 aprovados, uma fixture sem store). As três corridas PostgreSQL passaram. O contexto selado passa a ficar obsoleto quando o vínculo configurado muda; a expectativa agora exige exatamente CONTEXT_STALE nessa situação, mantendo a rejeição por permissão no cenário sem alteração de dependências e a ausência de votos/efeitos. A fixture de confirmação agora usa store e auditoria sintéticos válidos e exige a comparação antes/depois e sua retirada após troca da prova. Correções de lint preservam as regras e todos os testes; nova validação ainda pendente.

- [ ] **CC-NATIVE-TICKET-RELOAD-20261215:** A CI 49428195649 capturou o detalhe nativo carregado após a asserção visual de cinco segundos. Acrescentada espera do GET do chamado no mesmo navegador/conta e validação de ID/título antes da asserção preservada. Sem aumento de timeout ou retries. A revisão conjunta mantém diferenças entre limites de navegação, consulta e renderização. Próxima QA agrupada inclui esse fluxo e a preparação nativa da revisão de configurações.

- [ ] **CC-CONFIGURATION-REVIEW-20261214:** Implementação candidata da solicitação local com comparação antes/depois, justificativa e impacto das referências configuradas (D1-P0176-C01 e D2-P0313-C03). Reutiliza auditoria, origem e Central nativas, sem novo modelo ou permissão; não publica no PABX nem afirma impacto operacional externo. Revisão explícita exigida apenas para novas solicitações; pedidos e snapshots históricos preservados. Inclui proteção de troca de conta/perfil, idempotência e regressões PostgreSQL concorrentes. Código preparado; lint, testes nativos, Vue e Chrome ainda não aprovados.

- [ ] **CC-CHROME-INITIAL-STATUS-20261214:** Corrigido o matcher da lista para o valor nativo `status=all`; regressão lê independentemente os quatro parâmetros reais do editor. Preservadas as 36 identidades, asserções de segurança, 20 linhas e limites de execução. CI 49421632604 ainda não aprovou o Chrome; nova validação agrupada pendente.

- [ ] **CC-NICO-DOWNLOAD-FAILURE-20261210:** Corrigido o estado nativo de falhas SafeFetch dentro do lock por chamada, preservando os seis códigos públicos e sem requisição externa nos testes. Seis regressões preparadas; processador 17 casos e gate complementar 131. CI nativa e aceite ainda pendentes. [Causa e limites](docs/jrc_contact_center/nico_download_failure_candidate_20261210.json).

- [ ] **CC-TIMED-TRANSCRIPT-BROWSER-20261207:** Ampliada a preparação da figura 20 com uma fonte temporal sintética separada e áudio de 90 segundos para conferir o salto real a 01:25, vinculado ao checksum. Preservadas as fontes sem tempos e os 308 casos existentes. Lógica de produção inalterada; novo aceite nativo e Chrome pendente. Gráfico de emoções por trecho e homologação externa do Nico permanecem separados. [Critérios e limites](docs/jrc_contact_center/timed_transcript_browser_candidate_20261207.json).

- [ ] **CC-SELECTED-RECORDING-ARCHIVE-20261207:** Seleção por página e ZIP privado com revisão explícita, reautorização de todas as gravações, recibos nativos e bloqueio de entrega parcial. Preparados 22 HTTP, 2 corridas PostgreSQL, 1 rejeição SQL real e 23 Vue; os 308 Chrome existentes serão ampliados em quatro modos. Lint frontend e 65 guardas leves aprovados; Rails/Vue/Chrome do novo SHA ainda pendentes. [Escopo, requisitos e limites](docs/jrc_contact_center/recording_archive_candidate_20261207.json).

- [ ] **CC-ONLY-LOGIN-20261207:** Aplicado o destino padrão do Call Center para o perfil que já possui `jrc_contact_center_view`, sem conceder acesso a Conversas ou alterar prioridades existentes. Seis regressões Vue preparadas; gates passam a exigir 2.782 casos/211 arquivos e mantêm 308 Chrome. A CI e os oito cenários da aplicação completa devem aprovar o novo SHA antes da liberação da imagem. [Candidata e limites](docs/jrc_contact_center/cc_only_login_candidate_20261207.json).

- [ ] **CC-TEAM-SAVE-FEEDBACK-20261204:** A CI `47401225865` confirmou dois status simultâneos durante a recarga nativa dos participantes. A confirmação de salvamento passa a aparecer somente ao terminar o processamento. O caso Vue existente agora mantém a consulta pendente para conferir exclusividade dos status; o Chrome conserva a asserção estrita e acrescenta a contagem antes da recarga da página. Sem alterações de permissões, APIs ou contadores: próxima CI exige 2.776 Vue e 308 Chrome. [Causa e evidências](docs/jrc_contact_center/team_roster_summary_reload_candidate_20261204.json).

- [ ] **CC-REPORTS-DECIMAL-20261204:** Corrigida a apresentação do TMA decimal serializado como string pelo Rails, causa confirmada na CI `47385184571`. Preservados ausência de medição, zero real e contrato JSON dos demais módulos. Vue cobre números e strings; Chrome exige o contrato HTTP real e o valor renderizado. Nova CI deve manter 308 Chrome e ampliar Vue para 2.776/211 arquivos; [histórico e candidata](docs/jrc_contact_center/native_reports_observations_candidate_20261204.json).

- [ ] **CC-TEAM-ROSTER-SUMMARY-20261204:** Corrigida a recarga da contagem nativa depois de salvar participantes, preservando validações, revisão de retirada e contexto da lista. Regressão Vue e asserção Chrome reforçam a consulta antes de recarregar a página, sem alterar os 308 cenários ou as permissões. Aguarda CI no próximo checkpoint; [candidata](docs/jrc_contact_center/team_roster_summary_reload_candidate_20261204.json).

- [ ] **CALL-CENTER-PART1-COMPLETION-20261130:** Recuperados os seis commits do pacote até `56ec6323`. Implementadas associação explícita de equipes/filas, composição dos popups, matriz de direitos nativos, compartilhamento interno auditado, histórico consolidado e sincronização da transcrição condicionada a tempos reais e digest do áudio. Regressão ampla de 2.690 testes e 381 verificações suplementares de navegador registradas no [relatório](docs/jrc_contact_center/control_desk_completion_candidate_20261130.md); execução Rails/RuboCop, CI do SHA final, integrações PABX e implantação continuam pendentes. Os 63 caminhos reservados de notificações permanecem preservados; faltam os arquivos originais externos ao pacote.

- [ ] **CALL-CENTER-RECORDING-TOTALS-20261127:** Quantidade e duração conhecidas do período filtrado, antes da paginação, com ausências distintas de zero e os escopos nativos preservados. Quatro novos casos Rails e seis Vue preparados; os quatro cenários Chrome de gravações serão ampliados. Candidata sem aceite: docs/jrc_contact_center/recording_period_totals_candidate_20261127.json.

- [ ] **CALL-CENTER-NATIVE-TASK-FLOW-20261127:** Nova ação pela gravação com tarefa/editor nativos, persistência, autorização atual, recibo e estado de origem. Correção do isolamento das fixtures commitadas agrupada na mesma CI. Código preparado; requer testes nativos e Chrome, sem alegar aceite integral da figura 22 ou Parte 1. [Candidata](docs/jrc_contact_center/manual_recording_task_candidate_20261127.json).

- [ ] **CALL-CENTER-NATIVE-PANELS-20261126:** Cinco abas nativas, consulta dos recibos do atendimento e cancelamento de pausas/revisão em validação agrupada. A falha de observação de mídia de `a815499d` permanece registrada; requer todos os gates e 288 cenários Chrome no novo SHA. Sem publicação ou homologação externa. Evidência/candidata: `docs/jrc_contact_center/recording_actions_and_pause_candidate_20261126.json`.

- [ ] **CALL-CENTER-REVIEW-0-2-20261116:** Revisão funcional dos quinze cards e popups nativos, com matriz das 23 figuras em `docs/jrc_contact_center/stages_0_2_review_20261116.json`. Base 1834971c preservada. Incremento 6f9e06ae aprovado na CI 43952085591: 415 Rails, 178 Vue e 52 Chrome, build/probe aprovados. Validado: recarga transacional do perfil antes do GrantGuard, auditoria de capacidades CC e criação/revisão/negação do popup. Validada na CI 43956197984 / d648747d: autorização corporativa da escrita direta em perfis globais CC, 420 Rails, 178 Vue e 52 Chrome. Backend de elegibilidade aprovado no SHA 395cdfb2: 424 Rails e 178 Vue. CI 43962051059 ficou em 49/52 Chrome por corrida do filtro após salvar; correção da ordem do evento e dois testes Vue adicionais em revisão, mantendo 52/52 como gate obrigatório. Próximo checkpoint exige 52 Chrome, preservando os 44 existentes. Herança de equipe, revisão otimista e demais lacunas 0–2 continuam abertas em docs/adr/20261116-call-center-role-update-and-gaps.md.

- [ ] **CALL-CENTER-0-2-20261116:** Implementação isolada e correção dos gates, sem operações reais do PABX. Checkpoints e resultados em `docs/jrc_contact_center/lint_correction_checkpoint_20261116.json`; homologação operacional e contratos externos continuam separados dos testes sintéticos.

Publicação encerrada; as pendências operacionais continuam em A fazer. Consulte os recibos e limites em CONTINUE-AQUI.md.

Nenhuma execução funcional é iniciada por este bootstrap. As frentes já em andamento permanecem nos planos/checkpoints existentes.

## A fazer (To Do)

- [ ] **WHATSAPP-OPS-20261115:** Reconciliar autoridade legada por conversa,acesso ao storage e escopo dos grupos antes de novos testes físicos/replay. Não modificar permissões ou eliminar registros por suposição.

- [ ] **DOC-01:** Revisar os termos de [glossary.md](docs/domain/glossary.md) com o responsável pelo domínio.
- [ ] **DOC-02:** Conferir [system-overview.md](docs/architecture/system-overview.md) e as versões com o ambiente efetivo quando houver acesso autorizado.
- [ ] **OPS-01:** Reconciliar conversas por caixa e a política de acesso Minhas/compartilhadas/exclusivas.
- [ ] **OPS-02:** Manter homologação de voz, histórico e mídias distinta de teste sintético e de publicação.

## Concluído (Done)

- A barra de voz posiciona “Nenhuma ligação ativa” ao lado do Teclado, no lado direito. A saída `Latência SIP` no console do navegador mede a validação do pós-atendimento, a preparação do INVITE e as respostas do PABX. O SIP.js enviou o INVITE após 8,04 s em laboratório, com transporte em memória e coleta ICE simulada sem conclusão. A validação local passou em 191 testes Vue e SIP, com 24 cenários no Chrome em seis larguras. A origem da demora entre ramais em produção depende de uma medição real.

- Na lista de Contatos, o nome e a ação de perfil abrem a janela com opções, edição e confirmação de exclusão para administradores. O relatório de Agentes ordena as métricas pelo valor numérico e mantém registros sem medição ao final. O discador usa os controles da sessão SIP local durante a ligação. Validação local com 144 testes Vue e 24 cenários Voz V4 no Chrome, com chamadas simuladas. A ordenação, a edição e a exclusão com confirmação também foram validadas no Chrome com dados fictícios.

- Contatos exibe os atalhos de conversa no WhatsApp, ligação pelo softphone, perfil e exclusão individual. A confirmação de exclusão usa a permissão nativa da conta. A barra superior usa o discador e os controles da sessão SIP, com espera e transferência conforme o provedor.

- O HTML do relatório gerencial usa a capa JRC de Operações & Relacionamento, com a origem da exportação e a data da extração, cartões coloridos e grades responsivas. A média de SLA aceita segundos decimais serializados como texto e considera relógios concluídos. Validação offline em Chrome e Edge entre 320 e 1.907 px, com filtros, CSV, temas e média de resolução.

- Relatório gerencial do Service Desk inicia com os chamados nativos do JRC e abertura original a partir de 2026. O HTML exportado mostra a média com eventos reais de fechamento e ordena os chamados pendentes pela idade crescente na data da extração.

- Manual de Cultura com visual azul-claro, arte do Grupo JRC e leitura paginada do PDF protegido. Em Projetos e Tarefas, o upload preserva a gravação do Active Storage após o commit. A visualização e o download verificam o acesso ao projeto e mostram uma mensagem quando o objeto está ausente. Os arquivos já ausentes no projeto 181 exigem os originais ou uma cópia.

- Indicadores, gráficos e exportações gerenciais do Service Desk, com recorte pela abertura original a partir de 2026. Passaram 55 exemplos Rails e 25 testes Vue. O Chrome validou o fluxo autenticado, os quatro downloads e o painel móvel em tema escuro. Chrome e Edge abriram o HTML offline com filtros. [Decisão](docs/adr/0013-indicadores-e-exportacoes-gerenciais-service-desk.md).

- Relatório gerencial do Service Desk com permissões, filtros combináveis e separação de chamados nativos, importados e de origem não classificada. Escopo inicial pela abertura original a partir de 2026. Validação local com 34 exemplos Rails e 13 testes Vue, incluindo regressões dos relatórios existentes. [Decisão](docs/adr/0012-relatorios-gerenciais-service-desk.md).

- Manual de Cultura JRC: versões e público, ciência e histórico, gestão e importação protegida implementados em branch isolada. Homologação externa e publicação permanecem como etapas separadas. [Roteiro](docs/jrc_consolidation/manual-de-cultura-homologacao-20261123.md).
- Manual de Cultura JRC em contas sem unidades vinculadas: habilitação por conta, sessão compartilhada e planilha protegida, validadas em ambiente local. [Decisão](docs/adr/0011-manual-de-cultura-escopo-da-conta.md).
- Manuais e cultura: catálogo pesquisável, pendências individuais e publicação direta com arquivos protegidos ou texto pelo pop-up Adicionar novo documento. A ciência continua obrigatória por versão no público habilitado. [Decisão](docs/adr/0010-manual-de-cultura-ciencia.md).

- [x] **QUICK-REPLIES-RELEASE-20261115:** Produto `5c3fb7f` corrigido, testado e implantado no Grupo JRC: CI 49/49, 404 Rails/504 Vue dirigidos, 13 Chrome e dois E2Es privados; API e Rails/Sidekiq conferidos. Aceite operacional WhatsApp/storage é parcial e a validação física foi adiada pelo usuário. Evidências: `docs/jrc_consolidation/quick_replies_whatsapp_release_20261115.md`.
- [x] **RELEASE-20261114:** Base produtiva `55da80eb` preservada e consolidada na release `5c3fb7f`; imagem, versão, migrations e saúde verificadas em 15/11. Homologação física continua separada.
- [x] **GATES-20261114:** Matriz nativa `43770789984` terminou com 49/49 jobs aprovados, incluindo os gates e o upgrade populado. Nenhuma migration do produto foi modificada neste incremento.
- [x] **REMOVER-FILTRO-SEGMENTO-20261116:** Painel retirado das oito superfícies; imagem do produto `c8efa1d68e1b5706e47cd022fa8e31df1e156e6c` publicada e verificada por digest. CI `43941168985`: três jobs aprovados, 2.752 testes Vue e 168 Rails aprovados, smokes antes/depois da publicação. Implantação não realizada. Referência e limites: [ADR](docs/adr/20261116-remocao-filtro-segmento.md).

- [x] **BOOTSTRAP-01:** Identidade, stack, natureza Brownfield e fontes locais registradas.
- [x] **BOOTSTRAP-02:** Estrutura INIT, domínio, arquitetura e ADR organizados sem apagar conteúdo anterior.

## Como manter

- **CI-LIVE-20261117:** Isolar a concorrência LIVE do glob Flow/QR e executar os quatro casos no banco descartável exigido pela proteção, mantendo suites genéricas e routing. Critério de aceite: workflow Flow/QR do SHA final com zero falhas/pendências e contagem mínima preservada. Evidência inicial e limites: [registro](docs/jrc_consolidation/ci-live-runner-20261117.md); resultado remoto nos checks do commit. Alteração exclusiva de CI, sem nova imagem funcional.

Uma tarefa deve registrar problema, escopo, critério de aceite, evidência/arquivo e limite. Só mover para Concluído com a prova correspondente; não converter publicação de imagem em aceite operacional.


## Respostas rápidas e catálogo de aprovações — 2026-11-15 [WIP]

- Melhorar o atendimento nativo: acesso junto à assinatura, prévia contextual, um anexo e envio explicitamente confirmado, com intenção persistida para retry sem duplicação.
- Traduzir a Central em pt_BR e abrir configurações/edição em Dialog nativo; importar somente rascunhos inativos autorizados, com dry-run, escopo, diff, revisão de identidades e auditoria.
- Base funcional publicada preservada: `55da80eb1254aee54ee0f1fb5c42f2be46a98737`; main e ambientes existentes não são alterados.
- Evidências e limitações: `docs/adr/20261115-respostas-rapidas-catalogo-aprovacoes.md`. CI dirigida e homologação Chrome devem ser provadas sobre o SHA final. Sem publicação de imagem ou deploy nesta tarefa.

## CALL-CENTER-PART1-20261117 [WIP]

Continuidade da Parte 1 autorizada em 17/11, preservando fc0bf6ce e o workspace b77ffe55 com três arquivos pendentes intactos. Primeiro incremento: revisão esperada no editor nativo de perfis, contrato aditivo sem migration e sem concessões implícitas; decisão e testes em docs/adr/20261117-call-center-role-revision.md. Os sete Rails, cinco Vue e quatro Chrome adicionais ainda exigem execução no novo SHA. Preservar 52 Chrome e exigir 56 no gate. A main observada em 89779191 não foi integrada. Herança, elegibilidade, auditoria por unidade e etapas 3–8 permanecem abertas; nenhuma homologação externa, imagem, merge ou deploy nesta tarefa.

CI 44078910273/e217b41a preservada: 428 Rails, uma falha de preparação/escopo do contador de auditoria, Ruby sem novas infrações. Correção limitada ao novo spec: autenticação preparada antes do contador e contagem por perfil auditado. Produto não alterado. Artefato e hash registrados no ADR; Vue e 56 Chrome ainda não comprovados para este incremento.

- [x] **CC-ROLE-REVISION-20261117:** 80632726, CI 44080303193: 431 Rails, 185 Vue e 56 Chrome aprovados, com 52 capturas verificadas.
- [ ] **CC-CONFIG-AUDIT-20261117:** trilha transacional em armazenamento nativo, consulta/detalhe/exportação com escopos atuais e históricos, proteção da consulta genérica e revalidação de vínculos sob locks. Backend e 30 exemplos novos + dois de concorrência aguardam CI; frontend dedicado e homologação ampliada são o próximo incremento. Sem migration, grant, produção ou PABX real.

- WIP auditoria F14: backend 67a85761 com 467 Rails e 185 Vue aprovados; lint falhou com 15 infrações novas. Incremento corrige-as e prepara interface/detalhes/histórico/exportação e oito novos cenários Chrome reais. Homologação no novo SHA ainda pendente.

- Auditoria: corrigido filtro numérico identificado pelo Vue; espera do SHA-256 e fixture de leitor ajustadas. Próximo SHA exige 196 Vue e 64 Chrome, sem reaproveitar homologação inexistente.

- Auditoria administrativa: 196 Vue no b726ef8d; corrigidas sete infrações ESLint e uma Ruby, sem exclusões. Aguardando nova CI e 64 cenários Chrome reais.

- Corrigido o fechamento do popup de auditoria: footer explícito no chamador, sem alterar Dialog compartilhado. Nova regressão Vue; Chrome continua exigindo 64/64.

- Auditoria funcional 1877e145: 467 Rails, 197 Vue, 64 Chrome; 64 hashes de capturas verificados. Contraste de valores no popup escuro identificado e corrigido no próximo incremento, ainda sem aceite visual final.
- WIP revisão esperada em unidades/filas/vínculos: 26 exemplos Rails, 12 Vue e quatro Chrome preparados, sem migrations/grants. Gate do novo SHA exige 493 Rails/209 Vue/68 Chrome esperados. Herança/elegibilidade e etapas 3–8 permanecem abertas.

- Revisão de cadastros: corrigida preparação de microssegundos; cenário de conta passa a provar rejeição/rollback pelas FKs nativas já existentes, sem introduzir purga. 487 exemplos no primeiro gate com duas falhas de preparação/assunção; nova validação pendente.

- cfcae689: 493 Rails e 209 Vue aprovados. Removida somente linha em branco extra apontada pelo lint. Nova CI deve concluir build/68 Chrome e conferir contraste; etapas continuam abertas.

- Checkpoint 3c5054ac validado: 493 Rails, 209 Vue, 68 Chrome, 72 capturas/hash e contraste corrigido. Sem conclusão integral das etapas.
- Novo incremento: preservar custom_role_id omitido no PATCH nativo de agentes; seis cenários API e duas suítes nativas de agentes adicionados à CI. Explicit clear/fallback, herança e elegibilidade continuam pendentes.

- [ ] **CALL-CENTER-ROLE-FALLBACK-20261117:** Proteger retirada explícita/exclusão de perfil e promoção/criação nativa pela alçada efetiva. ADR em docs/adr/20261117-call-center-native-role-fallback.md; novos cenários preparados, validação nativa do próximo SHA pendente. Base a3355707 aprovada: 525 Rails, 209 Vue, 68 Chrome, 72 capturas verificadas. Herança/elegibilidade continuam abertas.

- [x] **CALL-CENTER-ROLE-FALLBACK-20261117:** Checkpoint 30fbf0b1, CI 44140644967: 546 Rails (540 + 6 concorrência), 209 Vue, 68 Chrome, zero falhas/pendências e 72 hashes de capturas conferidos. Preservado o sucesso parcial nativo de convites.
- [ ] **CALL-CENTER-ACCESS-INHERITANCE-20261117:** Configuração CC ligada a AccountUser/Team, novos usuários pendentes, união de fontes e bloqueios individuais prioritários. Backend/API, constraints e testes preparados; execução do novo SHA e interface ainda pendentes. Migration aditiva 20261117190000, sem alteração de migrations/SQLs históricos.

- [ ] **CALL-CENTER-ACCESS-UI-20261117:** Backend 548f66ac aprovou 590 Rails e 209 Vue; gate final bloqueado por duas infrações de lint, corrigidas sem supressão. Popup nativo de usuários/equipes com origens, revisão, filtros e paginação implementado; onze cenários Vue e doze Chrome adicionais preparados (80 totais). Validação do novo SHA pendente.

- [ ] **CALL-CENTER-FINAL-WRITE-AUTH-20261117:** Recarregar ator e escopo ao concluir a espera por locks de unidade/fila; duas novas provas HTTP reais de revogação, oito cenários concorrentes esperados. CI do próximo SHA obrigatória. A interface 8498ebf5 aprovou 590 Rails e 220 Vue, com lint Ruby limpo; ajustes de formatação frontend verificados por equivalência canônica, sem alterar conteúdo. Chrome 80 ainda pendente.

- [ ] **CALL-CENTER-DEPENDENCY-GRANTS-20261117:** Comparar chaves concedidas e efeitos por destinatário ao trocar perfil, editar equipe ou incluir membro. Seis regressões preparadas para capacidades latentes sem Visualizar. Sem novas capacidades. Base 8850187c: 592 Rails, 220 Vue e lint Ruby limpo; frontend e Chrome exigem nova execução após correção dos quatro diagnósticos.

- [ ] **CALL-CENTER-QUEUE-ELIGIBILITY-20261117:** Vínculo de fila exige elegibilidade explícita no servidor, sem confundir presença com autorização. Revogação entre abertura e salvamento conserva rascunho; desativação permanece permitida. Seis API, um Vue e quatro Chrome preparados (84 totais), validação do próximo SHA pendente. Dump migrado não substituiu schema histórico com divergências de outros módulos.

- [ ] **CALL-CENTER-GLOBAL-ACW-SCOPE-20261117:** Revalidar autorização dentro do lock da conta e impedir que escopo de unidade escreva política global. Três novos API, dois HTTP concorrentes com espera PostgreSQL comprovada, um Vue e extensão dos quatro cenários Chrome corporativos preparados. Sem valores de negócio novos; aguardam o próximo SHA.

- 48c2a9a4 / CI 44159560428: 598 Rails, 220 Vue, frontend e Ruby aprovados. Chrome: 68 anteriores aprovados e 12 novos com timeout por controles fora do viewport. Causa confirmada no relatório e capturas; contained aplicado no chamador, sem modificar Dialog compartilhado. Próximo SHA exige 84 Chrome completos.

- f8e603ae / CI 44166469596 bloqueou antes dos testes por CRLF nas cópias temporárias enviadas pela API Git. Correção restrita a LF; auxiliar externo passa a recusar CR antes do upload. Nenhum gate suprimido. Novo SHA deve executar todas as validações previstas.

- 7b9c7ff7 / CI 44167331338: 609 Rails (599 + 10 concorrentes), 222 Vue e migrations aprovados, zero falhas/pendências/erros externos. Quatro apontamentos de lint corrigidos: dois ternários, complexidade da validação de vínculo e Rails/exclude?. Chrome não executado nesse SHA; próximo gate continua exigindo 84 cenários.

- [ ] **CALL-CENTER-NATIVE-PABX-NAV-20261117:** Reusar ramal_settings / SipSettingsPage / PabxSettingsPanel com capability derivada do Super Admin administrativo. Dois API e dois Vue Router preparados, sem endpoints novos ou chamadas ao provedor. Conexão/CDR não equivale a publicação de filas/URA; homologação externa permanece pendente.

- 63a06c07 / CI 44169070593: 609 Rails, 222 Vue, migrations e ambos os lints aprovados. Chrome 80/84: os 12 casos de herança/usuário/conflito agora passaram. Quatro casos novos pararam em option disabled dentro de label. Playwright 1.59.1 segue label.control; corrigida associação acessível for/id, preservando toBeDisabled e todas as provas posteriores. Não reduzir a cobertura; próxima CI obrigatória.

- 7211bf19 / CI 44172675890: 611 Rails (601 + 10 concorrentes), 224 Vue, migrations e lint aprovados. Chrome 80/84; corrigida associação acessível da Fila sem alterar asserções. Oito novos casos preparados para navegação SIP/PABX nativa e negação por rota forçada, com perfil real e ator SuperAdmin exclusivamente sintético. Próximo gate exige 92 cenários; nenhuma operação externa.

- [ ] **CALL-CENTER-RECIPIENT-SCOPE-20261117:** Revalidar cobertura corporativa do destinatário ao gravar vínculo de fila, sem transferir GROUP do ator. Oito API, um HTTP concorrente com espera de lock, um Vue e extensão dos quatro Chrome preparados. Sem novas migrations, concessões reais ou operações externas; execução do próximo SHA pendente.

- [x] **CALL-CENTER-DD8ECE07-VALIDATION:** CI 44177839950 aprovada: 611 Rails, 224 Vue, 92 Chrome, zero falhas/pendências/erros e 100 hashes de capturas conferidos. Navegação SIP/PABX nativa e negação por rota forçada comprovadas sem escritas ou chamadas ao provedor. Cobertura corporativa do destinatário é incremento posterior ainda não validado. As 23 figuras permanecem parcialmente atendidas, com lacunas expressas.

- [ ] **CALL-CENTER-PERMISSION-ORIGINS-20261117:** Identificar perfil/equipes reais por capacidade herdada no detalhe autorizado e popup, sem alterar listagem, grants ou elegibilidade. Três Rails, um Vue e extensão dos quatro Chrome preparados; evidência nativa do próximo SHA obrigatória.

- f21f65ba / CI 44181012669: 620 Rails (609 + 11 concorrentes), 225 Vue, zero falhas/pendências/erros. Única infração nova: alinhamento de parâmetros no spec de cobertura, corrigido sem alterar asserções. Chrome bloqueado pelo lint nesse SHA; nova validação obrigatória inclui origens nominais preparadas.

- [ ] **CALL-CENTER-OPERATOR-FRESH-AUTH-20261117:** Revalidar estado local dentro dos locks de conta/vínculo; impedir que confirmação do PABX substitua elegibilidade/autorização atual. Cinco serviços e três HTTP concorrentes preparados; preservar idempotência, ACW e eventos de origem. Sem novo comando PABX. Nova CI obrigatória, sem atribuir evidência antiga ao incremento.

- 81c91a4c / CI 44182927869: 623 Rails (612 + 11 concorrentes), 226 Vue, zero falhas/pendências/erros. Uma complexidade ABC 27,75/26 na resposta de permissões foi corrigida extraindo a parte específica do usuário, sem mudar o contrato. Chrome não executado nesse SHA; novo gate inclui a proteção da disponibilidade preparada.

- 0fd871ce / CI 44185417916: 631 Rails (617 + 14 concorrentes), 226 Vue e migrations aprovados, zero falhas/pendências/erros. Corrigido um alinhamento na nova chamada do helper de corrida; nenhuma alteração funcional ou de asserção. Próximo SHA precisa concluir lint/build e os 92 Chrome, incluindo as novas provas de origem e cobertura corporativa.

- 042a0fd5 / CI 44187779842: 631 Rails, 226 Vue, migrations, lints e build aprovados. Seed do Chrome falhou aleatoriamente por senha sem dígito; diagnóstico/stack preservados por hash. Helper exclusivamente sintético garante classes obrigatórias sem reduzir entropia; uma regressão usa a validação real de User e reproduz a rejeição antiga. Nova CI obrigatória, sem enfraquecer senha, fixture ou cenários.

- a7c89170 / CI 44190646298: 632 Rails e 226 Vue aprovados, incluindo reprodução da senha inválida e correção pelo validador real. Alinhado o namespace do auxiliar ao domínio e caminho do spec, sem supressão. Auditoria identificou consumidor pendente: JSON autenticado/menu/rotas ainda não refletem fontes efetivas CC; tratar antes do próximo refinamento PABX.

- [x] **CC-AUTH-PROFILE-20261117:** Normalização somente das capacidades CC no perfil autenticado e navegação com a política efetiva, preservando as demais permissões. Nove casos HTTP, sete Vue e quatro Chrome adicionais preparados; validação do próximo SHA pendente. Base 7011dac7 aprovada: 632 Rails, 226 Vue, 92 Chrome e 108 capturas verificadas (CI 44194721033). ADR em docs/adr/20261117-call-center-authenticated-permissions.md.

- [x] **CC-NATIVE-PABX-TABS-20261117:** Reuso do formulário técnico existente em três abas, teclado, rascunho preservado, descarte explícito e bloqueio de gravação após falha no GET inicial. Fronteira por conta/usuário/perfil na rota nativa; entrada por autoridade CC efetiva preserva SuperAdmin/403 no backend. Onze testes Vue e quatro Chrome ampliados preparados; validação do próximo SHA pendente. Não implementa codec/URA/publicação/ACK do fornecedor.
- [x] **CC-OBSERVED-SUPERVISOR-20261117:** Cabeçalho nativo usa somente contagens locais do snapshot autorizado; remove atores/percentuais ilustrativos desse fluxo, distingue zero de leitura ausente e descarta dados em erro/troca de conta. Seis Vue e quatro Chrome ampliados preparados. Catálogo demonstrativo dos outros chamadores preservado. SLA/taxa oficial não inventados; validação do próximo SHA pendente.

Aceite incremental **cf040419 / CI 44203813534**: 641 Rails, 250 Vue, 96 Chrome, zero falhas/pendências/erros externos aos exemplos; lint, migrations, schema reload, assets e bootstrap aprovados. 120 capturas verificadas por SHA-256. Atualiza os estados preparados acima, sem declarar conclusão das 23 figuras ou homologação PABX.

- [ ] **CC-LOCAL-IVR-DRAFTS-20261117:** Núcleo local de esquema/grafo/simulação DTMF preparado, com reautorização por uso e referências nativas. Testes Rails ainda pendentes; persistência, revisões imutáveis, API e editor ainda não implementados. Proposta em docs/adr/20261117-call-center-local-ivr-drafts.md; nenhuma publicação PABX ou formato de fornecedor presumido.


- [x] **CC-LOCAL-IVR-ENGINE-20261117:** 7ab118ba / CI 44214303140: 686 Rails (45 do núcleo local), 250 Vue e 96 Chrome aprovados; 120 capturas verificadas por SHA-256. Grafo e simulação locais não publicam no PABX e ainda não constituem editor disponível ao usuário.
- [ ] **CC-LOCAL-IVR-LEDGER-20261117:** Preparados identidade/revisões imutáveis, migration aditiva exata, escopo histórico/atual e escrita transacional com revisão/UUID/auditoria nativa. Novos testes reais de SQL, ciclo de conta, upgrade e recarga ainda dependem da CI do próximo SHA. Sem API/editor novos; concorrência HTTP, paginação e homologação da URA permanecem pendentes. Nenhuma migration executada localmente ou em produção.

- Persistência 207bc523 / CI 44216984172 bloqueada: 14/15 exemplos no schema recarregado; preservada a rejeição nativa de exclusão de Account antes de Unit. Teste separado de ordem atômica, correções de lint sem supressão e migration atual somente formatada com SQL normalizado idêntico. Novo hash exato 67424d81…; revalidação obrigatória. API/editor ainda em preparação isolada, sem aceite.

- Persistência 868ecad5: 16/16 no schema recarregado; 729/730 principais. Corrigido somente matcher da mensagem decorada por Rails e quatro diagnósticos de lint; validação do autor extraída preservando SQL montado, novo hash exato eaeb4147658fd8e5c9bf25272c34bf5ed3113cf603856854906620f128d92e91. Próxima CI obrigatória.


- [x] **CC-LOCAL-IVR-LEDGER-VALIDATED-20261118:** 6a8b9c72 / CI 44220513593: 744 Rails únicos (730 + 14), 16 reexecuções do ledger após schema reload, 250 Vue, 96 Chrome e 120 capturas/hash. Migrations, lints, assets e bootstrap aprovados; artefato 14390294705 / 90e947cc7bdfa34bf80e08460f1ad1508cd10c22f838481394e95554794d79d6.
- [ ] **CC-LOCAL-IVR-API-EDITOR-20261118:** API/editor/importação/exportação/histórico/simulação preparados, reutilizando escopos e auditoria nativos. Três corridas HTTP reais e 12 Chrome adicionais preparados; gate exigirá 108/108 preservando os 96 anteriores. Execução nativa do próximo SHA pendente. Sem publicação PABX, Docker, produção ou concessões reais. Figuras/etapas permanecem abertas onde faltam critérios.

- API/editor 804413ec / CI 44230570088: 779 Rails únicos, 16 reexecuções do ledger, 290 Vue e frontend lint aprovados. Lint Ruby apontou 29 infrações; correções mínimas preparadas sem supressões e com criação validada em exemplo próprio. 108 Chrome continuam pendentes; próximo SHA exige nova validação integral do workflow setorial.

- [ ] **CC-SUPERVISOR-OBSERVATION-20261118:** Serialização de polling, descarte de unidades após erro e fronteira de ator/perfil preparados; quatro Vue e quatro novos Chrome nativos, em contas sintéticas exclusivas. Gate exigirá 112 cenários sem remover os 108. Validação do novo SHA pendente; ADR registrado.

- Chrome 4d06013f / CI 44233151968: 780 Rails únicos, 16 reexecuções, 290 Vue, lints/assets/bootstrap aprovados; 100/108 Chrome. Corrigidos labels DTMF/destinos e histórico substituído por replace; três Vue de regressão preparados. Mapa/importação/restauração e supervisor ampliam o próximo gate para 112 Chrome e 300 Vue esperados, ainda não aprovados.

- 31d57172 / CI 44236825274: 780 Rails únicos, 16 reexecuções e 300 Vue aprovados; três infrações Ruby remanescentes corrigidas sem supressão. Novo gate deve validar 112 Chrome, também descartando simulação quando o DTMF muda.

- 71841f76 / CI 44239525292: 780 Rails únicos, 16 reexecuções, 300 Vue e ambos os lints aprovados; Chrome 100/112. Corrigir observação da origem 5386/proxy5387 e esperar a transição CSS nativa de 250 ms, preservando critérios e registrando metadados sem conteúdo. Correção corporativa por equipe segue separada e não deve entrar neste checkpoint de QA.

- [ ] **CC-CURRENT-TEAM-CORPORATE-SOURCES-20261118:** Consulta compartilhada revalida membership e TeamScope nativos; fontes diretas preservadas. Reinclusão com fonte corporativa ativa exige GROUP administrativo, sem grants automáticos; remoções/no-op preservados. Escopos e memberships serializados no lock da conta e reautorizados após espera. Trinta e dois exemplos Rails novos, regressões de CRM/Aprovações e extensão dos quatro Chrome corporativos preparados; execução do novo SHA pendente. ADR registrado. Sem migration ou configuração de usuários reais.

- [x] **CC-LOCAL-IVR-API-EDITOR-ACCEPTANCE-20261118:** 417bb868 / CI 44243460813: 780 Rails únicos, 16 reexecuções do ledger após schema reload, 300 Vue e 112 Chrome, zero falhas/pendências/ignorados/flaky/erros externos. 140 hashes de capturas verificados; quatro capturas do editor revisadas visualmente em 1440/390 px, claro/escuro. Artefato 14401817176 / 7c94a08d69d4da3c1eb243c365afaa68c6e4969df6fa1bb09e08bb14befb6167. Editor/mapa locais não são publicação no PABX nem conclusão das 23 figuras. A correção corporativa posterior ainda exige CI própria.

- 77be76ae / CI 44246410692: 820 Rails principais, sete falhas após os HTTP esperados; 16 do ledger no schema recarregado aprovados. Corrigidas consultas de associação em memória nos testes e onze infrações de lint sem exclusões. Concluídos também seletores atuais de Aprovações/Operadora/link da Central, checagem da empresa atual da unidade e reautorização das observações após locks. Próximo gate exige os 47 exemplos novos preparados desde 417bb868, regressões nativas e os mesmos 112 Chrome. Não atribuir aprovação do SHA anterior ao incremento.

- 6c728416 / CI 44250259196: 845 Rails principais, uma falha de preparo ao tentar substituir emissor imutável; 16 do ledger na recarga aprovados. Preservada a proibição nativa e corrigidos os dois caminhos de specs sem exclusões, duplicações ou perda de histórico. Os 47 exemplos novos continuam exigindo o próximo gate, inclusive as seis corridas novas ainda não executadas. A atividade recente da Central é WIP separado.

- 6ab822a0 / CI 44253568507: 845/845 Rails principais, lint sem novas infrações, 22/23 concorrentes e 16/16 na recarga. Uma escrita de fila não aguardou o mutex Account esperado; corrigida a transação externa em ConfigurationWrite (duas linhas), preservando locks de registro/pais, reautorização e revisão. Diagnóstico de timeout sem conteúdo acrescentado; novo gate obrigatório. Atividade recente permanece WIP separado.


- **CC-CURRENT-SOURCE-ACCOUNT-LOCK-20261118:** 03de3a8f / CI 44255888203: 845 principais, 23 concorrentes e 16 reexecuções do ledger aprovados, zero novas infrações Ruby. Revogação durante espera real em Account negou a gravação na fila. Suíte adicional corporativa: 82/84, sem pendências/erros externos. Preparadas dependência explícita Poppler e prova independente de cada FK de conta, sem alterar produto/migrations nem retirar asserções. Exigir 85 corporativos e todos os gates no próximo SHA. Artefato 14407681498, SHA-256 41e7e059d1b26c17685b05cebb0637efe03eca4e1c33b55ac8645d1212a084cf. Vue/112 Chrome ainda pendentes; atividade recente fora deste checkpoint de QA.


- [x] **CC-CURRENT-TEAM-SOURCES-ACCEPTANCE-20261118:** ac85d6eb / CI 44260446025 aprovada: 845 principais + 23 concorrentes + 85 corporativos = 953 Rails únicos, mais 16 reexecuções de recarga; 300 Vue, 112 Chrome e bootstrap real dos 15 cards. Migrations/SQL/lints/assets aprovados; zero falhas/pendências/skips/flaky/erros externos. 144 capturas verificadas por hash. Artefato 14410325587, SHA-256 05357d9e829154191bce2b8c335513f1512c4e2795767ab45acfcdb93c898ca0. Não é conclusão integral das figuras/equipes/PABX.
- [ ] **CC-RECENT-ACTIVITY-LOCAL-IVR-NAVIGATION-20261118:** Atividade recente real, detalhe/histórico nativos e fronteira completa de acesso reaproveitada do Cadastro Mestre; 15 Vue novos preparados, sem mocks tratados como homologação. Corrigida descoberta da URA local para configurar sem publicar, preservando publicador e todas as restrições de backend; 5 Rails preparados. Doze cenários Chrome existentes ampliados, mantendo os 112. Nenhum resultado novo alegado; validar novo SHA, temas, celular e capturas antes do aceite. Não há novo endpoint, migration, cadastro paralelo ou comando ao fornecedor.

- [ ] **CC-EMPTY-PAGINATION-20261118:** Revisão de quatro capturas reais de ac85d6eb (equipe retirada, desktop/celular/claro/escuro) confirmou dados removidos, mas encontrou o rótulo incoerente Página 1 de 0 na lista de URA e no seletor. Corrigir o estado vazio sem inventar páginas/resultados nem mudar a autorização. Tratar depois do incremento de atividade/navegação; os registros e APIs já permanecem protegidos.

- **CC-RECENT-ACTIVITY-QA-20261118:** 699f2c7b / CI 44266430730: 850 principais + 23 concorrentes + 85 corporativos = 958 Rails únicos, 16 reexecuções na recarga e 315 Vue aprovados; zero novas infrações Ruby. Chrome 108/112: quatro falhas idênticas de seletor amplo que passou a encontrar dois headers, sem falha de backend/atividade/URA nesses cenários. Seletor agora exige exatamente o header direto da Central, preservando a asserção de CSS. Estados vazios da URA/seletor não exibem página 1 de 0 nem conservam páginas após erro; dois Vue novos e quatro Chrome existentes ampliados. Exigir CI própria antes do aceite. Artefato 14412328122 / 8640861f913b9cbd774e5409a7ed46212e99e70fbf0ee28c258d6ee24fac6b90. Auditoria global ACW permanece incremento separado ainda não testado.

- [ ] **CC-ACW-NATIVE-CONFIGURATION-AUDIT-20261118:** Auditoria da política global no mesmo lock/transação Account, somente campos efetivos, false preservado, no-op sem duplicação e rollback se falhar. Reuso do escopo/lista/detalhe/histórico nativos, incluindo proteção do endpoint genérico para cobertura restrita. Dez Rails e quatro Vue novos preparados; cinco testes de valores isolados antigos preservados e execução explícita no runner. Quatro Chrome existentes ampliados, sem reduzir os 112. Lint sem novos avisos. Exigir novo SHA/CI; não atribuir aceite do checkpoint anterior nem declarar revisão otimista global/precedência/23 figuras concluídas.

- **CC-RECENT-ACTIVITY-COMPLETE-SELECTOR-20261118:** 2c6971b8 / CI 44272597974: 958 Rails únicos + 16 reexecuções, 317 Vue, migrations/lints/assets/bootstrap aprovados. Chrome 108/112: quatro leituras evaluate ainda usavam o seletor amplo, linha 711. Ambas foram corrigidas para o mesmo header direto, mantendo as três verificações de CSS e os temas. A primeira correção foi incompleta; não declarar aceite desse SHA. Artefato 14415097723 / e8f84090258dfe6aac95dc95661746a934a22ff3b557ea58c6b7d4f72c445e73. Exigir o próximo gate completo, junto ao incremento separado de auditoria ACW. A preparação do Cliente 360º não entra neste checkpoint.

- **CC-ACW-AUDIT-NATIVE-QA-20261118:** 5dfa484c / CI 44278344086: 860 principais + 23 concorrentes + 85 corporativos = 968 Rails únicos e 16 reexecuções na recarga aprovados, incluindo os dez cenários novos de auditoria ACW; compatibilidade isolada legada aprovada e 321 Vue aprovados. Cinco infrações somente de indentação no novo spec bloquearam Chrome. Corrigidas sem mudar asserções ou configurar exclusões. Artefato 14416927294 / 8ae636ff667c272a948006d88770cd8cf2bcd39c43ed40a8d9212362fade8fb5. Exigir gate final do próximo SHA. A integração do Cliente 360º permanece WIP separado e fora deste checkpoint de QA.

- [ ] **CC-LINKED-NATIVE-CUSTOMER-MASTER-20261118:** Entrada do Contato 360º nativo só para vínculo explícito autorizado por ContactDirectory, sem concessão por telefone ou por direitos CC. Popup/campos/APIs nativos, atualização/fechamento com leitura nova sem perder rascunho e invalidação por navegação. Chamada selecionada não duplica demonstração. Cinco Rails, dezesseis Vue e quatro Chrome novos preparados (116 obrigatórios, mantendo os 112). Fixture nativo com operador agent sem administrar/configurar, isolamento por empresa/unidade/conta, retirada de permissão e cores/capturas reais. Ainda sem execução/homologação deste incremento; figura 21 e correlação legada permanecem parciais.

- [x] **CC-ACW-RECENT-EMPTY-STATES-ACCEPTANCE-20261118:** 0519ee64 / CI 44284092413 integralmente aprovada: 968 Rails únicos, 16 reexecuções na recarga, cinco isolados legados, 321 Vue, 112 Chrome, zero falhas/pendências/skips/flaky/erros externos e nenhum novo apontamento de lint. Artefato 14421025672 / 4b752c36e8642c4b1725941ab378ff7fccae4247eba653b6172e15f14fc645c2. 160 capturas verificadas por hash, oito efetivamente revisadas nos quatro projetos. Atividade/detalhe/histórico nativos, navegação URA local, auditoria ACW e estados vazios aprovados incrementalmente; revisão global/precedência ACW e as 23 figuras continuam abertas. Cliente 360º é incremento posterior e exige CI própria.

- **CC-LINKED-MASTER-QA-20261118:** 39121ea2 / CI 44292035221: 865 principais + 23 concorrentes + 85 corporativos = 973 Rails únicos e 16 reexecuções do ledger aprovados. Vue 336/337: o teste do diálogo compartilhado exigia um atributo HTML do stub que não corresponde ao contrato de prop; corrigido para conferir contactId diretamente no componente nativo, mantendo identidade e navegação. Duas infrações Ruby no seed sintético: guardas passam à lista explícita all? preservando as seis condições, e expressão aritmética ganha parênteses. Nenhuma regra desativada. Artefato 14423108526 / 2b216cb7f937daed74ee1343d74cc8b88b17dbc0a9ab4029c65b6c90f925807d. Assets/Chrome não executados; exigir novo gate 337 Vue e 116 Chrome. Revisão ACW é WIP posterior, excluído deste checkpoint.

- [ ] **CC-GLOBAL-ACW-EXPECTED-REVISION-20261118:** Revisão por conta e estado efetivo dentro do lock Account, comparação nativa 409/428, no-store e dois clientes com rascunho/comparação/confirmação. Dez Rails, uma corrida PostgreSQL real e doze Vue preparados; quatro Chrome em fragmento separado, mantendo os 116 anteriores quando aplicados. Zero novos avisos no lint direcionado. Não executado nativamente; manter separado do SHA 39121ea2. Omissão legada preservada e documentada, token não concede acesso. Precedência/formulários/PABX e as 23 figuras permanecem abertos.

- **CC-LINKED-MASTER-NATIVE-AND-VISUAL-QA-20261118:** 65ecefbe / CI 44295927524: 973 Rails únicos, 16 reexecuções, 337 Vue, 116 Chrome, lints/migrations/assets/bootstrap aprovados. Artefato 14424903824 / c65d38a4a3ead9d412fa8a3aa1987b63df1633f6cd50c0c8d16a8bd31d478c8d; 164 hashes conferidos. Quatro capturas revisadas mostram carregamento após salvar; não são aceite do layout final. QA agora espera o Cargo persistido, captura visão geral/formulário e traduz o status pelo mapa nativo, com um Vue adicional. Próximo incremento completo de revisão ACW adiciona dez Rails, uma corrida, doze Vue e quatro Chrome: exigir 350 Vue e 120 Chrome no novo SHA, sem reduzir os 116. Figuras/etapas continuam parciais.

- [x] **CC-GLOBAL-ACW-REVISION-NATIVE-20261118:** 7c4e408c / CI 44302097163 aprovado: 875 principais + 24 concorrentes + 85 corporativos = 984 Rails únicos; 16 reexecuções na recarga, 350 Vue e 120 Chrome, zero falhas/pendências/erros externos. Artefato 14428461439 / e6b1079a60e7f05cc3fd507404dabc876a6ff1ab1638cc05179f000f9f3bbfcd, 180 hashes PNG conferidos. Revisadas 13 imagens completas e sete recortes do topo/formulário; não todas as 180. Rascunho/409/comparação/revisão explícita e bloqueio global por escopo aprovados. Revisão visual encontrou transbordamento interno do cadastro móvel e título escuro sobre gradiente no tema claro; próximos ajustes e nova prova obrigatórios antes do aceite visual. Não conclui as 23 figuras.
- [ ] **CC-OPERATING-WRITE-AUTHORITY-20261118:** Casos e retornos reutilizam o lock Account e constroem autoridade atual após esperar; usuário ativo, feature, perfil, elegibilidade, equipe e cobertura continuam nativos. Caso e evento obrigatório passam a uma transação. Nove cenários API, dez corridas PostgreSQL e duas provas de rollback sem transação externa preparados; ainda não executados. Ajustes responsivos em fieldset/CompanyPicker e contraste de SettingsPage incluem geometria real de todos os controles e estado habilitado antes das capturas. Oito Vue nativos existentes do formulário entram na seleção da CI; sem repetir matriz 36. Vínculos parentais, idempotência de retornos e fluxo em página completa permanecem pendentes, sem simular conclusão.
- **CC-PABX-CONTRACT-DECISION-20261118:** Usuário confirma indisponibilidade do contrato técnico completo. Continuar interfaces, APIs internas, persistência, auditoria, simulações e testes independentes. Comandos, publicação, ACK/capacidades e versão aplicada continuam bloqueados por homologação externa; nenhum endpoint/resposta inventado ou operação real executada.
- **CC-CONCURRENT-MAIN-REVIEW-20261118:** Main avançou de d3d66232 para e6bd4cc9 por 6215fdeb e e6bd4cc9 (CI de LIVE/routing). Quatro caminhos revisados; sobreposição somente no diário TASKS. Nada incorporado nem alterado na main. Nova guarda do procedimento externo exige exatamente e6bd4cc9 antes/depois do checkpoint remoto; evolução concorrente preservada.

- **CC-OPERATING-AUTHORITY-QA-20261118:** 4c72e8d0 / CI 44309567421: 884 principais aprovados; concorrência 34/36, duas falhas nas expectativas de exceção do teste de rollback. O ambiente test.rb mantém show_exceptions=true: não alterar o tratamento global; verificar HTTP 500, que o save! obrigatório foi alcançado e as mesmas provas de estado revertido no banco sem transação externa. Duas infrações Ruby corrigidas na origem (array literal em laço e linha vazia), sem excluir regras. Artefato 14429268864 / e10973945769dbad2ab63e9901d405244a4394da4995ba4bf8fa6ef3e86766af. Gates corporativos/Vue/assets/Chrome não rodaram neste SHA; não reutilizar resultados antigos como próprios.
- [ ] **CC-OPERATING-ORIGIN-VISIBILITY-20261118:** Resolver chamada/caso/unidade explícitos pelos AccessScope existentes, derivar somente unidade/fila omitidas na criação a partir da chamada autorizada e verificar visibilidade nativa antes de confirmar a transação. Não amplia AccessScope nem cria grants. Preparados 17 cenários PostgreSQL em banco exclusivo sem fixtures transacionais e quatro Chrome de criação real, recarga/lista/histórico e origem negada (124 totais exigidos). Seed sintético possui filas e memberships explícitos; cobertura B continua negada independentemente da associação à fila. Contato/empresa diretos, reenvio idempotente de callback e ações em listas permanecem pendentes. Exigir nova CI antes do aceite.
- **CC-PAUSE-CATALOG-DECISION-20261118:** Aprovado pelo usuário: manter motivos livres e eventos legados; exigir catálogo somente depois de ativação explícita por conta. Não ativar em produção nem reinterpretar eventos antigos. Desbloqueia a implementação local futura do catálogo; não é funcionalidade implementada/testada nesta entrada.

- **CC-OPERATING-ORIGIN-QA-20261118:** d20607c1 / CI 44312599937: 884 principais e 52/53 concorrentes aprovados, incluindo os 17 cenários novos de origem e as duas provas concretas de rollback (HTTP 500, save! atingido e estado revertido). Resta expectativa de 401 no caso cuja unidade deixou a cobertura: a nova consulta nativa responde precisamente 404 para ocultar a unidade. Ajustado somente esse par recurso/fonte, conservando zero registros/eventos; não aceitar alternativamente ambos os códigos. Treze apontamentos de alinhamento em nove linhas de spec corrigidos sem mudar dados/asserções. Artefato 14431163646 / a5c40e360b94b2f88821f815667de221f49bdeeb19c5380a325f97b1532274a7. Corporativos/Vue/assets/Chrome ainda não executados neste SHA. Nova CI obrigatória; preparação do catálogo de pausas permanece separada e não aplicada.

- **CC-OPERATING-CHROME-DETECTORS-20261118:** acf83737 / CI 44315748862: 884 principais + 53 concorrentes + 85 corporativos = 1.022 Rails únicos, 16 reexecuções do ledger e 358 Vue aprovados; lint/migrations/assets/bootstrap15 aprovados. Chrome 116/124, oito falhas em dois detectores repetidos nos quatro projetos: título exato existe como h1 e h4; POST da UI usa o proxy Vite 5386, não a origem Rails 5387 usada pela consulta de controle. Traces confirmam quatro POSTs de casos com 201. Corrigir para uma única heading nível1 e origem5386/caminho completo da conta/métodoPOST; manter RGB branco, 201, persistência e negações. Artefato 14434658740 / db45ed3393350b28b2c5d3fa2dcac54e97bba444bee965397c89748df3c12c11 preservado e verificado. Quatro provas de geometria passaram; duas capturas móveis efetivamente revisadas mostram formulário contido nos dois temas, desktops têm bytes idênticos ao layout anteriormente revisado. Popups passarão a capturar o viewport real, conservando contenção. Gate completo ainda bloqueado; exigir nova CI de 124. Catálogo de pausas continua preparado separadamente, sem ativação, aplicação ou testes nativos.

- **CC-LAST-ELIGIBLE-DECISION-20261118:** Usuário aprovou confirmação explícita do gestor, com revisão e auditoria, ao retirar o último agente elegível de uma fila ativa. Não criar aprovação formal obrigatória nem publicar PABX. Implementação e testes ainda pendentes; reutilizar configurações, permissões, revisão e auditoria nativos, sem definir elegibilidade por presença online ou tratar provider_pending como disponibilidade real.


### Call Center — catálogo local de pausas, candidato de 18/11

- Compatibilidade aprovada: legado preservado; exigir catálogo somente após ativação explícita por conta.
- Implementados no candidato: popup nativo, HH:MM, revisão otimista, auditoria atômica, escopos restritivos por unidade/perfil, snapshot histórico e opções operacionais reautorizadas; sem PABX.
- Preparados testes nativos/Vue/Chrome próprios (132 Chrome obrigatórios, mantendo os 124 anteriores). Não aprovados antes da execução sobre o novo SHA.
- ADR: docs/adr/20261118-call-center-local-pause-catalog.md. Figuras 7/8 continuam parciais; regras avançadas e integração externa são pendências explícitas.
- Próximo incremento: último agente elegível — confirmação explícita do gestor, revisão vinculada ao estado e auditoria, sem aprovação formal obrigatória, conforme decisão do usuário.


### Call Center — revisão do último agente elegível, 18/11

- Decisão do usuário: confirmação do gestor com revisão e auditoria; sem aprovação formal obrigatória.
- Incremento temporário implementa proteção no endpoint nativo de participantes, recibo assinado e contextual, confirmação literal, auditoria atômica e popup com impacto. Não testado nativamente ainda.
- Preparados testes Rails/Vue e quatro Chrome adicionais (136 obrigatórios, mantendo os 132 anteriores). Não reusar a aprovação de 5e12db0a como aprovação deste código.
- ADR: docs/adr/20261118-call-center-manager-queue-withdrawal.md. Figura 12 permanece parcial, inclusive retirada indireta via equipe.
- Base anterior validada 5e12db0a: CI44326127674,1022 Rails únicos+16 recargas de schema,358Vue,124Chrome;184 capturas com hash verificado, seleção visual revisada. Catálogo4175aa7b ainda em diagnóstico nativo; não concluído.

- Revisão de consumidores do estado: novos dados de pausa são exclusivos da resposta autenticada do operador; não serão copiados para outro usuário no painel do supervisor. Preparados cinco cenários nativos de privacidade A/B, cobertura Group e perda de unidade.
- QA visual identificado em captura real5e: detalhe de perna connected agora preparado para usar o tradutor nativo existente, com estado da API preservado. Testes próprios ainda pendentes.


### Call Center — QA nativo d3e2179b

- CI44346971047:1093 Rails únicos (948 principais,60 concorrência,85 corporativos),16 recargas de schema e387Vue aprovados, sem falhas/pendências/erros externos.
- Artefato14447323510: SHA-256 f42b0fee0a8f1eedb1f57257984d14c20d1aca93ec572ce3be8ba29d9dbbec1d.
- Gates de assets/Chrome não executados: oito infrações Ruby restantes (complexidade/predicado de escopo e duas linhas físicas de alinhamento). Corrigidas no candidato seguinte, preservando comportamento e asserções; nova validação exigida.
- Matriz por figura reconciliada: catálogo básico, cobertura corporativa e decisão do gestor não permanecem descritos como ausentes/indefinidos. Funcionalidades avançadas e contrato externo continuam pendentes.


### Call Center — QA Chrome266fa5f8 e correção do procedimento

- CI44351000161:1093 Rails únicos,16 recargas,387Vue,lint sem novas infrações,assets/CSS reais ebootstrap15 aprovados. Chrome128/136; zero skips/flaky/erros externos. Não homologado integralmente.
- Artefato14453461748:SHA-256 d3d68fe95587a8c51cc8cbd90e4ab5dce912b0979098518523f42d2ec177e9f5,recuperado e verificado. Quatro capturas efetivamente revisadas: popup de pausas móvel escuro, revisão do gestor móvel clara e desktop escura, operador desktop claro. Hashes na matriz; não representam revisão manual de todas as capturas.
- Duas falhas de procedimento, repetidas nos quatro projetos: seletor amplo de status encontrou o banner pendente e o carregamento do novo catálogo; auditoria foi consultada sem abrir o detalhe nativo. Corrigir seleção pelo texto exato esperado e abrir a única linha do vínculo/operação, conferir resposta pelo ID do evento e depois o popup. Preservar todas as136 verificações, escritas reais, recarga, negações e auditoria. Nenhuma mudança funcional.
- Oito Chrome do catálogo passaram. Retirada do último agente comprovou409 sem gravação, confirmação literal,200/persistência e auditoriaAPI/negação antes do passo de detalhe ausente. Aceite final exige próxima CI no próprioSHA.
- Permanecem parciais as figuras7/8/12; retirada indireta por equipe e capacidades externas não estão homologadas. SemPABX,produção,merge,imagem ou deploy.


### Call Center — justificativa privada de pausa, próximo incremento

- Preparados checkbox opcional por motivo, tipagem/limite1.000, exigência só depois da ativação explícita já aprovada, metadata nativo e projeção privada reautorizada do próprio operador. Nenhuma alteração de banco/grants/PABX.
- Assinatura do catálogo e digest de recibos sem texto preservados; leitura não materializa o novo campo no formato histórico. Valores malformados não viram omissão permissiva.
- Preparados29 Rails novos (19serviço,9API,1concorrência),cinco cenários de privacidade ampliados e cincoVue (incluindo resposta tardia após perda de autoridade). Os oitoChrome existentes do catálogo ganharam persistência e negação da justificativa, preservando136 cenários. Ainda não executados no candidato.
- ADR:docs/adr/20261118-call-center-private-pause-justification.md. CI2bbcab4c em andamento não valida este incremento posterior. Exigir checkpoint e CI próprios após o resultado atual.


### Call Center — aceite do incremento2bbcab4c

- CI44359221023 aprovada no próprio SHA2bbcab4cac5c434b38c1bbea3beaaa44a1c1d738:1093 Rails únicos (948 principais,60 concorrência,85 corporativos),16 recargas de schema,387Vue e136Chrome; zero falhas,pendências,skips,flaky ou erros externos. Lint,migrations,assets/CSS reais ebootstrap15 aprovados.
- Artefato14455379412,32.678.968bytes,SHA-256 df5cbf358d4c4aa12b18dc40ee9d7bb6629358853c31eb168a56b9f74609296f. Download e200 hashes de capturas verificados.
- Quatro capturas do detalhe de auditoria efetivamente revisadas: desktops e celulares,claro/escuro,contidos e legíveis. O novo bloco do gestor aparece após rolagem interna; acrescentada rolagem explícita antes da captura seguinte. Sua confirmação,texto,persistência,negação eAPI passaram nesteSHA.
- Catálogo básico e retirada direta do último agente validados; figuras7/8/12 e conjunto23 não concluídos. Justificativa posterior preparada separadamente e sem evidência nativa herdada.


### Call Center — aviso de duração para o supervisor, próximo incremento

- Preparados sinal derivado do evento autorizado, duração formatada pelo helper nativo e aviso de limite excedido. Nenhum texto privado, catálogo, retorno automático ou ACK PABX. Definição histórica preservada; sem evidência retorna ausência.
- Oito Rails/API,doisVue e quatroChrome novos preparados, com contas próprias adicionais. Gate futuro exige140,preservando136 anteriores. Não executados nem aprovados no candidato.
- ADR:docs/adr/20261118-call-center-supervisor-pause-notice.md. Incremento independente preparado após85fca000; a CI desteSHA não o contém.


### Call Center — QA85fca000 e correção integral do lint

- CI44367512137:1122 Rails únicos (976 principais,61 concorrência,85 corporativos),16 recargas e392Vue aprovados,sem falhas/pendências/erros externos. Assets/Chrome não executados por seis apontamentos Ruby; não homologado integralmente.
- Artefato14461285550,SHA-256 8e777911b1547ea7a7e3a58a4a7f931a081235f8cd8205bfee6f212989f29119 recuperado e verificado.
- Corrigidas as seis causas: espaçamento após guarda,exclude? booleano literal,alinhamento de hash,classe exata no spec e dois exemplos divididos. Todas as verificações preservadas; mais dois exemplos nativos. Spec renomeado para agent_state_manager_pause_justification_spec.rb;19 exemplos preservados,hash antigo fixado no controle de rename e checkpoint85 intacto.
- O incremento de aviso ao supervisor foi concluído na cópia temporária com oitoRails/doisVue/quatroChrome adicionais; gate seguinte exige140 preservando136. Nenhuma mudança no PABX,ativação real,imagem ou deploy. NovaCI própria obrigatória antes do aceite.


### Call Center — cockpit com dados observados, próximo incremento

- Corrigidos na cópia temporária os rótulos das contagens nativas, ausência versus zero e referência ilustrativa do cockpit. Controles reais preservados; catálogo demonstrativo permanece nas suas rotas. TMA,satisfação e população diária não foram inventados.
- Contexto nativo de autenticação reaproveitado do supervisor para limpar dados e rejeitar respostas tardias após conta/usuário/perfil/permissões; atualização negada limpa observações e seleção anteriores. Nenhum comando PABX.
- SeteVue preparados e quatroChrome existentes ampliados,com comparação ao contexto real;140 obrigatórios preservados. Ainda não executados neste candidato. ADR:docs/adr/20261118-call-center-cockpit-observed-metrics.md.
- Correção adicional de fixture do aviso de pausa preparada: ao retirar a única membership visível à UnidadeA,a API corretamente omite o agente; depois a coberturaGroup sintética permite confirmar que a membership remanescente não revela aviso da fila retirada. Nenhuma permissão real alterada. A CI66 em andamento permanece imutável.


### Call Center — diagnóstico66fa4f9a

- CI44374575657:986 principais,985 aprovados e uma falha de fixture;16 recargas aprovadas. Concorrência,corporativos,Vue,assets eChrome não executados. Artefato14463100420,SHA-256 60e22bb6e8e7f5559ab08b741007aa23aead5258d8dcac08f95abdb56e38c3e7 verificado.
- AAPI corretamente omitiu o agente após sua última membership visível àUnidadeA ser retirada. Corrigido o teste para provar essa ausência e depois a visãoGroup sem aviso da fila sem participação atual. Mais asserções,sem aceitar resultados alternativos.
- Quatro convenções corrigidas: classe exata sem segundo argumento descritivo indevido,described_class,prefixo nativo do arquivo e deslocamentos de relógio sempre em blocos.
- Coletor opcional de sugestões tentouESLint sem dependências instaladas após a falhaRails. Condicionado ao pré-requisito real e registrado como não executado quando ausente. Gates obrigatórios preservados; YAML e seis combinações estáticas validadas.
- Cockpit observado e seteVue preparados separadamente; quatroChrome existentes ampliados,140 preservados. NovaCI própria antes do aceite. Sem imagem,deploy,produção ouPABX.


### Incremento ACW por motivo — 18/11/2026

- [x] Decisão confirmada: fila → equipe → geral; bloquear conflitos.
- [x] Motor/snapshots de voz validados em a16e8a49/CI44409349600, dentro do escopo incremental descrito no ADR.
- [x] Popup ACW, persistência, revisão, negação e auditoria:144/144Chrome em a16e8a49, incluindo140 anteriores.
- [ ] Concluir seleção intermediária/persistência do motivo e prévia do relógio, formulários vinculados e automações de encerramento conforme figura 9.
- [ ] Homologação externa PABX permanece bloqueada por contrato indisponível. Nenhuma etapa ou conjunto das 23 figuras é declarado concluído.


### ACW — revisão nativa517549ef

- CI44401274599:1.175 Rails distintos,16 recargas,415Vue,zero falhas/pendências/erros externos nesses gates e zero novas infrações Ruby. Bootstrap15 e assets novos aprovados.
- Chrome140/144; quatro falhas na consulta de histórico semresource_id. Corrigida aURL do teste com sua própria conta sintética; API permanece estrita. Causa confirmada nos quatro relatórios,sem excluir ou reduzir cenários.
- Revisão real de quatroPNG identificou baixo contraste do botãoAdicionar regra no escuro. Cor semântica explícita e asserção de cor computada acrescentadas. Justificativa própria e aviso de duração agora aparecem nas capturasmobile.
- Artefato14476916190 / ca15cf8ca34310540565ccfb1b22c1d6969031edecb9c05caa48f05e5bdb3719 recuperado e verificado. Aceite do novoSHA exige144/144; conjunto23 continua aberto. Roteamento preparado separadamente,sem validação nativa herdada.


### Roteamento local — incremento em preparação

- Reaproveitados RoutingRule, APIs e card Distribuição. Preparados lock/reautorização, revisão canônica, leitura paginada, auditoria atômica e filtro/histórico nativos. Sem cadastro paralelo, migration, grant ou publicação PABX.
- Popup local preparado com criação/edição, pesquisa, paginação/URL, revisão explícita de conflito e referências nativas. Preserva destino legado somente por fila, condições e janelas existentes. Registros publicados não podem ser alterados. Default voiceOnly das URAs preservado; canais nativos continuam aceitos somente no novo contexto de roteamento.
- Sete testes concorrentes/rollback adicionais e regressões HTTP/Vue preparados; quatro Chrome novos elevam o gate de144 para148, sem redução de cobertura. Ainda não executados ou homologados no novoSHA.
- Matriz corrigida para distinguir pausas/justificativa/aviso já validados em98c9d617 das lacunas de aprovação, chamada ativa e fornecedor. Figuras7/8/9/12 permanecem parciais. ADR:docs/adr/20261118-call-center-local-routing-drafts.md.


### Aceite ACW a16e8a49

- CI44409349600:1175 Rails distintos,16 recargas,415Vue,144Chrome,zero falhas/pendências/erros/novas infrações Ruby. DoisPNG efetivamente revisados e208 hashes verificados. Artefato14479548124 / eb514563dfeeefdc48c9a5c3231829986c8963467fe2eb488adc615876d35b3b.
- Cor real do botão:escuro715/claro96 nos quatro projetos; corrigidos contraste e consulta de histórico sem alterar o validador. Aceite restrito ao motor e popupACW. Relógio por seleção intermediária, formulários, automações e fornecedor continuam pendentes.
- Roteamento local posterior continua sem aceite nativo herdado; próximo gate exige148Chrome. Sem imagem,merge,deploy ou produção.


### Roteamento — QAadf4101b

- CI44418507109:1039 Rails principais,1038 aprovados,um fixture sem coberturaGroup inicial;16 recargas aprovadas. AAPI negou corretamente. Preparação corrigida comGroup sintético explícito antes das criações201 e substituição pelaUnidadeA antes das negativasB; nenhuma permissão relaxada. Mais uma regressão impede criação por administrador sem cobertura.
- Corrigidos22 apontamentos Ruby nos dois specs:alinhamento,setup aninhado simplificado,literal fora do loop eexists? nativo. Sem exclusões ou redução de expectativas.
- Artefato14482776042 / 42c22a2edbc5964ec399c9a9e91dddcc75d28d6019b79a4a7fcde5db857c269e verificado. Concorrência,Vue,assets,Chrome não executados nesseSHA. Próximo gate exige148Chrome e todos os critérios anteriores.


### ACW — contexto atual do atendimento, preparação incremental

- Preparados fingerprint nativo de usuário/vínculo/capacidades, descarte de respostas tardias, limpeza de projeção privada após falha de leitura/negação e proteção de início duplicado. Falha ordinária de gravação preserva rascunho; presença não invalida contexto.
- Dezesseis casos novos do hook, três do workspace e três do painel de voz, além dos existentes, preparados. Seus três arquivos passaram a constar explicitamente no gate Vue; nenhum caminho anterior retirado. Seis arquivos sob lint estático por diferença; avisos preexistentes permanecem sem supressão. Situação não verificada bloqueia novas chamadas, preservando rejeição e encerramento existentes.
- ADR:docs/adr/20261118-call-center-acw-current-authority.md. Preparação posterior àCI44423463990; não herda seu aceite. Relógio, persistência intermediária, formulários, automações e homologação visual do workspace completo permanecem pendentes.


### Roteamento — diagnóstico db20cf5c e menor correção

- CI44423463990:1196Rails distintos e16recargas aprovados;Rubylint sem novos apontamentos. Vue436/440; quatro falhas do stubDialog semclose. Corrigido para refletir open/close expostos pelo componente nativo e acrescentada asserção de fechamento por revogação. Nenhuma mudança na autorização nem no fluxo de produção.
- Artefato14483643068 / 93047f2b4d881c6bd2d6c2a89c0eb1455ee981f505845168864d6cc78ce2d29d verificado. Assets eChrome não executados; novo aceite ainda depende daCI do próximoSHA. Incremento ACW de privacidade preparado e identificado separadamente, sem reaproveitar evidência como se já estivesse testado.


### Equipe nativa — identidade de participantes, próximo incremento

- Preparada a mesma conversão de IDs já usada na validação nativa nas duas diferenças de conjuntos de inclusão/remoção. Impede que strings numéricas removam um participante que continua selecionado, preservando seu vínculo e as fontes herdadas. Guards Enterprise e regras de elegibilidade permanecem intactos.
- Seis regressões HTTP preparadas, incluindo herança atual, substituição mista, negação entre contas, CC desabilitado e remoção explícita. Ainda não executadas no candidato; não são prova de conclusão da retirada indireta do último agente.
- ADR:docs/adr/20261118-call-center-native-team-roster-identity.md. A CI090a1dac ativa não contém este incremento posterior. Sem alteração no cadastro de usuário,grants,migrations,PABX ou produção.


### Conferência visual da figura9 — título do popup

- A imagem8 do segundoWord usa configuração de pós-atendimento. A captura validada a16e8a49 ainda dizia Encerramentos—Novo registro, embora edite política existente. Preparado título específico Configurar regras de pós-atendimento, sem alterar campos/ações dos demais recursos ou criar registros paralelos.
- Uma regressãoVue e asserção do cabeçalho nos quatroChromeACW existentes preparadas; conjunto148 preservado. Formulários/obrigatoriedades/automações doWord continuam pendentes, sem controles decorativos anunciados como funcionais.


### Equipe — autenticação atual após espera por mutex

- Preparada recarga do User e verificação nativa de autenticação no guard Enterprise de participantes, após Accountlock e antes de qualquer gravação. Políticas nativas, guard de ativação e isolamento existentes preservados.
- Três testes concorrentes adicionais preparados, mudando confirmed_at apenas depois da autenticação/espera SQL real. O helper conserva seu comportamento anterior por padrão. Ainda não executados; exigem banco descartável explicitamente protegido e novoSHA.


### ACW — projeção auxiliar do operador, acompanhamento preparado

- Preparado descarte de AgentState auxiliar que chegue depois da consultaACW negada e ocultação desse fallback sem revalidação. UmVue adicional preparado; não usa dados privados do fetch anterior para reapresentar estado ou catálogo.
- Continuação posterior a090a1dac; não é aceite herdado nem homologação do workspace completo. Sem alterações no fluxo SIP externo.


### Aceite090a1dac e QA visual posterior

- CI44427479081 aprovada:1196Rails distintos,16recargas,528Vue,148Chrome,zero falhas/pendências/erros externos/novas infraçõesRuby. Bootstrap15 eCSS novos aprovados. Artefato14486734653/e1204b106d64441b3be63d7a6ea7f6bd5b1f03ed8efc6efd3fe93ee766831df5 recuperado e216 capturas verificadas porhash; quatroPNG efetivamente revisados.
- Escopo aceito: roteamento local com criação/edição,consulta,paginação,CAS,revisão,auditoria e negações; ACW atual com regressõesVue do workspace. Não é homologação visual do Hoya completo nemPABX.
- Revisão visual real preparou correção de Critério de roteamento sem mudar Tipo de unidade nas telas nativas, rótuloCC neutro Versão e espera por nomes reais da unidade/fila antes de capturar. QuatroVue adicionais e fortalecimento dos mesmos148Chrome,sem reduzir verificações anteriores. As correções de equipe e projeção auxiliar posteriores continuam exigindoCI própria.


### Gate d14f975a — correção dirigida

CI 44435975247: 1205 exemplos Rails distintos aprovados (1046 principais, 74 de concorrência e 85 corporativos), 16 recargas de schema separadas e 534/534 Vue. Um único novo RSpec/MatchArray bloqueou lint Ruby; assets/probe/148 Chrome não executaram. A correção usa contain_exactly com os mesmos dois IDs esperados, sem alterar a asserção funcional ou desativar regras. Nova CI deve comprovar o SHA corrigido. A prévia indireta de retirada por equipe permanece em preparação separada, sem uso nas APIs.


### Retirada indireta de equipe — em preparação

Prévia pura de composição de membros, serviço único de elegibilidade configurada, recibo explícito vinculado ao gestor e auditoria nativa por fila; reutilização nos três editores existentes. Quatorze arquivos frontend passaram lint dirigido sem erros/avisos novos. Rails/Vue/152Chrome (148 preservados +4novos) ainda precisam executar no novo SHA. Exclusão da entidade Team inteira e hierarquia não são declaradas cobertas. Escopo, testes e limites: docs/adr/20261118-call-center-indirect-team-withdrawal.md.


### ACW — proteção contra leitura antiga do relógio [preparado]

Atualização condicional do relógio sobre a linha ainda pendente e no mesmo escopo; preservar conclusão já gravada, limite atual, identidade e conteúdo manual. Sete cenários PostgreSQL preparados; aguardam execução própria. Não equivale à seleção intermediária do motivo, formulários ou automações por destino. Decisão aprovada de precedência preservada. Detalhes: docs/adr/20261119-call-center-acw-clock-stale-read.md.

- [ ] Call Center 19/11: revalidar CI apos cinco infracoes Ruby, recarga da associacao no teste de projecao e normalizacao de IDs do roster (dois cenarios HTTP). Preservar os 152 cenarios Chrome e validar separadamente a correcao do relogio ACW (sete cenarios nativos). Nenhum aceite integral ou operacao PABX inferida.

- [ ] Call Center 19/11: revalidar o relogio ACW apos falha da fixture (email derivado de display_name com espacos) e trocar update_all por with_lock/reload/update! sem remover validacoes. Preservar 1.102 exemplos principais aprovados, os 16 de schema e toda a cobertura futura de Vue/Chrome ainda bloqueada.

- [ ] Call Center 19/11: relogio validado nativamente em 490cd3a8 (sete casos;1.270 Rails distintos+16schema). Gate global ainda bloqueado: ajustar alinhamento da fixture e instalar Vuex sintetico em dois testes de navegacao PABX. Preservar verificacoes originais e exigir 152 Chrome antes de aceite visual.

- [ ] Call Center 19/11: c0e20792 aprovou 1.270 Rails distintos+16schema+573Vue, lint e build/bootstrap frescos. Chrome148/152: quatro falhas no seletor global do comprovante presente na previa e no dialogo. Restringir ao dialogo acessivel exato, exigir unicidade e visibilidade apos scroll; revalidar152 sem alterar produto ou timeouts.

- [ ] 2026-11-19: validar rascunhos ACW nativos, revisao manual, privacidade e dois novos fluxos Chrome (160 casos totais); overlay preparado, sem resultados atribuidos ao novo codigo. Ver ADR 20261119-call-center-pending-acw-draft.

- [x] 2026-11-19: checkpoint3b9aa6db com 1270Rails distintos +16schema,573Vue,152Chrome,232 capturas verificadas. Auditoria responsiva da retirada pela equipe e relógio comprovados; isto não fecha as23figuras.

- [ ] 2026-11-19: validar protecao de navegacao do rascunho ACW com Dialog/Router nativos, nove casos unitarios e quatro Chrome (164 totais). Preparado apos34f58253; a CI atual nao inclui este incremento.

- [x] 2026-11-19: rascunhos ACW ee689703 validados com1310Rails+16schema,619Vue,160Chrome e240capturas verificadas. Não encerra workspace Hoya completo, templates dinâmicos, automações ou PABX.

- [ ] 2026-11-19: proteger exclusão da entidade Team com revisão assinada própria, autoridade atual/lock, auditoria e FKs preservadas; página nativa mantém confirmação por nome. Preparados HTTP/SQLwait/Vue e168Chrome (164anteriores+4novos), sem aceite nativo ainda. Ver ADR de exclusão da equipe.

- [x] 2026-11-19: a8c6c78d validou navegação ACW e rótulos de conflito:1310Rails+16schema,631Vue,164Chrome,244capturas verificadas; diálogo conferido nos4projetos. Não equivale ao Hoya completo ou às23figuras.

- [ ] 2026-11-19: revalidar exclusão Team após e0b0feac:1168Rails+16schema aprovados;80/82concorrência (duas expectativas de normalização nativa corrigidas) e5infrações Ruby corrigidas sem alterar gates. Vue/Chrome168 ainda pendentes; artefato14510134218 preservado.


### Call Center — 19/11 — bootstrap de Equipes

- [x] acc72d8e:1335Rails distintos+16schema/661Vue, lint e assets novos aprovados; evidência14513102816 verificada.
- [x] Causa pelo source map: ciclo teams.routes → quatro formulários com router global → settings.routes:66.
- [ ] Validar a correção mínima de imports de rota assíncronos, o teste de inicialização e os168Chrome preservados. A homologação integral permanece em a8c6c78d/164Chrome até nova prova.
- [ ] Formulários ACW: seis arquivos de fundação e rascunho SQL separados, sem rotas expostas/migration executada; não incluídos no checkpoint desta correção.


### Call Center — 19/11 — fontes Ubuntu regionais efetivas

- [x] Preservada CI44493933103/79ef66b0:1335Rails+16schema/662Vue, lint aprovado; assets cancelados por45m,0Chrome executados. Artefato14517850671 verificado, sem homologação integral.
- [x] Causa comprovada: mirror+file regional EC2 escapou do normalizador e baixou porHTTP a31,4kB/s; metadata manteve assinaturas. Não afirmar HTTPS efetivo nessa execução.
- [x]24testes leves de fontes e Bash -n aprovados; normalizador exige mirror HTTPS efetivo nas quatro suites antes de gravar. Demais workflows e limite45m preservados.
- [ ] Provar a correção no Linux e todos os gates/168Chrome antes de homologar exclusão da equipe. Última homologação integral continua a8c6c78d.
- [ ]23arquivos de formulários ACW preparados, sem migração/rotas admitidas; revisão de tamanho JSONB, persistência/UI/bindings e respostas privadas ainda pendentes.


### Call Center — 19/11 — equipe inteira homologada e biblioteca ACW

- [x]7d55fe76/CI44505104067:1335Rails distintos+16recarga do schema,662Vue,168Chrome,0falhas/pendências/erros externos/flaky/skips.252capturas verificadas porSHA-256; quatro capturas novas inspecionadas.
- [x] Exclusão nativa de equipe: confirmação por nome,409/revisão explícita do gestor, exclusão200/reload404 e auditoria; permissões e escopos revalidados.
- [x] Corrigido o ciclo de imports das rotas Teams sem trocar componentes/metadados; bootstrap real15cards/0erros. Ubuntu HTTPS efetivo nas quatro suites,24testes e assinaturas APT preservados.
- [ ] Biblioteca interna de formulários ACW preparada com popup, versões, campos nativos, CAS, idempotência, histórico/auditoria e autorização global. Não declarar homologada antes da nova CI.
- [ ] Vínculo imutável regra→versão e respostas operacionais privadas ainda pendentes; nenhuma regra antiga ou snapshot é alterado por cadastrar um formulário.
- [ ] Contrato/ACK/publicação PABX externo pendente.23figuras e etapas0–2não concluídas.

### Biblioteca ACW — primeira execução nativa93ffea06

- [x] CI44514041346 preservada: migration inicial aplicada;38/39exemplos de recarga passaram,1falha de recibo na reexecução;48novas infrações Ruby registradas, sem exclusões de regras.
- [ ] Corrigir as infrações e comparar metadados fresh/reload/RSpec para localizar a divergência do recibo. A verificação permanece obrigatória.
- [ ] Rails principal, concorrência nova, Vue, assets e176Chrome ainda não executados nesta candidata;7d55fe76continua a última homologação integral.

### Call Center — tipos explícitos do CHECK e decisão de pausa

- [x]315ab97a/CI44518350072 isolou a divergência: somente casts do CHECKde status mudam após recarga;38/39exemplos,3infrações Ruby restantes. Artefato14527207589verificado.
- [x] Correção mínima preparada: tipos text explícitos; recibo completo continua obrigatório e teste de alteração real do CHECKfoi adicionado. Metadados não são RSpec;9testes do leitor externo passaram.
- [ ] Provar novamente a instalação/recarga/reexecução, todos os gates e176Chrome na candidata corrigida.
- [x] Decisão de negócio registrada: pausa começa somente após fim da chamada e conclusão do ACW.
- [ ] Proteção nativa adicional e5regressões preparadas; fila persistente de intenção e interface de pausa adiada ainda pendentes. Nenhum comando externo.

### Call Center — biblioteca ACW, correção final de lint

- [x] CI44523670408/304612a4: 1493 exemplos Rails distintos, mais 40 de recarga, e 753 Vue aprovados; zero falhas, pendências e erros externos nos relatórios. As cinco regressões da pausa após ACW passaram.
- [x] Instalação, schema reload e reexecução agora preservam o recibo completo; alteração real do CHECK continua sendo rejeitada.
- [x] Identificadas dez infrações de formatação Vue e quatro Ruby. Correções preservam SQL, verificações e comportamento: espaços/quebras, literal, linha vazia e nome explícito do leitor de metadados conforme a regra própria do projeto. Nenhuma configuração de lint alterada.
- [x] Conferência local direcionada: 18 arquivos frontend sem erros de lint (avisos permanecem); 23 testes da proteção de migrations aprovados. Não equivalem à execução nativa da nova candidata.
- [ ] Revalidar os gates e executar os 176 cenários Chrome; nenhum foi executado em304612a4 por falha de lint.
- [ ] Intenção persistente/interface de pausa adiada e vínculo regra→formulário/respostas privadas continuam pendentes. Etapas0–2 e23figuras permanecem abertas.

### Call Center — observação HTTP da biblioteca no Chrome

- [x] CI44528134759/882ccce6: 1493 Rails distintos +40 de schema,753Vue, lint Ruby/frontend e bootstrap15cards aprovados. Chrome:172casos aprovados,4timeouts do mesmo cenário, zero skips/flaky/erros externos. Artefato14533939230 verificado porSHA-256.
- [x] Causa comprovada no teste: aguardava POST/PATCH na origem Rails5387, mas o navegador chama o proxy Vite5388. As quatro capturas e snapshots mostram a versão salva/recarregada; os cenários pararam na observação HTTP.
- [x] Ajuste mínimo preparado: comparar a URL exata na origem do navegador, preservando método, caminho,20assertivas e duas esperas. Nenhuma alteração no fixture, API, timeout ou produto.
- [ ] Reexecutar os176casos completos e conferir todas as capturas/assertivas de histórico, persistência e escopo antes de homologar a biblioteca.
- [ ] O incremento independente de pausa adiada permanece fora deste checkpoint, sem validação nativa.

Correção da anotação de origem: os quatro arquivos api-origins do artefato882ccce6 comprovam POST201 em127.0.0.1:5386, com Rails direto em5387. A menção anterior a5388 era um erro de anotação, não uma porta usada pelo teste corrigido. A correção91174bbb deriva a origem da página e não contém essa porta fixa.

### Call Center — orçamento global da validação nativa

- [x] CI44536336065/91174bbb preservada:1493Rails distintos+40schema,753Vue,lint,assets e bootstrap15cards aprovados. Artefato14539179428 hashb98328216d8d1c750fc311c07e6a128c4547adaba250fe988087b4f1263c99d4.
- [x] Anotação do GitHub confirma o prazo global45m. Lint Ruby12m10s,assets1m05s;Chrome começou36m45s após o início. O log avançou nos projetos desktop; não há relatórioChrome final. Não contabilizar aprovação dos176casos.
- [x] Correção limitada do prazo global para65m para acomodar quatro projetos completos e variabilidade medida. Preservados os timeouts individuais, guardas de memória/disco, todas as verificações e os176casos. Nenhuma infraestrutura paga ou limite de cobrança alterado.
- [ ] Revalidar a candidata completa; etapas0–2 e23figuras continuam abertas. Pausa adiada é incremento independente, ainda fora deste checkpoint.

### Call Center — intenção privada de pausa após chamada e ACW

- [x] Regra aprovada registrada: preservar a chamada e aguardar a conclusão explícita de todo ACW; vencimento e rascunho não liberam pausa.
- [x] Incremento preparado: intenção própria persistente/imutável, revisão específica, confirmação e retirada explícitas, recibo idempotente, aplicação pelo gerenciador nativo e revalidação de permissões/fila/catálogo. Sem publicação/comando PABX ou ACK fictício.
- [x] Regressões preparadas para pedido atrasado após retirada, concorrência real, revogação, unidades/contas distintas, privacidade, integridade e recarga do schema. Respostas privadas não entram no payload do supervisor nem na lista genérica de auditoria.
- [x] Conferência local leve: dez arquivos frontend (incluindo o TypeScript do Chrome) formatados, nove arquivos JS/Vue sem erros de ESLint; três avisos de chaves dinâmicas preexistentes no Supervisor foram conferidos na base2caaec5d;28 testes da proteção de migrations passaram. Timestamp193000 não colide com os341 arquivos do SHA2caaec5d.
- [ ] Executar a própria CI da intenção persistente: Rails, concorrência, schema, Vue, lint, assets e184Chrome (os176 anteriores mais dois percursos em quatro projetos). Não tratar testes preparados como aprovados.
- [ ] Histórico operacional detalhado, vínculo regra→versão de formulário/respostas privadas e automações por destino continuam pendentes. Nenhuma etapa/figura integral ou integração PABX foi declarada concluída.

### Call Center — biblioteca ACW com evidência nativa2caaec5d

- [x] CI44546602975/2caaec5d:1493Rails distintos+40recarga do schema,753Vue e176Chrome (44por projeto),0falhas/pendências/erros externos/skips/flaky. Lint e assets novos passaram;bootstrap15cards. Artefato14542154788,hashdfe9409d5391eccd330ac4e388a246630b4c3cf49baa7dbaabf587d1c1a56141;264capturas verificadas.
- [x] Biblioteca: criação, edição, versões imutáveis, prévia não persistida, histórico, filtros/paginação/remoção de filtros e negações foram exercitados em APIs/PostgreSQL/Chrome reais. Nenhuma ativação operacional ou publicação PABX.
- [x] Revisão visual: lista desktop claro/escuro, histórico desktop e prévia mobile escura legíveis. Duas capturas mobile da lista mostram carregamento após Limpar filtros; não são prova da lista carregada. Mantidas como evidência real.
- [ ] Correção de QA preparada para aguardar GET200,20registros e ausência do carregamento antes da captura; preserva as176combinações e asserções anteriores. Conferir novamente no próximo SHA.
- [ ] Pausa adiada persistente e supervisor delimitado por fila preparados, ainda sem execução nativa. Vínculo regra→versão/respostas privadas e automações permanecem pendentes.23figuras e etapas completas não são declaradas concluídas.

### Call Center — primeira CI da pausa adiada56bf0670

- [x] CI44554654749 preservada:48exemplos de recarga,47aprovados e1falha;0pendências/erros externos. Artefato14545627143,hashbc2a2f4fb2aeaa9a3e3437e8da65e3f2937b0e94de6d6c2db6a43c6f2a691e50. Instalação inicial e proteção de migrations passaram. Core/Vue/Chrome não executados por esse bloqueio.
- [x] Causa exata: a fixture de ciclo de conta ainda continha AgentStateEvents; a FK nativa impede excluí-la. A correção preserva e testa esse bloqueio específico, além de um caso separado de cascade do novo ledger em identidade sintética sem histórico. Limpeza dos fixtures de concorrência atua somente nos próprios eventos do banco CI exclusivo.
- [x]21infrações Ruby identificadas. Correções preparadas de alinhamento, nome de contexto e métodos pequenos para a precedência de pendências, filtro de origem e SQL; nenhuma regra/validação suprimida.
- [x] Guarda SQL executada permanece idêntica após separar os trechos para lint:hash349b86d7bcf55f8c0490ab558da96771de033c7b91ce0fcb8c6f025f97a964fb. Novo hash de fonte da migration não publicada:d1c6f59eb20a060c7720c9c9ca1e9654090ac111d23789c0a5ca9a8baa4ff3a4. Migrations históricas, schema-base e SQLs anteriores intactos;28testes da proteção passaram novamente.
- [ ] Reexecutar no novo SHA: recarga/ciclo, Rails, concorrência, Vue, lint, assets e184Chrome. Nenhuma aprovação nativa da pausa persistente foi presumida.

### Call Center — recarga aprovada e contrato HTTP nativo4defb4f2

- [x] CI44558193422 preservada:49/49na recarga do schema,1417exemplos no core (1415aprovados e2falhas de expectativa),0pendências/erros externos. Artefato14545689996,hashb99241b144d94571ae6f99bfd2b0c43465ca59b8caf8aba6e2f87479363c69c5. Concorrência/Vue/Chrome não executados.
- [x] Causa confirmada das duas falhas: testes novos esperavam400,mas OperationError define422como contrato nativo. Produto não alterado; expectativas corrigidas para422 com código invalid_deferred_pause, ausência de pedidos e de auditorias de criação. Não aceitar erro genérico ou gravação parcial.
- [x] Restantes8infrações de formatação corrigidas em preparação: chamada Ruby, heredocs SQL com squish e recuo. SQL executado continua idêntico (349b86d7...); fonte da migration não publicada6dff254f8838085a16cd2eb6b4e516d477b8d15c6cba09873e7020ae792c9db2.28testes da proteção passaram.
- [x] Leitura do schema confirmou também a FK nativa de DailyFact. Acrescentada limpeza somente dos indicadores da própria fixture no banco de concorrência exclusivo; não é código de retenção/exclusão do produto.
- [ ] Revalidar no próprio SHA: todos os gates e184Chrome. Pausa persistente, formulário operacional e23figuras não declarados concluídos.

### Call Center — backend da pausa aprovado; mensagem de erro65079ad9

- [x] CI44561456418/65079ad9:1592Rails distintos+49schema,0falhas/pendências/erros externos;90exemplos de concorrência incluídos no total.99cenários novos de pausa comprovados em7arquivos, não adicionais aos1592. Nenhuma nova infração Ruby.
- [x] Artefato14549573982 verificado,hash9c8d5aec19e249c9a0a5eabe61dbc20226f15c13df12061b8ba78573208dd404. Vue:780/781,1falha;0pendências. Assets e184Chrome não executados.
- [x] Causa confirmada nos logs: alerta recebido JUSTIFICATION_ERROR mais COMMON.REFRESH; esperado somente JUSTIFICATION_ERROR. Correção mantém a assertiva antiga exata e move a ação de atualização para fora do role=alert. Mensagem e botão continuam disponíveis sem alterar permissões ou envios.
- [x] Teste de recuperação reforçado: após falha de observação, apenas clique explícito atualiza o estado; alerta não contém botão; nenhuma escrita/repetição automática. Lint local dos2arquivos frontend passou sem erros/avisos.
- [ ] Revalidar o SHA com a correção visual e executar184Chrome/inspeção de capturas reais. O backend aprovado não equivale à homologação visual ou à conclusão das23figuras.
- [ ] Próximo vínculo operacional de formulários em preparação separada, sem ativação/API publicada; não integra este checkpoint de mensagem.

### Call Center — pausa no Chrome e revisão de escopo no modo legado

- [x] CI44567268084/0c57e345:1592Rails distintos+49schema,781Vue,lint,assets e bootstrap15cards aprovados;0falhas/pendências/erros externos nesses relatórios. Artefato14555426924,hashfef33069ef2f668304c4a28fdb0529278b96a825c2ad695103b90f60dc2d42ea verificado.
- [x] Chrome:180/184aprovados; os8percursos de pausa (aplicar somente apósACW e resposta perdida/repetição/retirada) passaram nos quatro projetos. Quatro falhas do mesmo teste de Limpar filtros: browserEndpoint não declarado nessa função. Correção mantém URL exata,GET200,20linhas,carregamento ausente e todos os184cenários. Diagnóstico TypeScript limitado reproduziu a variável ausente e aprovou a declaração corrigida; não substitui Chrome.
- [x] Quatro capturas reais da pausa inspecionadas: desktop claro/escuro,390px claro/escuro, incluindo confirmação incerta e retirada. API/PG sintéticos reais; nenhuma confirmaçãoPABX fictícia. A lista mobile carregada continua pendente da nova captura.
- [x] Revisão identificou risco adicional: catálogo compatível não obrigatório,sem fila/justificativa, mudança de unidade podia degradar motivo restrito para legado livre sem mudar a revisão global. Preparada impressão interna que vincula revisão e tipo de seleção, usada pela projeção privada e aplicação; não altera os hashes nativos nem SQL/história.
- [ ] Executar quatro novas regressões nativas: perda e ganho de motivo restrito, bloqueio ao completarACW e preservação do motivo livre realmente legado. Revalidar todos os gates e184Chrome no novoSHA. Não declarar aceite integral enquanto isso.
- [ ] Cinco arquivos de vínculo operacional de formulário permanecem em preparação separada, fora deste checkpoint e sem teste nativo/ativação. Histórico operacional detalhado, automações e dependênciasPABX continuam registrados.

### Call Center — pausa adiada com evidência completa0ddd5a4b

- [x] CI44576255569/0ddd5a4bb8702537dfdec2c6b7c34e554f491007:1596Rails distintos+49schema,781Vue,184Chrome(46porprojeto),0falhas/pendências/erros externos/skips/flaky. Lint,assets e bootstrap15cards aprovados. Os103casos da intenção persistente estão incluídos nos1596, não são uma soma adicional.
- [x] Artefato14561440082:40850127bytes,hash149bb9b20d40c6891c69159411c991e465d3deb2a6486614c4bbd0f52b8382ec.276capturas conferidas pelo manifesto nativo. Primeira transferência falhou no hash; uma nova leitura do mesmo arquivo conferiu tamanho,digest eCRC. Verificador original passou sem alterações; nenhum job repetido.
- [x] Seis capturas inspecionadas: biblioteca mobile claro/escuro agora carregada, pausa aplicada desktop escuro/mobile claro, confirmação incerta mobile escura e retirada desktop claro. Toda a regra de pausa aguarda chamada encerrada e conclusão explícita doACW; rascunho/tempo vencido não iniciam pausa.
- [x] Perda/ganho de seleção no catálogo compatível sem fila/justificativa agora exige revisão e redige os detalhes privados; motivo realmente legado permanece compatível. As quatro regressões adicionais passaram no backend nativo.
- [x] Checkoutb77ffe55 e os três hashes pendentes conferidos e preservados. Sem imagemDocker,GHCR,merge,deploy ou comandoPABX.0ddd5a4b é o checkpoint funcional validado.
- [ ] Continuidade iniciada em preparação separada: vínculo de formulário, versões e respostas privadas nativas. Ainda sem execução nativa/ativação; nova migration preparada fora dos arquivos admitidos exige revisão, testes e gate próprios. História operacional detalhada e demais requisitosWord continuam abertos;23figuras não concluídas.


### 19/11 — Formulários operacionais de ACW (preparado, validação pendente)

- Biblioteca existente vinculada por regra/versão exata; campos obrigatórios adicionais e configuração atômica.
- Estado privado subordinado à qualificação, origem histórica, rascunho tipado, HMAC e bloqueio de conclusão incompleta.
- Quinta migration 203000 revisada e pinada; quatro anteriores preservadas.
- Testes Rails/PG, concorrência, Vue e 192 Chrome preparados; ainda não registrar como aprovados.
- Legado e pausa após chamada + conclusão explícita preservados. Contrato PABX, automações e aceite integral das 23 figuras continuam abertos.

### 19/11 — Formulários operacionais: backend aprovado, correção de apresentação

- CI44607985893/SHA35a8fff3:1686Rails distintos (1509core,92concorrência,85corporativo),66reexecuções de recarga do schema e817Vue; zero falhas/pendências/erros externos. Compatibilidade legada,guards de storage/migrations e lint Ruby sem novas infrações aprovados.
- Artefato14572449611 verificado por SHA-256:90bbc255fd9362bb581d4a1d62cb7e18e5fba105b83115f4937565268fd44cd8. Esse resultado não comprova assets ou Chrome: o lint frontend interrompeu a execução antes dessas etapas.
- Correção pontual: checkbox com rótulo associado explicitamente e formatação válida; nenhuma regra desativada. Checagem estática somente leitura:18arquivos,zero erros.
- Corrigido indicador de rascunho salvo que tratava objeto vazio como conteúdo. Cinco cenários novos distinguem ausência de conteúdo de respostas persistidas false/zero;192Chrome mantidos, com conferência do indicador antes/depois de salvar.
- Pendente: validar o novo SHA,compilar assets e homologar192Chrome nos quatro projetos. Formulários operacionais e23figuras ainda não declarados concluídos. Sem produção,PABX,imagem,merge ou deploy.

### 19/11 — Vínculo operacional de formulários aprovado2a0cde0c

- CI44614231287/SHA2a0cde0c9ee012cd807b1cbca6cffd508898e47a:1686Rails distintos,66reexecuções schema,822Vue,192Chrome(48em cada projeto),zero falhas,pendências,skips ouflaky. Lints,assets e bootstrap15cards aprovados.
- Artefato14575213612:41800945bytes,SHA-2565bae1770a1aec3823ef586b9a7a7f49d2f8fe68c94ad7c4357d6a136f0ca53a3.284capturas verificadas por hash;8novas inspecionadas individualmente: vínculo/obrigatoriedade e formulário/rascunho,desktop1440 ecelular390,claro/escuro.
- Comprovados versão exata imutável,precedência nativa,false/zero,persistência,negação por conta/unidade/autoridade,conflitos e pausa aguardando conclusão explícita. Metadados privados não expostos aos demais agentes/gestores. Nenhum comando ou confirmaçãoPABX inventado.
- Etapas/23figuras permanecem abertas. Próximo incremento:histórico operacional de estados/pausas com consulta nativa e escopo atual,sem duplicar auditoria de configuração.

### 19/11 — Histórico operacional de estados e pausas (em validação)

- Consulta nova somente leitura reutiliza AgentStateEvent,AccessScope,OrganizationalScope e autoridade control? nativa revalidada em transação;sem cadastro paralelo ou grants.
- Popup no catálogo existente,em português,com período de até31dias,fuso da conta,nome do agente,estado,fila,paginação20/100 e remoção de filtros. Histórico de configuração permanece separado e preservado.
- Projeção mínima sem razões livres,justificativas,formulários,comandos,identificadores externos ou metadados brutos. Eventos sem fila são negados à cobertura corporativa restrita;vínculos de outra conta são excluídos. Não inventa unidade histórica ausente nem confirmação atualPABX.
- Escopo de filas é o atual;datas/nome do usuário não constituem um cadastro histórico de unidade ou nome. Estado em aberto usa a observação da consulta para duração e não é encerrado por ela.
- Testes nativos de filtros,paginação,timezone,negação e isolamento preparados;Vue inclui trocas de conta/perfil,respostas tardias,erro e tentativa explícita. Um percurso Chrome completo acrescentado aos192anteriores:196esperados.
- Checagem estática dos7arquivos frontend:zero erros/avisos. Aprovação Rails/Vue/Chrome ainda pendente;nenhuma figura integral ou homologação externa declarada.

### 19/11 — Histórico: correção dos contratos reais da primeira rodada

- CI44630413378/c81911c7:1530exemplos core,1525aprovados e5falhas;66/66schema;sem pendências/erros externos.16infraçõesRuby novas. Artefato14581358183/SHA-256052a5e51581da80e8ac5d9c47ae75fa63d10937df5f361f1ce151d7256788c2f verificado.
- Causas confirmadas:3expectativas de negação devem respeitar401nativo;FKcomposta rejeita vínculo estrangeiro criado pelo teste;travel_to remove microssegundos e altera floor da duração. Correções mantêm assertivas exatas,usam savepoints para provar ambas asFKs e repetem o padrão ceil já utilizado nos testes nativos de estado.
- Route nova movida a escopo aditivo pequeno,sem expandir bloco existente além do limite;Array.new e alinhamentoRuby corrigidos. Nenhuma exclusão de lint,SQL ou permissão alterada.
- Matriz reconciliada com evidência2a0cde0c para figuras7/8/9/12,preservando os campos anteriores em snapshot histórico. Integração completa das23figuras segue aberta.
- Próximo gate precisa aprovar backend,Vue,lint,assets e196Chrome;sem reuso de resultados anteriores como homologação do histórico.

### 19/11 — Histórico:backend1707aprovado;teste de tradução e Hoya

- CI44632748080/33fb5eaf:1707Rails distintos(1530core,92concorrência,85corporativo),66reexecuções schema e nenhuma nova infraçãoRuby;zero falhas/pendências/erros externos no backend. Artefato14584991222/SHA-256ab6ab9d3464177927434d289c5a02480e99658280fd5501f39c1878d51fee088 verificado.
- Vue835/836:uma falha confirmada no stub de tradução do teste novo,que omitira parâmetros de interpolação. Correção mantém chave e valores,sem remover assertivas de agente/estado/fuso. Produto não alterado por essa correção;Chrome eassets ainda não executados nessa rodada.
- Novo percurso preparado com o componente HoyaInboxWorkspace inteiro,Pinia/Vuex com identidade nativa e APIsRails locais reais:formulário versionado,obrigatoriedade,false/zero,salvar,recarregar,concluir e confirmar persistência. Softphone não inicializado,HTTP externo bloqueado antes da rede,nenhum comando aoPABX.
- Quatro percursos novos(um por projeto)acrescentados aos196anteriores:200Chrome obrigatórios. Não equivale à aplicação implantada inteira,conversaWhatsApp real ou homologaçãoSIP/PABX. A nova compilação permanece exclusiva no runner isolado.
- Lint estático dos quatro arquivos frontend preparados:zero erros/avisos. Aguardar o próximo SHA nativo antes de declarar o histórico ou o Hoya homologados.23figuras seguem abertas.

### 19/11 — Chrome real do histórico e Hoya:192/200,correções finais necessárias

- CI44636656581/3456fbe7:1707Rails distintos,66schema,836Vue,lints,assets reais ebootstrap15cards aprovados. Chrome192/200;8falhas,0skips/flaky/erros externos. As192identidades aprovadas correspondem exatamente ao conjunto2a0cde0c,reexecutado no novoSHA.
- Causas confirmadas em4projetos cada:aguardava401na descoberta administrativa que corretamente permite200comcontrol=false;leitura final doHoya semcall_session_id retornou422após o fluxo efetivamente completar. Corrigidos somente os contratos de teste;histórico protegido continua401 e fila externa404.
- Artefato14586662951,43535321bytes,SHA-256e339cfe18499e9ebebc172ac0a6242ff579bdc1b1e08cf13c5b20aabfcad6430,CRCconferido.8capturas novas inspecionadas individualmente. Não são homologação integral porque os testes falharam.
- Mobile:histórico ocupava quase todo o popup com filtros;agora recolhíveis comHTMLnativo,sem retirar campos e com abertura/fechamento explícitos noChrome. FixtureHoya usa altura finitah-screen,já compilada peloCSSnativo,sem alterarTailwindglobal ou mascarar CSSdo produto.
-200cenários mantidos. Revalidar o próprio novoSHA e os quatro temas/tamanhos;nenhum gate reduzido,nenhumDocker/PABXreal,mergeoudeploy.23figuras continuam abertas.


### 19/11 — Catálogo administrativo de encerramentos preparado

- Reutiliza a política/API/auditoria nativa de ACW;sem nova migration,grant,cadastro paralelo ou ativação externa.
- Nome,código,categoria,descrição,ordem,status,versão,CAS,desativação sem apagar histórico e opções nomeadas no editor de regras.
- Popup com filtros,paginação10/100,erro visível,conflito revisado,descarte explícito e perda de autoridade sem retenção de dados.
- Registros v1 e versões/respostas do atendimento já capturado são preservados. Ausência do catálogo mantém exatamente a revisão legada.
- Testes Rails/Vue e um novo percurso Chrome por projeto preparados:204Chrome exigidos,sem retirar os200anteriores.
- Validação do novo incremento ainda pendente. Obrigatoriedade por fila,labels operacionais congelados e automações por destino permanecem pendentes das figuras9/10.


### 19/11 — Histórico/Hoya:200Chrome aprovados;manifesto final bloqueado por indentação

- CI44644260127/b11f3131:1707Rails distintos,66reexecuções schema,836Vue,200Chrome(50porprojeto),lints,assets ebootstrap15cards aprovados. Zero falhas,pendências,skips,flaky ou erros externos nos relatórios desses testes.
- O job final falhou depois de200passed:IndentationError na asserção de contagem do Python que gera o manifesto. O manifesto produtor ficou ausente;CI NÃO aprovada integralmente. Não criar manifesto fictício nem substituir o resultado agregado por sucesso.
- ZIP14591250055,42606531bytes,SHA-256f3af69eb72e740747f0626b4abb17afcdbf5e1fe9bf57418288d80c128843c3a eCRC verificados.292PNGs noZIP;8capturas de histórico/Hoya inspecionadas nos4projetos,com hashes derivados do arquivo íntegro. Não equivalem a um manifesto de aceite produzido pelo runner.
- Correção mínima de recuo preserva todas as assertivas. Novo compilador estático dos2blocos Python,sem executá-los,tem7regressões aprovadas incluindo a reprodução exata de unexpectedindent. Executa antes das dependências pesadas para evitar repetição dessa falha.
- Próximo checkpoint inclui o catálogo administrativo e exige204Chrome,os testes nativos afetados e manifesto íntegro;nenhumgate é dispensado.23figuras permanecem abertas.


### 19/11 — Catálogo:primeira rodada nativa e correção dos contratos de entrada

- CI44651345480/f89707d5:1566core,4falhas;66/66schema,0pendências/erros externos.8novas infrações de layout Ruby. Frontend/Chrome não executados. Artefato14590544888/SHA-25669fcfa73b033030441c18d57e0a7bc849c5aa345e5b8aaa3995cdc9dad29841a verificado;coletor estrito recusou uma dupla de descrições lógicas iguais,sem descartar registros.
- Duas preparações de teste enviavam revisão antiga e um hash usava ordem bruta de JSONB. Agora usa token HTTP real e vetor literal v1 de seis campos. Snapshot/formulários/respostas já iniciados continuam conferidos integralmente.
- Falha real:[null] era normalizado pelo Rails para[]antes do domínio. O novo DTO lê somente esse campo do JSON comActiveSupport,limite1MiB,sem alterar parsing global,autoridade ou mass assignment. Null/false e combinações com entrada válida devem continuar rejeitados atomicamente.
- Nomes dos casos agora distinguem os valores;verificador de identidades permanece estrito. Mais3cenários backend sobre null misto e substituto por query.204Chrome mantidos;nenhum teste desabilitado.
- Regra de negócio aprovada:filas selecionadas exigem motivo cadastrado,e chamadas iniciadas preservam a política anterior. Implementação operacional desse complemento ainda pendente,sem ativação em contas reais.

- [ ] **CC-ENDING-REASON-LINT-20261120:** CI `44654884502` aprovou 1.746 exemplos Rails distintos, 66 reexecuções de recarga de schema e 856 testes Vue. Uma infração Style/StringConcatenation em um teste bloqueou assets/Chrome. Correção apenas de interpolação; os 204 cenários Chrome continuam obrigatórios. A obrigatoriedade por fila está aprovada, mas sua implementação em andamento não integra este checkpoint.

- [ ] **CC-ENDING-REQUIRED-QUEUES-20261120:** Implementar a decisão aprovada da figura 9 com versão imutável por chamada, seleção e confirmação de filas, exigência nativa e SQL, contexto próprio no Hoya e preservação de chamadas antigas. ADR `docs/adr/call-center-ending-reason-call-versions-20261120.md`. Novo incremento preparado; testes nativos e 208 cenários Chrome ainda pendentes. Sem ativação real ou comandos PABX.

### 20/11 — Obrigatoriedade por fila: preparação nativa corrigida

- Catálogo administrativo anterior efetivamente validado no SHA a0cd67f4/CI44659483934:1.746Rails distintos,66reexecuções schema,856Vue,204Chrome e296capturas com hashes verificados. Essa evidência não cobre a nova exigência por fila.
- CI44667891699/267c8d17:instalação e recarga de schema executadas;13dos79exemplos de recarga falharam antes das assertivas porque o fixture chamou Current.set, inexistente no módulo nativo.66casos anteriores passaram. Cinco infrações Ruby restantes;core/Vue/Chrome não executados.
- Correção usa Current.user com restauração em ensure somente no fixture/seed sintéticos. Preserva o reconciliador nativo de eventos atrasados separando horário operacional corrigível e captura imutável da política. Regressões adicionais de SQL/upgrade preparadas,sem alteração das cinco migrations anteriores.
-36testes estáticos do gate aprovados:seis migrations exatas,dois SQLs com hashes independentes,ausência/mutação/retroatividade rejeitadas. Exigir nova CI nativa,208Chrome e manifesto íntegro no próprio SHA;nenhumPABXreal,deployoupublicação.

- CI44670523987/c6447b02:81/81recarga aprovados,inclusive upgrade populado,idempotência,cabeçalho inválido e histórico. Core1619exemplos,4falhas,0pendências/erros externos;as quatro compartilham encerramento sintético10segundos no futuro,rejeitado pelo CHECKcronológico nativo. Corrigir somente a linha do tempo do fixture,não oCHECK.5novosachadosRuby;os5anteriores foram resolvidos. Vue/Chrome não executados. ZIP14599529621/SHA-25613eaa6e719342d8681c98e11e7df549ff53b54f01805d623258c0524af878750 preservado.

###20/11 — Encerramentos nativos aprovados; autenticação atual de participantes preparada

- CI44672804599/722bee5a:1.798Rails distintos(1.619core,94concorrência,85corporativos),81reexecuções schema e869Vue aprovados,com0falhas/pendências/erros externos.4infrações somente de convençãoRSpec no teste novo bloquearam assets/Chrome. Corrigidas por renomeação revisada e described_class;as7assertivas e o histórico foram preservados. Artefato14601452894/SHA-256bc0bfae765abe6344d73fd74c1b923568882c2779f2e0aa385671188ca0eba9e verificado. Não declarar CI integralmente aprovada.
- Nova lacuna concreta das figuras3/12:um grant elegível remanescente podia permitir vínculo de usuário não autenticável. API/opções agora revalidam o User nativo;desativação segura continua disponível,sem mudar grants. O próprio ator é recarregado após espera dos locks.4testes HTTP,3corridas PostgreSQL,1Vue e4novosChrome preparados;212Chrome exigidos,sem retirar os208anteriores. ADR20261120-call-center-current-membership-authentication.md. Sem execução nativa ainda para esse complemento.

### 20/11 — Autenticação do gestor após lock de permissões

- Correção independente preparada em `AccessAuthorization#authorize!`: recarregar o User e exigir autenticação ativa antes das regras nativas de concessão.
- Um teste de objeto desatualizado e dois testes PostgreSQL concorrentes preparados, cobrindo autorizações individuais e de equipe sem alterar grants.
- ADR: `docs/adr/20261120-call-center-access-actor-authentication.md`. Este complemento é preparado neste incremento e ainda precisa de testes nativos próprios; não integra a CI de `76c37bbe`.

- CI `44676273362` / `76c37bbe`: 1.805 Rails distintos (1.623 core, 97 concorrência, 85 corporativos), 81 reexecuções de schema e 870 Vue aprovados, com zero falhas, pendências ou erros externos. Restaram quatro infrações de layout em três locais dos novos specs de usuários: recuo da chave interna, argumentos e linha vazia final. As convenções do spec de eventos foram corrigidas. Assets/Chrome não executados; CI continua reprovada. Artefato `14602728856`, SHA-256 `67eb015954e17b2738db9adad4a6ea9dca45a6516dfef716bfe40482d8395413`, verificado. Corrigir somente whitespace e validar o complemento de autenticação do gestor no próximo SHA; 212 Chrome continuam obrigatórios.

### 20/11 — Origem da correspondência telefônica

- [ ] **CC-PHONE-CANDIDATE-PROVENANCE-20261120:** Campo aditivo identity_source e aviso na tela para candidato único ainda sem vínculo nativo. Preservar status legado, filtros, ContactDirectory e call.contact_id nas escritas; painel360doHoya exige vínculo nativo,sem promover candidato. Cinco regressões Vue e ampliação do Chrome nativo nas quatro combinações preparados; lint direcionado aprovado, Rails/Vue/Chrome ainda pendentes no novo SHA. ADR20261120-call-center-phone-candidate-provenance.md. Não integra a CI86c4ad53 em andamento e não conclui a figura21.

### 20/11 — Aceite nativo dos encerramentos e da autenticação atual

- [x] **CC-ENDING-REQUIRED-QUEUES-20261120 / CC-CURRENT-MEMBERSHIP-AUTH / CC-GRANT-ACTOR-AUTH:** SHA86c4ad53,CI44679530987 com1.808Rails distintos,81recargas,870Vue e212Chrome aprovados;zero falhas/pendências/erros externos/ignorados/flaky.15cards no probe,308capturas com hashes verificados e12revisadas em1440/390,claro/escuro. Artefato14606540165/SHA-256d174620ae05e9ce122ab38a3c77490d7ab0c8565db845618299d7afeb555b8f8. Relatório docs/jrc_contact_center/required_ending_queues_verified_20261120.json. Não ativado em contas reais;sem aceite integral das23figuras.
- [ ] Seguimento visual identificado em evidência real:exibir nomes autorizados nos chips de filas selecionadas;alinhar a cor da barra nativa ao estado excedido doACW,sem alterar prazos/relógios.
- Próximo incremento já preparado:origem do candidato telefônico e projeção360doHoya somente com vínculo da chamada. A evidência86não comprova essa alteração posterior.

### 20/11 — Seguimento visual comprovado por capturas

- [ ] **CC-ENDING-QUEUE-NAMES-ACW-PAINT:** Preparados nomes autorizados das filas selecionadas fora do catálogo/revisão e cor da barra nativa conforme estado real doACW. Um novo Rails,assertivas de acesso negado,cincoVue e ampliação do Chrome existente nos quatro projetos;212cenários preservados. Lint direcionado sem erros;execução nativa pendente. ADR20261120-call-center-ending-queue-labels-and-acw-paint.md. Não integra oSHA50d26506 emCI;sem migrações ou alteração de regras.

### 20/11 — Contexto telefônico validado

- [x] **CC-PHONE-CANDIDATE-PROVENANCE-20261120:** SHA50d26506,CI44685351828:1.808Rails distintos,81recargas,875Vue,212Chrome;zero falhas/pendências/erros externos/ignorados/flaky.316capturas com hashes conferidos e8novas revisadas. Aviso real e360doHoya bloqueado sem vínculo;fluxo do Cadastro Mestre vinculado continua válido,sem autoassociação pelo telefone. Artefato14608219003,SHA-25691f07fbb27ea87c70bceb05056177ff5d9ab33d2d656c6b1bb7166e5179c3b9f. Relatório docs/jrc_contact_center/phone_candidate_provenance_verified_20261120.json. A figura21 e as23referências continuam parciais.
- Próximo incremento preparado:nome autorizado da fila selecionada e barraACW conforme prazo real;13arquivos de código/testes/documentação com lint estático sem erros,sem migrar ou alterar regras. Exigir CI própria e212Chrome.

### Call Center — 20/11/2026 — origem de equipe

- [x] Decisão: inativar somente a origem da equipe no Call Center; preservar vínculos e demais módulos.
- [x] Preparar estado local, autorização/cobertura atual e proposta, auditoria e confirmação da última elegibilidade em fila.
- [ ] Executar os testes nativos e conferir Chrome deste incremento antes de aceitar a alteração.
- [ ] Confirmar a pintura real da barra ACW: captura de 17d6536a ainda verde; accent-color isolado não era evidência suficiente.
- [ ] Implementar biblioteca institucional por unidade conforme decisão aprovada; não misturar gravações de chamadas.

#### Evidência intermediária 075d60b7

Rails: 1.847 exemplos distintos aprovados e90 reexecuções após recarga. Incremento não aceito: um mock Vue sem interpolação e15 infrações Ruby bloquearam assets/Chrome. Correções preparadas sem reduzir asserções, regras ou autoridade. A conferência da pintura ACW real continua obrigatória. Biblioteca por unidade segue em preparação separada, sem rota, banco ou operação ativa.

### 20/11 — Pastas institucionais por unidade (fundação)

- [x] Decisão por unidade nativa e cobertura atual; não é catálogo de gravações de chamadas.
- [x] Preparar pastas, hierarquia, revisão obrigatória, auditoria, filtros e popup, sem grants, duplicação do Help Center ou chamada ao fornecedor.
- [x] Quarenta verificações leves do gate de oito migrations e sete testes do compilador de workflow aprovados; novo componente/transportes sem erros de lint.
- [ ] Executar Rails/Vue, concorrência e os quatro cenários Chrome adicionais (220 totais) no próximo SHA. Nenhum resultado de mocks substitui a prova de banco e navegador.
- [ ] Implementar arquivos privados, versões, scanner, player e vínculos verificáveis; figuras5/6/16 continuam parciais. TTS/publicação/ACK aguardam contratos reais.
- [ ] Mostrar origem da equipe e pasta como recursos da auditoria existente; conferir filtros/isolamento/histórico nativamente.

### 20/11 — Aceite da origem de equipe e pintura ACW

- [x] **CC-TEAM-SOURCE-ACTIVITY / CC-ENDING-QUEUE-NAMES-ACW-PAINT:** e9e364ec/CI44709382400:1848Rails distintos,90recargas,890Vue,216Chrome,328capturas verificadas;zero falhas/pendências/erros externos/flaky/ignorados.Confirmação do gestor e pintura real revisadas em1440/390 claro/escuro; artefato14619566711/SHA-256304d0afed8f869a8a9d6cad1d3b0e2c660473d7b7d51c06a3a201ea4c1903cae.
- [ ] Seguimento textual: reutilizar TEAM_ALLOWED no popup da equipe e revalidar no próximo SHA. Biblioteca institucional permanece fundação preparada, não aceita por esse run.

### 20/11 — Primeiro gate nativo das pastas

- ce34ac15/CI44716460983:1883Rails distintos(1692core+106concorrência+85corporativos),101recargas e911Vue aprovados;lintfrontend sem erros. Quatro apontamentosRuby bloqueiam assets/Chrome. Corrigidos o filtro extraído sem mudança semântica, a posição da única rota aditiva no escopo existente e o alinhamento da mesma fixture. Nenhuma migration/SQL/permissão/configuração de lint alterada. Artefato14620304502/SHA-25619e0ebb0129f7ec868ea8f57828e02b8855d2a499679e27b93ef49c8c077c106 verificado. Exigir novo gate e220Chrome antes de aceitar.

### 20/11 — Checagem de pendências do card Áudios

- 0dc2c080/CI44720588860:1883Rails distintos,101recargas,911Vue,lint e assets reais aprovados. Chrome216/220: quatro falhas na checagem genérica do card Áudios, cuja organização de pastas já tem aviso específico de arquivos/Nico/publicação pendentes. Recuperados artefato14624389798/SHA-2562bd6bca282f86994e043ce761a730725dca1d77d4ffe1ba4d1c4202dcc5edcd5 e capturas reais. Corrigir a acessibilidade do aviso e exigir seu texto integral mais ausência de controles de upload/player/publicação; manter as checagens dos outros cards. Não aceitar o incremento sem220/220 no novo SHA.

### 20/11 — Aceite da fundação de pastas por unidade

- [x] fa43cbf7/CI44729757403:1883Rails distintos,101recargas,911Vue e220Chrome(55por projeto) aprovados;336capturas com hashes verificados e8amostras efetivamente abertas(1440/390,claro/escuro). Artefato14630025679/SHA-2562688543b2412ae6dbaa7c1203a2c1a7b50b24d5d165206538bb56e1770e18eb2. Cadastro/revisão/movimentação de pastas, filtros/paginação e isolamento nativos validados. Nenhum arquivo de áudio/versão/player foi aceito como concluído.
- [x] Caminho completo de ancestrais, nome de120caracteres em390px e limpeza após401 validados em7dfccc8f/CI44738873504:1890Rails distintos,101recargas,918Vue e220Chrome;340hashes de capturas e8imagens realmente revisadas. Artefato14632969101/SHA-2569a322d5bc205f8abe913eca93a56a06bc21cc4061045023af2628b2d090e59c3. Recebimento de arquivos/versões permanece incremento posterior, sem aceite nativo ainda.
- [ ] Arquivos/versões permanecem preparação separada e incompleta, fora deste checkpoint de navegação; sem nova migration, API ou dependência publicada para esses arquivos.

### 20/11 — Recebimento privado e versões de áudios (candidata ainda não homologada)

- [ ] APIs/UI de recebimento privado, edição/movimentação e histórico preparados; CAS/idempotência e guards de bytes/attachments. Migration20261120120000 aditiva, sem alterar as oito anteriores; schema/SQL fixados por hashes e upgrade/reload/tamper cases preparados. Exigir nova CI nativa no próprio SHA.
- [ ] Quatro Chrome novos, mantendo os220 anteriores: arquivo inválido/válido,6registros reais/página5, persistência/versões, acesso negado e temas390/1440. Stubs Vue e48checks leves do gate não substituem esta prova.
- [ ] Codec/scanner/metadados/player, gravação, Nico, vínculos e layout completo ainda pendentes. Todos os novos recibos são privados e não verificados; não aceitar as figuras6/16 nem todas23 como concluídas.

- [ ] Recebimento privado9b8: instalação nova aprovada; recarga113/114 e lint57infrações novas bloquearam a CI44759123101. Correção CR/LF sem relaxar fingerprint, JSON explícito e lint preparada; teste PostgreSQL real e224Chrome continuam obrigatórios. Ver audio_file_schema_reload_correction_20261120.json.

- [ ] Recebimento privado5c4b/CI44763568917:114/115recargas, novo casoCR/LF aprovado, lint57→1. Casts explícitos (mesmo conjunto permitido) e21pares PostgreSQL, alinhamento final e vetoresfresh/reload preparados; aprovação dos uploads e224Chrome ainda pendente.

- [x] Schema privado5e8b:116recargas aprovadas, vetoresfresh/reloadidênticos, lintRuby0novasinfrações. Não equivale ao aceite dos uploads.
- [ ] Core5e8b:1751/1753passaram;2falhas de transporteHTTP corrigidas nafixtureRackmultipart, comasserção adicional. Manter gates restantes e224Chrome obrigatórios; nenhuma imagem/publicação/deploy.

- [x] Backendbfc1:1947Railsdistintos,116recargas separadas, vetores schemaexatos e lintRuby0. IncluiHTTPmultipartreal, SQLorigem/imutabilidade, concorrência e regressões corporativas.
- [ ] Vuebfc1:962/964, duas expectativas booleanas de arquivo0/101bytes falharamnull≠false. PredicateBoolean corrigido, asserções mantidas, lintlocal1arquivo0infrações; CIe224Chrome pendentes.

- 2026-11-20 — Call Center: recebimentos privados e versões validados no SHA `82e330c8` (CI `44776659369`): 1.947 exemplos Rails distintos, 116 de recarga separados, 964 Vue, 224 Chrome; 348 hashes PNG e oito capturas revisadas. Arquivos continuam bloqueados para reprodução/publicação. Preparado o incremento aditivo de observações técnicas por versão, com scanner nativo reutilizado, decodificação limitada, histórico/API/UI, idempotência e testes de concorrência. Migration 10 e este incremento ainda aguardam execução nativa; as nove migrations anteriores permanecem preservadas. Figuras 6/16 e conjunto das 23 referências continuam parciais.

- 2026-11-20 — O checkpoint de inspeções `89441261` ficou bloqueado na prontidão do scanner sintético (CI `44788906642`), antes de migrations ou testes da aplicação. APT/identidade passaram. A saída interna não foi arquivada; preparado ajuste mínimo de observabilidade para preservar o startup em `/tmp/call-center-*.txt`, sem ampliar prazo ou aceitar falso resultado. O incremento continua não homologado.

- 2026-11-20 — O diagnóstico `d8d109b8` (CI `44790171557`) preservou a causa real: diretório CA CVD ausente. Preparada correção com certificado público oficial da tag assinada ClamAV 1.5.4, SHA-256 fixado e confiança isolada por processo; sem alterar certificados do sistema, verificações de assinaturas, prazos, migrations ou políticas. Nova validação nativa permanece obrigatória.

- 2026-11-20 — CI `44792107487` / `3b20ccc0`: preparação real do ClamAV/CA passou; 129/130 exemplos da recarga passaram, incluindo os seis casos nativos da migration de inspeções. Fingerprint original dos arquivos preservado. Corrigida a preparação da mutação do teste de imutabilidade e preparadas correções para 27 infrações Ruby, sem exceções ou redução dos guardas. Validação integral do novo SHA ainda obrigatória; byte reader futuro permanece fora deste checkpoint.

- 2026-11-20 — Preparada prévia/download autenticados por versão e inspeção atual, com dupla reautorização nativa e hashes de armazenamento/buffer/browser. Player sem autoplay e URL temporária revogável; sete cenários HTTP, seis de serviço, contratos Vue e quatro Chrome adicionais preparados. Nenhum aceite nativo ainda; exigir 232 Chrome no próprio SHA e preservar a validação pendente de codec antes da persistência final.

- 2026-11-20 — CI44796979099/53e5743f:130/130recargas e1818/1821core; três falhas no caminho WAV positivo. MP3/OGG/MP4 nativos passaram. Lint27→1 (linha152/150). Preparada prova direta dePCM pelo muxerhash, sem aceitar fluxo vazio, e diagnóstico nativo comparativo; nenhuma duração ou segurança inventada. Incremento de bytes/UI permanece separado e não aceito.

- 2026-11-20 — Inspeções técnicas aceitas em `c276759e`/CI44801034652:2022Rails distintos,130recargas separadas,974Vue e228Chrome(57/projeto),zero falhas/pendências/erros/flaky/ignorados,lintRuby0 eCSS/bootstrap15cards reais. Artefato14666236517/SHA-2560f8f11ff01fd506eafef969c64f2e33264f736e9f72a46aa2dc744fc8cc5d7ca;352hashesPNG e8capturas abertas. CausaWAV comprovada: progressofinal0 apesar de250ms reais; hashPCM bateu nas amostras independentes. Scanner real usa apenas base sintética, sem prova de malware em produção.

- [ ] Próximo incremento preparado: prévia/download autenticados e reauditados, inspeção/versão/hash exatos, reautorização apósIO e em cada download, ciclo deURL privada/perfil, falta de arquivo e falha da auditoria. Nove casos de serviço de leitura,noveHTTP,contratosVue e232Chrome previstos; nenhuma execução nativa desse código ainda. Árvore/tabela,usos,codec antes doSave,Nico e demais critérios permanecem abertos.

- [ ] **CC-AUDIO-ADMISSION-20261120:** Validar scanner e codec antes da versão final (Word Figura 6, §0158), gravar observação inicial/auditoria atomicamente e preservar recibos legados. Implementação e testes preparados; validação nativa/Chrome pendente. Ver `docs/jrc_contact_center/audio_admission_prepared_20261120.json`.

- [ ] **CC-AUDIO-WORD-LAYOUT-20261120:** Figuras 6/16: navegação de pastas contida, tabela nativa e painel de detalhes reautorizados preparados. Preservadas edição/movimentação, substituição, histórico e prévia exata. Vue e Chrome reais pendentes; árvore completa, vínculos e ações adicionais continuam abertos. Ver `docs/jrc_contact_center/audio_library_layout_prepared_20261120.json`.

- [ ] **CC-AUDIO-DURATION-20261120:** Duração real da observação atual na lista e nos detalhes, sem zero fictício ou reaproveitamento de inspeção antiga. Consulta em lote e atualização por identidade exata preparadas; testes nativos/Vue/232 Chrome pendentes. Ver `docs/jrc_contact_center/audio_verified_duration_prepared_20261120.json`.

- **Evidência parcial `1d11a7bf` / CI `44819662149`:** 2.060 Rails distintos e131 recarga aprovados; Vue999/1.000 com um índice de argumento incorreto no teste; quatro convenções RSpec restantes corrigidas no incremento seguinte. Assets/232Chrome não executaram. Não representa aceite do layout ou de todas as23figuras. Ver `docs/jrc_contact_center/audio_admission_backend_verified_20261120.json`.

- [ ] **CC-AUDIO-TREE-20261120:** Expansão de subpastas por API nativa, paginação limitada e limpeza de respostas atrasadas/perda de acesso preparadas.14Vue e os232Chrome ampliados ainda pendentes; não representa aceite das23figuras. Ver `docs/jrc_contact_center/audio_folder_tree_prepared_20261120.json`.

- **Evidência parcial `26867ce7` / CI `44826071664`:** 2.066 Rails distintos e131recargas aprovados; duração/consulta em lote nativas aprovadas. Vue1.010/1.011 e uma convenção de alinhamento Ruby bloquearam assets/Chrome. Correções mantêm inspeção atual indisponível, histórico antigo e ausência de prévia. Ver `docs/jrc_contact_center/audio_duration_backend_verified_20261120.json`.

- [ ] **CC-AUDIO-CAPTURE-20261120:** Gravação institucional no editor existente preparada: início explícito, recursos da sessão, remux nativo, prévia local e recebimento privado com origem por versão.12HTTP,25Vue e236Chrome pendentes; sem microfone físico, endpoint novo, migration ou comandos PABX. Nico permanece integração pendente. Ver `docs/jrc_contact_center/audio_browser_capture_prepared_20261120.json`.

- **Evidência parcial `faf35daa` / CI `44830541470`:** 2.066 Rails distintos,131recargas e1.025Vue aprovados, incluindo14novos de árvore e correção do histórico. Lintfrontend aprovado; uma coluna Ruby ainda bloqueou assets/Chrome, agora medida e alinhada exatamente. Ver `docs/jrc_contact_center/audio_folder_tree_backend_verified_20261120.json`.

- [ ] **CC-AUDIO-FILTERS-20261120:** Filtros de origem/formato da versão atual na relação nativa autorizada, antes da busca/contagem/paginação. Rota, recarga e remoção preservam a unidade;10HTTP,4Vue e236Chrome ampliados pendentes. Usos/status operacional continuam abertos. Ver `docs/jrc_contact_center/audio_current_filters_prepared_20261120.json`.

- **Evidência parcial `ca831c77` / CI `44834724720`:** 2.078 Rails distintos,131recargas e1.050Vue aprovados, incluindo12HTTP/25Vue de gravação. Alinhamento resolvido; dois limites ABC bloquearam assets/236Chrome. Preparada separação sem mudança funcional de validação e recibo, sem exceções de lint. Ver `docs/jrc_contact_center/audio_capture_backend_verified_20261120.json`.

- **Evidência parcial `fb0fcbd2` / CI `44838925096`:** 2.088 Rails distintos,131recargas e1.054Vue aprovados. Dez HTTP/quatro Vue de filtros passaram; os dois ABC anteriores foram resolvidos. Index26,94/26 ainda bloqueou assets/236Chrome, com extração privada equivalente preparada. Ver `docs/jrc_contact_center/audio_filters_backend_verified_20261120.json`.

- **Evidência parcial `8348dabe` / CI `44843469401`:** 2.088 Rails distintos,131recargas,1.054Vue, lint e assets novos aprovados; Chrome228/236, com4expectativas de aviso antigo e4recebimentos de captura422. Prévia local comprovada nos4perfis, salvamento ainda não. Preparadas normalização MIME Opus identificada por bytes,5regressões nativas e correção de legibilidade observada;236Chrome e políticas mantidos. Ver `docs/jrc_contact_center/audio_browser_chrome_failure_20261120.json`.

- **Evidência parcial `e6311213` / CI `44851946596`:** 2.093 Rails distintos,131recargas e1.054Vue aprovados; cinco novos casos Opus nativos confirmados individualmente. Dois alinhamentos de hash nos testes bloquearam assets/236Chrome. Correção limitada a quatro espaços, com reconstrução exata do hash anterior; sem alterar asserções, MIME, scanner ou permissões. Ver `docs/jrc_contact_center/audio_opus_native_verified_20261120.json`.

- **Evidência parcial `9da5f3e8` / CI `44854936459`:** 2.093 Rails distintos,131recargas,1.054Vue, lintRuby/frontend, assets e bootstrap aprovados; Chrome232/236(58/projeto). Gravação real sintética chegou a201, inspeção, hash do download e401negado antes da falha de origem ausente na linha. Layout/pastas foram revisados em quatro PNGs, com largura152pxdesktop/220pxmobile. Preparada a origem da versão na tabela e3Vue; manter236Chrome, incluindo os filtros ainda não alcançados. Ver `docs/jrc_contact_center/audio_capture_row_origin_20261121.json`.

- [ ] **Figura23 — direito próprio do Nico (21/11):** preparada a capacidade explícita `jrc_contact_center_quality_review`, dependente de acesso à gravação e sem concessão automática; migration adicional sem backfill, 37 casos nativos e3Vue preparados. Gate estático56/56 e7testes do verificador do workflow aprovados. Exigir CI nativa, reload e236Chrome antes de marcar a base de autorização validada. Popup/revisões imutáveis continuam pendentes. Ver `docs/jrc_contact_center/quality_review_authority_preparation_20261121.json`.

- [x] **Captura institucional e origem — `bfe0d49d`, CI44861246777:** 2.093 testes Rails distintos, 131 testes de recarga separados, 1.057 Vue e 236 Chrome aprovados (59 por projeto), sem falhas, pendências ou erros externos. Assets novos, lint e bootstrap de15cards aprovados. Arquivo56273827bytes verificado porSHA-256;376PNGs conferidos por hash e quatro capturas efetivamente abertas. Filtros, persistência, hash, negação de acesso e árvore nativa comprovados. As23figuras permanecem parciais; ver `docs/jrc_contact_center/audio_browser_capture_verified_20261121.json`.

- [ ] **QA do direito do Nico — `93935376`, CI44865637660:** instalação e recarga física aprovadas; RSpec da recarga executou159exemplos,158passaram e1falhou no mock delegado do teste de rollback. As16políticas novas e11dos12casos da migration passaram;4infrações de estilo ocorreram somente nos testes. Corrigidos o alvo para o adaptador real, a prova de primeira substituição antes da falha e os probes SQL/estilo. Produto, migration, workflow e gates mantidos. Exigir nova CI, incluindo APIs/Vue/236Chrome que não executaram nesta rodada. Ver `docs/jrc_contact_center/quality_review_fixture_correction_20261121.json`.

- [ ] **Resposta atual do perfil — `51f293b7`, CI44867208994:** recarga159/159 e lintRuby sem novas infrações; core1932/1933, incluindo36dos37casos novos. A única falha consultou um `let` que guardava a primeira resposta do perfil. A correção lê o segundo GET diretamente, exige ausência tanto de revisão quanto de escuta e mantém o grant original no perfil. Nenhuma regra ou migration foi alterada; exigir nova prova nativa e236Chrome. Ver `docs/jrc_contact_center/quality_review_profile_refresh_20261121.json`.

- [ ] **CC-IVR-AUDIO-PIN-20261121:** vínculo exato da biblioteca institucional no menu da URA local preparado, com esquema1 preservado e esquema2 explícito; prévia nativa, escopos, inspeção atual, histórico, transação, CAS/idempotência e auditoria. Onze verificações leves passaram; execução Rails/Vue/escala e240Chrome ainda pendentes. Nenhuma publicação PABX ou alteração real. Ver `docs/jrc_contact_center/ivr_exact_audio_references_prepared_20261121.json`.

- [x] **CC-NICO-REVIEW-AUTHORITY — `3c7747d8`, CI44869039094:** fundamento de permissão própria validado, sem concessão automática a administrador e exigindo acesso à gravação.2.130Rails distintos,159recargas separados,1.060Vue e236Chrome aprovados, zero falhas/pendências/erros. Os37casos novos foram conferidos no JSON. Onze migrations preservadas; upgrade populado/idempotência/rollback real/recarga aprovados.376PNGs verificados porhash e quatro perfis efetivamente abertos. A correção humana completa da figura23 permanece pendente. Ver `docs/jrc_contact_center/quality_review_authority_verified_20261121.json`.

- [ ] **URA/áudio — correção nativa de `d3320a64`, CI44873756661:**1933IDs do core anterior continuam aprovados; os76novos casos tiveram54aprovações e22falhas (21afetadas pela consulta usando`unit` em lugar da coluna nativa`unit_id`, uma pelo argumento obrigatório da versão no teste). Recarga159/159 aprovada. Treze infrações Ruby corrigidas no código aguardam confirmação. Asserções, escopos,11migrations e240Chrome preservados; Vue/assets/Chrome ainda não executaram nesse SHA. Ver `docs/jrc_contact_center/ivr_exact_audio_native_query_fix_20261121.json`.

- [ ] **URA/áudio — `73b7dd04`, CI44875894660:** consulta nativa corrigida;2007/2009core e159recargas aprovados, incluindo os1933IDs anteriores,48casos de esquema,12de grafo/escala e8APIs. Restam dois testes que mediam auditorias antes de criar a fila do fixture. O input agora é preparado antes da medição, preservando integralmente a exigência de zero gravações parciais. Dois ajustes de encaminhamento de bloco Ruby; nenhum código funcional, regra ou gate alterado. Vue/assets/240Chrome continuam pendentes. Ver `docs/jrc_contact_center/ivr_audio_backend_verified_fixture_warmup_20261121.json`.

- [x] **URA/áudio exato — `86ed16c6`, CI44877800328:** 2.206 Rails distintos,159 recargas separadas,1.099 Vue e240 Chrome (60 por projeto), sem falhas/pendências/erros externos. Os76 novos casos nativos foram conferidos; lint, assets novos e bootstrap15 aprovados. Artefato56773101bytes e380PNGs verificados porSHA-256, quatro capturas realmente abertas. Persistência, versão fixada, negações e histórico comprovados. Ver `docs/jrc_contact_center/ivr_exact_audio_native_verified_20261121.json`.
- [ ] **Seguimento pontual URA/áudio:** labels explícitos por instância; rejeição conhecida409 preserva edição, mantendo proteção de resultado incerto; fixture legado sintético sem inspeção falsa e quatro casos nativos preparados. Exigir novoSHA/240Chrome; não pertence à evidência anterior. Quatro arquivos de valores/snapshot Nico mantidos fora deste checkpoint.

- [ ] **Vínculos locais de áudio e valores privados do Nico (21/11):** consulta de cabeças atuais dos rascunhos com escopo nativo/histórico e Dialog existente preparada;13HTTP, Vue e240Chrome ampliados aguardam novoSHA. Quatro arquivos de entrada/snapshot do Nico preparados para validação nativa, sem API de escrita nem ledger persistente. Figuras6/11/16/23 reconciliadas com a evidência comprovada; demais destinos, ações e revisão completa continuam pendentes. Ver `docs/jrc_contact_center/audio_usages_and_nico_values_prepared_20261121.json`.

- [x] **URA/áudio — `49abeccd`, CI44881693667:** 2210 Rails distintos, 159 recargas separadas, 1102 Vue e240Chrome aprovados, sem falhas/pendências/erros. Os2009IDs anteriores do core e quatro novos casos do fixture nativo foram conferidos. Rejeição409 mantém edição e revisão1, posterior retirada preserva histórico; labels explícitos e novos assets aprovados. Quatro capturas abertas; ver `docs/jrc_contact_center/ivr_known_audio_refusal_verified_20261121.json`. Vínculos locais e valores privados do Nico preparados posteriormente continuam sem evidência deste SHA.

- [ ] **Vínculos locais/Nico — `f0ef9825`, CI44886482187:**2.314Rails distintos/159recargas separados/1.122Vue e lintfrontend aprovados, sem falhas/pendências/erros. Todos2013IDs anteriores e104novos casos (13HTTP vínculos,61entrada,30snapshot) conferidos. Doze infrações Ruby bloquearam assets/240Chrome. Extração equivalente de paginação/predicados e estilo preparada, sem mudar escopos, limites, grants, SQL ou gates. Exigir novoSHA; ver `docs/jrc_contact_center/audio_usages_nico_values_native_lint_followup_20261121.json`.

- [ ] **Forma de onda privada — figuras6/16 (21/11):** reutiliza WaveSurfer7.8.6 e o mesmo Blob/player verificado, sem dependência nova, autoplay, dados fictícios ou consulta de mídia adicional. Limites opcionais de visualização preservam reprodução/download. Testes Vue de ciclo de vida e mesmo240Chrome ampliados aguardam novoSHA; não é aceite integral. Ver `docs/jrc_contact_center/private_audio_waveform_prepared_20261121.json`.

- [x] **Vínculos locais/valores privados Nico — `015628bf`, CI44889202273:** 2314Rails distintos,159recargas separados,1122Vue e240Chrome aprovados; zero falhas/pendências/erros, lint e assets novos aprovados.104novos casos e todos2117/1122do parent conferidos; 392PNGs porhash, quatro capturas abertas. Histórico/negação/unlink comprovados. Revisão humana persistente e forma de onda não pertencem a este aceite. Ver `docs/jrc_contact_center/audio_usages_nico_values_native_verified_20261121.json`.

## CALL-CENTER-20261121 — Supervisão por equipe [WIP]

- Player privado com waveform: checkpoint a1a64397, CI44894876897 comprovada;2314 Rails/159 reload/1147 Vue/240 Chrome, quatro PNGs abertos. Limites no recibo private_audio_waveform_native_verified_20261121.json.
- Figuras3/12: vínculo explícito de supervisor principal/adicionais, cobertura nativa, CAS/auditoria e popup preparados.37 testes unitários com transporte substituído passaram; migrations, persistência, concorrência e244 Chrome ainda exigem CI do novo SHA. Não concluído.
- Nenhuma participação em equipe/fila ou concessão de permissões decorre desse vínculo. Contratos PABX e o ledger final de revisão Nico continuam pendentes; o direito próprio já está implementado sem concessão automática.

- Team supervision6a5e22fb:2210/2212 Rails aprovados; duas expectativas corrigidas preservando o legado.175 reload passaram;35 infrações de lint identificadas, correções exigem novo SHA. Mantidos os2117 casos anteriores. Concorrência, Vue, assets e244Chrome continuam obrigatórios e pendentes. Recibo team_supervision_first_native_20261121.json.

-7706a6f0:2212/2212 Rails e175 reload aprovados;112 casos concorrentes anteriores preservados. Os3 casos novos falharam apenas no after hook por FK corporativa; corrigida a limpeza exclusiva do fixture.35 infrações anteriores resolvidas;7 remanescentes no describe/described_class do spec corrigidas e aguardando revalidação. Vue/assets/244Chrome ainda bloqueados.


- [ ] **Duplicação institucional — figuras6/16 (21/11):** novo asset/versão1/blob na mesma unidade, origem fixada, nova inspeção, CAS e reautorização final, recibo idempotente e auditoria nativa. Mesmo editor com revisão explícita;48unitários com transporte substituído aprovados (28regressões/20novos). Preparados24casos Rails,2concorrentes,3Vue de apresentação e extensão dos mesmos244Chrome. Persistência, scanner e visual do novo SHA ainda não aprovados. Ver `docs/jrc_contact_center/audio_copy_prepared_20261121.json`. Sem PABX, grants ou migrations novos.


- [x] **Supervisão explícita — `31582e3a`, CI44906859540:** 2412Rails distintos,175reload separados,1188Vue e244Chrome aprovados;zero falhas/pendências/erros, lint/assets/bootstrap15 aprovados. Quatro capturas efetivamente abertas;persistência, paginação, conflito e negações comprovados. Sem grants ou participação automática. Ver `docs/jrc_contact_center/team_supervision_native_verified_20261121.json`. Figuras3/12 completas e cópia institucional ainda não concluídas por este resultado.


- [ ] **Cópia institucional — `9b2628a4`, CI44911548351:**2438Rails distintos/175reload/1213Vue aprovados; todos2212core/115concorrentes/1188Vue anteriores e26novos Rails/25Vue conferidos. Onze infrações Ruby em três arquivos bloquearam assets/Chrome; alinhamento e três sobrescritas equivalentes de kwargs corrigidos, sem mudança de comportamento, escopo, regras, migrations ou gates. Exigir novoSHA e244Chrome; ver `docs/jrc_contact_center/audio_copy_first_native_20261121.json`.


- [ ] **Transição Chrome da cópia — produtor25076ac1:**2438Rails/175reload/1213Vue e ambos os lints passaram. 240/244Chrome passaram; os quatro cenários ampliados pararam antes da cópia porque o novo seletor procurava Cancelar no histórico, cujo botão real é Fechar. DOM e duas screenshots efetivamente vistos confirmam a causa. Corrigido somente esse seletor com asserção de visibilidade; preservar todas as verificações e exigir novo244Chrome. Ver `docs/jrc_contact_center/audio_copy_chrome_close_diagnosis_20261121.json`.
- [ ] **Nicofig23:**confirmada permissão própria explícita por perfil/equipe mais acesso autorizado à gravação, sem concessão automática a administrador. Fundação nativa preservada; vínculo de origem e revisão completa continuam pendentes.


- [x] **Cópia institucional — produtora2c2a671:**2438Rails/175reload/1213Vue/244Chrome aprovados; todas as identidades anteriores preservadas, doze imagens efetivamente revisadas em1440/390claro/escuro. Cópia independente, nova inspeção, CAS409, repetição idempotente, operador401 e retorno à cópia fora do filtro confirmados. Legenda mobile dos vínculos de supervisão também conferida. Ver `docs/jrc_contact_center/audio_copy_native_verified_20261121.json`.
- [ ] **ZIP dos áudios selecionados — preparado:**reutiliza biblioteca, escopos, leitura privada auditada, vínculos locais e dependência já fixada; 20unidades da seleção e35unidades projetadas da biblioteca/API passaram (31casos anteriores incluídos), sem substituir execução nativa. 26Rails/24Vue novos e extensão dos244Chrome preparados; exigir novoSHA, assets, download real e evidências antes de aceite. Ver `docs/jrc_contact_center/audio_archive_prepared_20261121.json`.
- [ ] **Nicofig23:**decisão confirmada: permissão própria explícita sem concessão automática. Fundação já provada; revisão persistida completa continua bloqueada até vínculo de origem/gravação/unidade comprovado. Nenhum grant real alterado.


- [ ] ZIP institucional: primeira CI f98c630f confirmou2464 Rails/175 reload/1237 Vue e lint frontend; quatro infrações Ruby corrigidas sem supressões. Resultado interno entry_count evita colisão com Struct.count; cabeçalhos e testes de segurança preservados. Exigir nova CI, assets e244Chrome antes de aceite. Movimentação selecionada continua somente em preparação privada, sem misturar ao reparo.


- [x] ZIP institucional: produtor cfe118f1, 2464 Rails/175 reload/1237 Vue/244 Chrome aprovados e oito screenshots efetivamente revisadas. Download real e manifesto inspecionados no runner; JSONs e hashes preservados. Isso não declara inventário completo do fornecedor.
- [ ] Movimento selecionado: implementação com CAS de todas as origens, transação nativa/auditoria e popup revisado. 57 testes preliminares com mocks incluem34 anteriores; 24 casos Rails preparados, ainda não executados. Exigir CI nativa e Chrome real antes do aceite. A seleção em lote de todos os estados de metadados permanece pendente.


- [ ] Movimento selecionado90ab82f7: 2488 Rails/175 reload/1260 Vue aprovados; dois achados Ruby exclusivamente de linhas em branco no spec de concorrência. Correção preserva todas as linhas não vazias e asserções; novo SHA exige lint, assets e Chrome.


- [x] Movimento selecionado: produtor 3e3cc17f, 2488 Rails/175 reload/1260 Vue/244 Chrome, concorrência HTTP nativa e oito screenshots efetivamente revisadas. Sem alterações de arquivos, versões, inspeções ou provedor.
- [ ] Biblioteca: seleção para organização dos metadados no mesmo catálogo, finalidade explícita, limite anunciado, revisão/CAS, resposta sem arquivo explícita e filtro nativo da última inspeção. 102 testes preliminares incluem76 anteriores; 26 novos Vue e13 Rails preparados. Exigir CI e Chrome reais; figura6 e conjunto23 não concluídos.

- [ ] **CALL-CENTER-AUDIO-ORGANIZATION-STYLE-20261121:** CI44947188637/372e3e70 preserved:2501native,175reload,1286Vue passed; seven Ruby layout findings corrected in four files with identical nonblank code. New assets/244Chrome were not executed. Full revalidation remains mandatory; figure6/23 is not accepted. Receipt: docs/jrc_contact_center/audio_library_organization_first_native_lint_20261121.json.

- [ ] **CALL-CENTER-SELECTED-AUDIO-COPIES-20261121:** Same native duplicate flow, explicit per-item review/receipts, sequential writes and safe manual replay.79preliminary mocked cases include46prior Library cases;33newVue and2nativeAPI examples are prepared, not native-proved. Native footer dismissal is disabled while pending. Same244Chrome assertions extended for actual synthetic copies. Report: docs/jrc_contact_center/audio_selected_copies_prepared_20261121.json. Calendar precedence is confirmed separately; no PABX publication is enabled.

- [x] **CALL-CENTER-AUDIO-ORGANIZATION-INCREMENT-20261121:** 057fa978/CI44950332408 independently verified:2501native,175separate schema reload,1286Vue,244actualChrome;448PNGhashes and16actual visual opens;12native organization/filter receipts. Metadata-only/no-file organization preserves versions and byte restrictions. Fullfigure6/23 and external PABX acceptance remain open. Receipt: docs/jrc_contact_center/audio_library_organization_native_verified_20261121.json.


## Call Center — 21/11/2026 — calendário interno nativo candidato

- [x] Preservar o incremento anterior de cópias de áudio com evidências nativas, Chrome e imagens efetivamente revisadas.
- [x] Implementar o adaptador de calendários por unidade, precedência confirmada, expediente/feriados/exceções, revisão, filtros, paginação, auditoria e reautorização.
- [x] Verificar 55 testes leves da projeção formatada e nenhuma infração nova; 32 avisos antigos do componente administrativo permanecem registrados.
- [ ] Executar os 38 cenários Rails preparados, regressões, build protegido de assets e Chrome nativo em quatro projetos.
- [ ] Homologar vínculos/impactos, recorrência, calendário totalmente fechado e PABX, conforme o relatório preparado. Não declarar as23 figuras concluídas.


## Call Center — 21/11/2026 — correção do primeiro gate de calendários

- [x] Preservar o checkpoint 866832ee e a reprovação real: 2.541 testes nativos, 175 de recarga e 1.374 Vue aprovados; 19 infrações Ruby novas.
- [x] Corrigir as cinco fontes afetadas sem remover validações e preparar seis casos adicionais de rejeição persistente.
- [ ] Revalidar o novo SHA nos gates existentes; assets e Chrome ainda não executados para este incremento.
- [ ] Continuar os vínculos tipados e impactos do calendário sem inventar referências PABX.


## Call Center — calendário interno validado em22/11/2026

- [x] Produtor369e7351/CI44964018731:2547Rails distintos,175reload separados,1374Vue e244Chrome reais, zero falhas/pendências/erros; lint, assets novos e bootstrap aprovados.472hashes PNG e12capturas efetivamente revisadas.
- [x] Precedência exceção→feriado→expediente, bloqueio de sobreposição, persistência, conflito409, revisão manual, paginação e negações nativas comprovados. Ver docs/jrc_contact_center/unit_calendars_native_verified_20261122.json.
- [ ] Vínculos tipados de calendário e inventário de impactos continuam pendentes; referências externas permanecem desconhecidas. Categorias fixo/móvel não presumem recorrência automática. Nenhuma publicação PABX; conjunto23não concluído.


- [ ] Vínculo interno fila/calendário: snapshot exato, escopo nativo, dupla revisão CAS, auditoria e recuperação idempotente implementados.39Vue leves aprovados (29novos/10anteriores), sem aceite nativo ou visual deste novo incremento. Exigir novoSHA, banco real sintético e mesmos244Chrome. Números/URA/impacto externo continuam pendentes; nenhum Command/PABX/migration. Ver docs/jrc_contact_center/queue_calendar_bindings_prepared_20261122.json.


- [ ] Vínculo de calendário341120a2/CI44970957120:2573Rails,175reload e1403Vue aprovados; todos os casos anteriores preservados. Três achados Ruby em dois specs bloquearam assets/Chrome. Declaração dos três status e alinhamento corrigidos sem remover asserções; dois cenários adicionais de histórico e replay antigo preparados. Exigir novoSHA e prova Chrome. Ver docs/jrc_contact_center/queue_calendar_bindings_first_native_lint_20261122.json.


- [ ] Vínculo de calendário340b06af/CI44974688895:2575Rails,175reload,1403Vue,lint,assets novos e bootstrap aprovados; Chrome sem relatório final após limite75min. Quatro falhas90s vieram da navegação do helper para5387Rails/login em vez da prévia5386; quatro imagens efetivamente vistas. Corrigida somente a origem relativa, com asserção de mesma origem e biblioteca real. Preservados90s/75min,244casos e gates. Exigir novoSHA, sem aceite de figura ou UI por este resultado. Ver docs/jrc_contact_center/queue_calendar_browser_origin_diagnosis_20261122.json.


- [ ] Vínculo fila/calendário6fcaa384/CI44981141842:2575Rails,175reload,1403Vue,lint,assets e bootstrap aprovados;240/244Chrome, quatro timeouts no observador PATCH. UI real alcançou o estado exclusivo de conflito; a espera comparava Axios5386 com Rails5387. Corrigidos os dois observadores com identidade exata e diagnóstico limitado sem payloads;9testes portáteis passaram. Preservados244casos,90s/75min e todos os gates. Exigir novoSHA e provas completas; retirada permanece privada e separada. Ver docs/jrc_contact_center/queue_calendar_browser_response_observer_diagnosis_20261122.json.


- [x] Vínculo interno produtor38565237/CI44986114275:2575Rails distintos,175reload,1403Vue,244Chrome,484hashesPNG;12imagens efetivamente vistas.409/200reais do navegador e todos os casos anteriores preservados. Revisão manual encontrou rótulo pré-gravação na seleção imediata, apesar da persistência/lista corretas; aceite visual integral retido. Ver docs/jrc_contact_center/queue_calendar_bindings_native_proof_20261122.json.
- [ ] Retirada e correção da revisão imediata:21fontes aplicadas no overlay,78Vue leves aprovados (39anteriores/39novos), regressão real de legenda reproduzida com2falhas e corrigida com28casos aprovados. Serviços/API/UI/auditoria e corridas nativas preparados, mas novoSHA exige Rails,lint,assets e244Chrome. Sem migrations, grants ou PABX; conjunto23não concluído. Ver docs/jrc_contact_center/queue_calendar_removal_prepared_20261122.json.

- [ ] Retirada de calendário/fila: CI44991077806 preservada com 2401/2402 exemplos Rails; um erro de preparação Current.set e13 infrações Ruby corrigidos sem reduzir regras; nova execução nativa e Chrome pendentes.

- [x] Retirada auditada do calendário/fila e legenda após salvar: prova nativa e16 imagens revisadas em7abf7b0c; sem aplicação no PABX nem aceite integral do Word.
- [ ] Aba de vínculos internos, contagem/paginação no servidor e recarga após retirada: 87 testes leves aprovados; execução nativa e Chrome da nova candidata pendentes.

- [ ] Vínculos de calendário: CI44997899087 preservada com2621Rails,175recargas e1451Vue aprovados; duas infrações na mesma linha de teste corrigidas apenas no alinhamento; Chrome e aceite do próximo SHA pendentes.

- [x] Calendário/fila: inventário nativo confirmado em da6ee6e9/CI45000878232, com2621Rails distintos,175recargas,1451Vue,244Chrome e12imagens efetivamente revisadas nos4projetos. Sem publicação no PABX.
- [ ] URA/calendário: versão3 preparada no editor existente,91Vue direcionados aprovados;41casos nativos e248Chrome aguardam a CI do novo checkpoint. Preservados contratos1/2, escopos, histórico e todas as12migrations. Inventário de URAs e homologação externa continuam pendentes.

- [ ] URA/calendário: falha nativa6dcfa825 preservada (2445/2447Rails e175recargas); corrigidas as duas preparações de teste e22apontamentos Ruby sem remover asserções. O teste do trigger passa a exigir SQL real e a mensagem de imutabilidade; versão4 continua recusada, com positivo explícito da3. Concorrência/Vue/assets/248Chrome aguardam o novo SHA.

- [ ] URA/calendário:9745d047 comprovou2663Rails distintos e175recargas, mas o gate segue reprovado:1494/1495Vue e duas indentações Ruby. Corrigido somente o teste do aviso antigo de vínculos (agora exige o limite real do painel e impacto externo desconhecido) e os dois espaços;6testes direcionados aprovados. Assets/248Chrome e homologação visual continuam pendentes no próximo SHA. A consulta adicional de URAs por calendário permanece privada e não aplicada.

- [ ] URA/calendário:54aec107 passou2663Rails distintos,175recargas,1495Vue,lint/assets/probe e244Chrome anteriores. Os4novos pararam no seletor incorreto “Simulação” em vez da aba existente “Simulação local”. Oito capturas reais também mostram texto preto no calendário escuro: aplicada somente a cor nativa no corpo do editor e acrescentado contraste real>=4,5 no Chrome.91testes direcionados passaram;248Chrome/16capturas completas e os testes após a simulação permanecem obrigatórios no próximo SHA. Consulta de URAs por calendário continua privada, não aplicada.

- [x] URA/calendário: 151ba582/CI45019803114, 2663Rails distintos, 175recargas separadas, 1495Vue e248Chrome; 16imagens abertas nos4projetos. Precedência nativa, versão exata, simulação explícita e contraste CSS comprovados; sem operação no PABX.
- [ ] Inventário calendário→URAs locais: candidato separado, 54Vue com transporte simulado; 17cenários Rails e252Chrome pendentes. Não comprova configuração aplicada no fornecedor.
- [ ] Campo de data da simulação: corrigido esquema nativo claro/escuro para o ícone observado em151; 91Vue direcionados e lint sem novas infrações. CSS computado e8capturas aguardam a próxima CI; sem troca do relógio, contratos ou regras.
- [ ] Inventário URA/calendário: CI9ab08119 preservada,2448casos anteriores aprovados e16/17novos. Corrigida a preparação do catálogo em escopo novo, mantendo a negação histórica;13ajustes de lint sem exclusões. Próxima CI ainda precisa aprovar Rails/Vue/252Chrome.
- [ ] CI3f71ebf1 preservada:13infrações Ruby resolvidas;2464Rails aprovados e1falha na tentativa de reconfiguração proibida. Mantidas as validações nativas; adicionado teste de rejeição e separada a injeção adversarial de SQL no banco sintético. 18cenários novos e252Chrome ainda aguardam o próximo SHA.

- [x] Inventário calendário→URAs internas e campo de data: a9206b84/CI45030951154, 2681Rails distintos,175recargas,1526Vue,252Chrome;536hashesPNG e24imagens realmente abertas. Casos anteriores preservados,18novos Rails e4novos Chrome; sem PABX. Prova: docs/jrc_contact_center/calendar_ivr_usage_inventory_native_verified_20261122.json.
- [ ] Pausa com aprovação: confirmado uso da Central e cobertura de todas as empresas/unidades afetadas. Preparação privada em andamento; não ativada nem homologada.


## Call Center 2026-11-22: all-affected-scope pause approval

Implemented in the existing Central and deferred-pause flow; native CI, migrations, concurrency and actual Chrome remain pending. See docs/jrc_contact_center/pause_all_scope_approval_candidate_20261122.json. No real grants, policies, activation or provider commands.


## Confirmação do motivo antes do ACW — 22/11/2026 [WIP]

- [ ] **CALL-CENTER-ENDING-CONFIRMATION-20261122:** Implementação isolada preparada, com 86 casos Vue leves e 142 verificações estáticas de migrations. Execução nativa, lint Ruby e quatro novos cenários Chrome permanecem pendentes; não conclui a figura 10 nem as 23 figuras. Confirmação salva o rascunho e fixa o motivo, mantendo o ACW aberto. Automações de destino continuam separadas. Critérios e limites: [relatório](docs/jrc_contact_center/ending_confirmation_preparation_20261122.json) e [ADR](docs/adr/20261122-call-center-confirmed-ending-before-acw.md).

- [ ] Confirmação do motivo: CI45082939258/ce5d06b6 preservada,199/200 testes de recarga aprovados e13 apontamentos Ruby. Os187 casos anteriores continuam aprovados; recibos fresh/reload coincidem. Corrigidos o cenário que contrariava a retenção nativa da conta e os apontamentos, sem alterar migrations/SQLs/gates. Nova execução nativa,260Chrome e revisão real ainda obrigatórias. Relatório: docs/jrc_contact_center/ending_confirmation_first_native_failure_20261122.json.

- [ ] Confirmação do motivo: ADC43BAB/CI45084892809 preservada,2583/2585Rails e200/200recargas. Todos os2550 casos anteriores aprovados; dois testes novos usavam objeto anterior à confirmação. Corrigida a preparação e acrescentada rejeição da revisão anteriormente válida. Seis apontamentos Ruby tratados, com rename revisado dos dois cenários de formulário. Pré-teste curto23 adicionado antes da regressão completa, sem substituir gates;12Node/44Python sintéticos e verificações estruturais aprovados, não equivalentes a Rails/Chrome. Nova execução e260Chrome pendentes. Relatório: docs/jrc_contact_center/ending_confirmation_stale_native_failure_20261122.json.

- [ ] Confirmação:2a0fc2de/CI45087999785 comprovou2809Rails distintos,200recargas separadas,23pré-testes repetidos,1795Vue e260Chrome, todos sem falhas/pendências. Encerramento falhou porque exigia256Chrome. Corrigida somente a contagem e acrescentada regressão inicial8casos (antes2falhas; depois0). Código funcional/migrations/SQLs iguais; nova CI e revisão das imagens ainda obrigatórias. Relatório: docs/jrc_contact_center/ending_confirmation_counter_gate_findings_20261122.json.

- WIP: confirmar motivo mantém ACW aberto; revisão de 48 PNGs encontrou instrução obsoleta e capturas antes do polling/render. Correção mínima passou 86 testes Vue; nova validação Chrome ainda pendente. Ver docs/jrc_contact_center/ending_confirmation_visual_followup_20261122.json.

- Base 1d0ef6dc / CI45095458033: evidência íntegra, 2809 Rails distintos, 200 exemplos separados de recarga, 1795 Vue e 260 Chrome, sem falhas/pendências/erros externos. Os oito arquivos do ajuste visual posterior continuam aguardando sua própria validação nativa.

- 23/11/2026: confirmação e pausa aceitas no incremento68d5011b/CI45102299490:2809Rails distintos,200recargas,1795Vue,260Chrome e48capturas revisadas; sem falhas/pendências. Não conclui as23figuras. Próximo incremento: registro imutável e prospectivo do escopo das filas para automações, ainda sem aceite nativo ou execução de destinos. Ver docs/jrc_contact_center/ending_action_scopes_candidate_20261123.json.

- 23/11/2026: escopos2d2b8154/CI45110347415 preservados como reprovados. Instalação inicial passou; recibo da recarga divergiu antes de RSpec. Diagnóstico agora será salvo antes da mesma verificação obrigatória; seis infrações dos testes novas tratadas. Nenhuma migration/SQL/recibo publicado ou funcionalidade alterada neste ajuste; nova CI ainda necessária. Ver docs/jrc_contact_center/ending_action_scopes_first_native_findings_20261123.json.

- 23/11/2026: diagnóstico f8cf0902/CI45113230705 confirmou divergência somente na representação dos casts do CHECK de estados. Preparado array text explícito apenas na15ªmigration ainda não implantada; mesmos3estados e verificador estrito, sem whitelist. Os14históricos, SQLs e recibos permanecem idênticos. Nova execução nativa ainda obrigatória; ver docs/jrc_contact_center/ending_action_scope_reload_cast_findings_20261123.json.

- 23/11/2026: CI45113230705 reprovada e preservada; quatro infrações restantes no teste de histórico corrigidas por rename e described_class, mantendo os12casos e os gates. Acrescentado terceiro cenário nativo de concorrência conta/emissora/fila, ainda não executado. Não representa aceite do novo componente.

- 23/11/2026:447ad396/CI45115534273 comprovou recibos fresh/reload iguais e231/232recargas sem pendências/erros externos; os200anteriores preservados. Única falha: helper1.microsecond ausente no runtime do teste. Preparado Rational(1,1_000_000), mantendo o limite temporal e a mesma asserção; produto/migrations/SQLs/recibos/gates intactos. Novo aceite completo ainda pendente.

- 23/11/2026:c0c47932/CI45117406905 aprovou2618Rails principais e232recargas, mas139/141concorrências passaram; duas falhas revelaram novo bloqueio da FKdo histórico na linha nativa de Account. Preparada referência técnica imutável, mantendo FKs/cascata e teste legado idêntico. Previstas38verificações do escopo e5concorrências; nenhuma aprovação inferida. Ver docs/jrc_contact_center/ending_scope_account_lock_findings_20261123.json.

- 23/11/2026:fb90991f/CI45122364380 preservada:236/238recargas e recibos das duas tabelas iguais. Corrigidos apenas defaultnil da PKtécnica e preparação do cenário de retirada: a exclusão nativa continua bloqueada com filas/unidades; o teste valida rollback e só depois remove seus registros sintéticos antes de comprovar a cascata. Os6casos/38exemplos e critérios permanecem obrigatórios; nova validação pendente.

- 23/11/2026: CI45122364380 final preservada (artefato14794932522/SHA25699440f9d...628a3):236/238recargas e3infrações Ruby novas. Corrigida a organização do helper concorrente e o alinhamento do fixture, sem retirar asserções ou modificar locks nativos. Correções de default e ciclo de conta seguem para revalidação real; nenhuma aceitação antecipada.

- 23/11/2026:21990ca9/CI45124532184 validada:2852Rails distintos +238recarga separados,1795Vue,260Chrome; zero falhas/pendências,584hashes e8capturas atuais abertas. Base de escopos aprovada, não a figura10inteira. Próximo incremento: versões privadas imutáveis na política ACW existente, cabeça pública apenas versão/nonce, 89casos nativos preparados +2de concorrência, sem API/editor/executor público; validação nativa ainda pendente.

- 23/11/2026:763ac60a/CI45133930374 reprovada antes dos testes nativos:47infrações Ruby preservadas no artefato14799223455. Preparadas correções focadas e decisão explícita de desativação: bloquear pendências antigas sem ressuscitá-las na reativação, preservando versões e concluídos. 102casos nativos focados +3de concorrência preparados;287Node/24Python e sintaxe YAML/28Bash/2Python aprovados, sem equivalência com Rails. Nova CI obrigatória, executor/editor e figura10 completos ainda pendentes. Ver docs/jrc_contact_center/ending_deactivation_decision_20261123.json.

- 23/11/2026:d026fe8a/CI45169703343 preservada:5infrações Ruby restantes, nenhum teste nativo executado. Corrigidos somente navegação segura, alinhamento exato e carregamento da dependência real no teste isolado ACW, sem retirar seus5casos. Mesmos102pré-testes e3concorrências obrigatórios; gates, migrations, SQLs, permissões e fornecedor intactos. Próxima CI ainda necessária. Ver docs/jrc_contact_center/ending_rule_versions_lint_followup_20261123.json.

- 23/11/2026:c8f2a0c5/CI45174140144:lint focado aprovado; instalação parou corretamente no hash do recibo da16ªmigration candidata. Log confirmou load_sources!:34. Corrigida somente a referência ao recibo, mantendo DDL/timestamp/SQL e15históricos. Regressão estática falhou antes e passou após;289Node/25Python e sintaxe YAML/28Bash/2Python aprovados. Uma linha em branco do teste isolado corrigida.102pré-testes/3concorrências e homologação real permanecem obrigatórios. Ver docs/jrc_contact_center/ending_rule_versions_source_pin_findings_20261123.json.

- 23/11/2026:50f50458/CI45177093066:instalação e recibos fresh/reload iguais;240/252recargas aprovadas, incluindo238anteriores. 12falhas novas:Current.set inexistente e preparação dos snapshots. Reutilizado NativeExecutionContext existente, sem alterar Current/helper/locks; comparação dos atributos persistidos e recarga após rollback corrigidas, mantendo verificações e102pré-testes/3concorrências. Lint final sem infrações novas. Correções ainda aguardam CI nativa; não conclui figura10. Ver docs/jrc_contact_center/ending_rule_versions_current_context_findings_20261123.json.

- 23/11/2026:a0c0dbc0/CI45185620677:250/252recargas aprovadas, incluindo238anteriores e10falhas de contexto corrigidas. Duas falhas restantes de preparação:materializar a elegibilidade sintética antes dos contadores e persistir a conta antes do savepoint revertido. Mantidas todas as verificações e252casos; acrescentada comparação integral da conta persistida após rollback. Sem alterações de produto, permissões, fábrica, migrations, SQL ou locks. Correções aguardam CI nativa; não conclui figura10. Ver docs/jrc_contact_center/ending_rule_versions_fixture_findings_20261123.json.

- 23/11/2026:39be8717/CI45188994956:252/252recargas,23confirmações,38escopos e100/102pré-testes aprovados;13autorizações de configuração e10bloqueios por histórico aprovados. Duas falhas reais de privacidade no SQL:logger do Rails7.1.5.2 filtra pelo Base e não pelo filtro inspect do modelo. Preparado initializer nativo com três nomes privados, preservando filtros existentes, logs úteis e testes reais; controle positivo do bind de conta acrescentado. Concorrência e regressão completa ainda não executadas; correção aguarda CI. Ver docs/jrc_contact_center/ending_rule_versions_sql_privacy_findings_20261123.json.


- [ ] **Rastreabilidade Word e editor de automações — 23/11/2026**: ambos os Word e suas23 figuras relidos; matriz por requisito em `docs/jrc_contact_center/word_traceability/index.json`. API/editor, modo explícito e correção mobile preparados sobre c5d69cee; aguardam CI própria,19 cenários Rails e264 Chrome. Não equivale ao executor ou ao aceite F10-A/B. Nenhuma migration/SQL alterada; main, checkout b77ffe55, três arquivos e ambientes preservados.


- [ ] **Primeiro gate do editor — 9a13e917**: CI45222369556 bloqueada por24 infrações Ruby, com0 exemplos Rails/Vue/Chrome executados. Correções de estrutura/alinhamento, conflito de código `__new__`, rascunho inativo e QA de tema preparados; nova CI exigirá20 pedidos nativos e264 execuções Chrome, sem reduzir os260 cenários anteriores. Relatório e SHA-256 preservados. Executor e aceite integral da figura10 continuam pendentes.


- [ ] **Alinhamento final do editor — 27d16e5b**: diagnóstico nativo reduziu24 infrações para2, ambas no mesmo argumento do teste. Somente espaços corrigidos nessa chamada; relatório final14845798014 e SHA-256 preservados. 0 cenários funcionais executados neste SHA. Verificador independente com13 casos leves de JSON aprovado, sem equivalência a Rails/Chrome. Aguardar CI própria com20 pedidos,260 cenários antigos e4 novos do editor.

- [ ] **Revisão real da API — f6119dc5**: lint sem novas infrações;252 recargas,23 confirmações,38 escopos e102 versões aprovados.19/20 pedidos do editor passaram; a reativação usou a revisão anterior à desativação e recebeu corretamente409. Preparado o uso da revisão devolvida pela API, mantendo422 e exigindo o erro específico do destino encerrado. Nenhuma regra de produção ou permissão alterada. Vue/Chrome e aceite do editor permanecem pendentes; artefato inicial14847539060/SHA256def45ed2…b8bdea8 preservado.


- 23/11/2026: editor de configuração8f362263/CI45237591913 aceito no escopo comprovado:2977Rails distintos,252recargas separados,1812Vue,264Chrome,592hashes e8capturas abertas. Figura10 permanece parcial; filtros mobile e campos superiores precisam de enquadramento adicional. Próximo incremento em trabalho: origem/conclusão nativas imutáveis, instalação prospectiva sem backfill nem ativação,33casos nativos e4concorrências reais preparados, ainda não executados. Nenhum efeito CRM/ServiceDesk/Projetos habilitado. Ver docs/jrc_contact_center/ending_editor_acceptance_20261123.json e ending_origin_candidate_20261123.json.

- 23/11/2026:d72549b0/CI45257934782 preservada como falha de lint:33infrações novas e0cenários funcionais executados. Preparadas correções de estilo, alinhamento e separação dos verificadores, sem retirar condições. A17ªmigration candidata mantém DDL/colunas/ordem; declaração de created_at separada e referências ao recibo atualizadas. Todos osSQLs e16históricos inalterados.6+57verificações estáticas e12regressões do coletor passaram; não são testes Rails. Mesmo33pré-testes e4concorrências obrigatórios; aguardar conclusão da CI antes do novo checkpoint. Ver docs/jrc_contact_center/ending_origin_lint_findings_20261123.json.

- 23/11/2026:1a3bb2b3/CI45261324311 reduziu33infrações novas para4, todas no nome/classe do teste de privacidade. Preparada renomeação revisada para ending_action_origin_privacy_spec.rb, descrição da classe e described_class, preservando os3cenários e todas as asserções. Workflow e coletor seguem exigindo os mesmos33casos; nenhuma migration,SQL,permissão ou regra de negócio alterada. Resta nova CI nativa após encerrar a atual. Ver docs/jrc_contact_center/ending_origin_remaining_lint_20261123.json.

- 23/11/2026:e9c54ed8/CI45264890513 aprovou lint e recibos idênticos de instalação/recarga, mas251/252testes existentes de recarga passaram. Um helper de DDL encontrou FK adiada com eventos pendentes. Preparada validação imediata somente dessa FK no helper transacional; mesmas252asserções e33pré-testes/4concorrências ainda obrigatórios. Nenhuma migration,SQL,recibo ou regra de runtime alterada. Ver docs/jrc_contact_center/ending_origin_reload_fixture_findings_20261123.json.

- 23/11/2026:151bf30d/CI45269263508 aprovou lint,252recargas anteriores e33novas de origem, com recibos estruturais iguais. Upgrade populado parou na comparação com snapshot de objetos ainda não relidos do banco. Preparada releitura antes da linha de base e uma regressão PostgreSQL adicional (34obrigatórias), sem reduzir a comparação de dados ou alterar migrations/SQL/permissões. Artefato final14864652722/SHA256b459bf40…01b03 e log sanitizado preservados. Upgrade completo,4concorrências e novas capturas Chrome continuam sem aceite. Ver docs/jrc_contact_center/ending_origin_upgrade_snapshot_findings_20261123.json.

- 23/11/2026: preparado incremento do contexto do agente original e das guardas do executor:13casos de autoridade/escopo, 7gatilhos nativos,6seleções de versão/desativação e3concorrências/contextos, ainda sem execução nativa. Não concede permissões, não ativa regras históricas e não executa efeitos nos destinos. CI45273757511 do incremento anterior deve concluir e ter artefatos verificados antes deste checkpoint. Requisitos F10-A/F10-B e executor completo seguem pendentes. Ver docs/jrc_contact_center/ending_executor_guard_candidate_20261123.json.

- 23/11/2026:dc9944c5/CI45273757511 aprovada e artefato14871192042 verificado pelo SHA2564a0a33b4…bc460: 3015Rails distintos,252recargas anteriores e34novas separadas,1812Vue,264Chrome e604hashes. Instalação,upgrade populado,recarga e4concorrências reais comprovados; linha de base agora relida do PostgreSQL. Aberta revisão real de16PNG. Aceite somente da base imutável de origem/conclusão, sem ativação nem efeitos. Detectado card de equipe mobile com texto comprimido apesar da CI verde; correção mínima e4provas geométricas preparadas para novaCI. Executor,recibos e campos de responsável ainda pendentes. Ver ending_origin_native_acceptance_20261123.json e ending_authority_mobile_visual_findings_20261123.json.

- 23/11/2026:ff05d569/CI45286393732 preservada como falha do gate inicial, antes deRails/Vue/Chrome. Causa: novo heredocPython sem-B; corrigida somente essa declaração, mantendo o verificador original e erro por artefato ausente. 7testes do gate e5blocosPython aprovados estaticamente;6mutações rejeitadas pelo verificador de preservação. Logs ehashes preservados; os29novos testes e o cardmobile aguardam novaCI. Base imutável dc9944c5 segue validada. Ver docs/jrc_contact_center/ending_executor_initial_gate_findings_20261123.json.

- 23/11/2026:4f3a41c8/CI45287983933 superou o gate inicial e encontrou9infrações novas no lint. Preparadas correções de complexidade por identidade composta/validação de escopo separada, navegação segura e organização dos testes. Todas as condições e29cenários mantidos; regras/limites/exclusões inalterados. Predicado conferido estaticamente em864combinações tipadas (nãoRSpec);2arquivosUI já formatados peloPrettier3.3.3/configuração nativa verificada. Artefato inicial14873131983/SHA2562930b4d3…a26d3d preservado. Nenhum cenárioRails/Vue/Chrome executado nessa tentativa; aguardar conclusão do diagnóstico atual antes do próximo checkpoint. Ver docs/jrc_contact_center/ending_executor_guard_lint_findings_20261123.json.

- 23/11/2026: preparado adaptador interno de tarefas de Projetos, reutilizando criação, autorização e auditoria nativas. Dezessete casos Rails preparados para permissões atuais, atribuição, projeto privado, WIP, datas estáveis, rollback e privacidade SQL/inspect. Ainda sem execução nativa deste incremento. Não instala dispatcher, ativação ou recibos; executor e figura 10 continuam parciais. CI mantém todos os gates anteriores e adiciona pré-validação própria; 29 testes leves do coletor não substituem Rails. Ver docs/jrc_contact_center/ending_project_destination_candidate_20261123.json.

- 23/11/2026: preparado registro técnico de ativação prospectiva, separado do salvamento da configuração, com carimbo/ator/fuso e limites de IDs gerados pelo PostgreSQL, herança somente de regra exatamente igual e barreira permanente de desativação. Migration18 aditiva; 28casos nativos,1upgrade populado M17 e3concorrências preparados, sem execução. Instalação,recarga eupgrade exigem recibos idênticos e zero regras armadas; 17casos do adaptador de Projetos também aguardam runner. Nenhum dispatcher, endpoint de ativação ou efeito automático instalado. Figura10/Parte1 permanecem parciais. Ver docs/jrc_contact_center/ending_readiness_candidate_20261123.json.

- 23/11/2026:4be94754/CI45290790691 aprovada e artefato14879673821 conferido: 3044Rails distintos,1812Vue,264Chrome e608hashes PNG;26guardas e3concorrências reais incluídas no total. Inspecionados6PNG originais; card longo e filtros mobile legíveis nos dois temas, sem sobreposição. Aceite restrito às guardas do ator/origem/gatilho e à correção mobile. O seletor de responsável de Projetos já existe; sua operação ainda exige evidência específica. Os49cenários seguintes de ativação/adaptador permanecem preparados, sem aceite. Executor completo,recibos eFigura10/Parte1 continuam parciais. Ver ending_executor_guard_native_acceptance_20261123.json.

- 23/11/2026:852d8760/CI45307382415 interrompida no lint, antes de Rails:27infrações novas. Artefato14882068237 verificado pelo SHA256fa3187f8…77d3b. Corrigidos alinhamentos, descrição/caminho do spec de upgrade e complexidade do predicado de schema, mantendo todas as verificações e49cenários. Migration18 candidata ainda não instalada recebeu apenas formatação e novos pins Ruby; SQL e17migrations anteriores preservados. 68testes estáticos de admissão e35do coletor aprovados; não substituem novaCI nativa. Ver ending_readiness_lint_correction_20261123.json.

- 24/11/2026:38b0b2db/CI45313705722 e artefato14887453199 verificados por SHA-256: 3092Rails distintos,1812Vue,264Chrome e608hashes PNG;10PNG originais abertos. Aceite restrito à ativação prospectiva interna (28casos+3concorrências),upgrade M17 separado (1caso,10registros preservados) e adaptador nativo Projetos (17casos). Instalação sem ativação nem efeitos. Recibos atômicos,dispatcher,ativação operacional,CRM/ServiceDesk eFigura10/Parte1 continuam pendentes. Ver ending_readiness_native_acceptance_20261124.json.

- 24/11/2026: candidato incremental do executor interno de Projetos com Task/Audit+recibo atômico; M19aditiva/sem hooks,19fontes protegidas e73verificações estáticas aprovadas. 23casos nativos preparados,nenhum executado nesta candidata. M18aceito em38b0b2db não é aceite deste executor. Ver ending_success_candidate_20261124.json.

- 24/11/2026:CI45330295404/5bc6959a teve3116Rails e1812Vue aprovados, masChrome260/264: o perfil sintético não possuía task.update exigido pelo alias nativo de atribuição. Corrigida somente a preparação explícita do teste, preservada a política real, adicionadas2regressões nativas e verificação antecipada de capacidade/membro nos4fluxos Chrome. Aceite completo ainda bloqueado; rascunho M20 permanece separado. Ver ending_assignee_alias_correction_20261124.json.

- 24/11/2026:56c29c3c/CI45345327177: lint antecipado identificou1RSpec/DescribeClass no teste novo. Corrigidos descrição/classe e caminho canônico, preservadas as2regressões e todas as assertivas; sem alterações de produto, permissões ou exclusões. Novo checkpoint aguarda término da CI ativa. Ver ending_assignee_alias_lint_followup_20261124.json.

- 24/11/2026: CI45347833396 encerrou com260Chrome aprovados/4falhas de QA: a verificação extra de Projetos leu capabilities fora do envelope HTTP data. Corrigida só a leitura do teste, com identidade do projeto, sem remover asserções, alterar permissões ou fontes funcionais. Revalidação integral obrigatória; figura10/Parte1 permanecem parciais. Ver ending_projects_response_envelope_qa_20261124.json.

- 24/11/2026:2c352573/CI45358578992: 3118Rails distintos,1812Vue,264Chrome e608hashes PNG verificados; executor interno Projetos com Task/auditoria/recibo atômicos,17cenários reais,7casos de schema eupgrade separado preservando14registros nativos. Deparse/reparse tipado corrigido sem normalizar recibos ou alterar M1–M18; seleção/persistência/reabertura do responsável comprovadas nos4projetos Chrome;10PNG originais abertos. Tentativas persistentes,dispatcher,ativação operacional,CRM/ServiceDesk eFigura10/Parte1 continuam pendentes. Ver ending_success_native_acceptance_20261124.json.

- 24/11/2026: sobre2c352573 nativamente aceito, preparado incremento M20 de tentativas/resultados imutáveis e acionamento por eventos nativos após commit;56novos cenários preparados, ainda sem execução nativa. Reutiliza executor e permissões originais; não ativa legado nem inventa parâmetros. Corrige também o título acessível do popup de automações observado na figura10, com um novo caso Vue e conferência Chrome preservada. Ativação/manual/UI,CRM/ServiceDesk eFigura10/Parte1 permanecem abertos. Ver ending_attempt_candidate_20261124.json.

- CI45374803728/3a05945a: preservado diagnóstico de48infrações Ruby em13arquivos doM20; corrigidos alinhamento,arrays,blocos e complexidade sem alterar gates,SQL ou permissões. Mantidos todos os cenários e asserções; imutabilidade continua testada por SQL real. Revalidação nativa pendente; nenhum teste ignorado foi considerado aprovado. Ver ending_attempt_block_style_qa_20261124.json.

- CI45379976587/102e368b: diagnóstico Ruby completo confirma48→1infração; preparada correção final deuma linha para manteryield direto eencaminhamento explícito dobloco. Regras,esquemas,permissões e testes preservados; revalidação nativa permanece pendente.

- CI45384095210/b2b568e6: relatório final confirma somente duas ocorrências de Naming/BlockForwarding; corrigidos os dois pontos com encaminhamento anônimo, preservando o caminho padrão, a autorização original, todas as asserções e os vinte esquemas históricos. Revalidação nativa do M20 continua obrigatória; os testes ignorados nesta execução não foram aprovados.

- M20/c79883dd/CI45407961337:3174Rails distintos,1813Vue,264Chrome e608PNG verificados; tentativas/resultados imutáveis, eventos nativos após commit e concorrência PostgreSQL aceitos no escopo interno Projetos. Ativação operacional,manual,CRM/ServiceDesk,broker real eParte1 continuam abertos. Ver ending_attempt_native_acceptance_20261124.json.

- ApósM20/c79883dd aceito: preparadoM21 com ativação explícita e consulta autenticada da revisão operacional;24novosRails/18novosVue/4novosChrome preparados, ainda sem aceite nativo. Mantidos os264Chrome anteriores;Figura10,manual,CRM/ServiceDesk ebroker real continuam abertos. Ver ending_activation_candidate_20261124.json.

- M21/b3117ee4/CI45446266789: ativação e consulta prospectiva explícitas validadas; 3198Rails distintos,1831Vue,268Chrome e620PNG verificados. Histórico operacional, execução manual, CRM/ServiceDesk, broker e Parte1 continuam abertos.

- ApósM21/b3117ee4 aceito: preparadoM22 com histórico operacional somente leitura,19novosRails/23novosVue/4novosChrome; sem aceite nativo ainda. Preservados os268Chrome anteriores e todos os recibos imutáveis. Execução manual,retry,CRM/ServiceDesk,broker real eParte1 continuam abertos.

- M22/95e10e8d:4infrações nativas de alinhamento corrigidas em3linhas de um spec; tokens/asserções/17cenários preservados. Acrescentado diagnóstico inicial de histórico; 19Rails/23Vue/272Chrome continuam exigidos. Sem aceite nativo ou visual deste incremento.

- M22/de57c426: Rails3217distintos,Vue1854 e recarga252 passaram; lintRuby618arquivos semnovasinfrações. Únicoerrofrontend no-plusplus corrigido por +=1 seguido dacaptura. O novoSHA exigiráCI e272cenáriosChrome completos; histórico ainda semaceite.

- M22/a90ab9d4:3217Rails e1854Vue passaram;270Chrome passaram e2falharam no contraste claro do estado bloqueado. Correção limitada ao texto amber12 no claro, preservando amber11 noescuro e4,5:1 nos testes. Captura de falha passa a ocorrer antes de fechar a página; todos os gates permanecem obrigatórios.

- M22/5040861f/CI45493347951: histórico operacional somente leitura validado; 3217Rails distintos,1854Vue,272Chrome e632PNG verificados. Manual/retry,CRM/ServiceDesk,broker real eParte1 permanecem abertos.

- ApósM22/5040861f aceito: preparadoM23 com3cenários reais deRedis/Sidekiq/PostgreSQL emrecursos próprios do runner; ainda não executados. Sem mudança funcional,grants oumigrations. Broker,PABX,CRM/ServiceDesk eParte1 ainda sem aceite integral.

- M23:CI45506197668 bloqueada por15infrações novas em2arquivos de teste do worker; preparada correção por extração de métodos/alinhamento, mantendo3exemplos e todasas proteções. Novo lint/broker nativo ainda não aprovado. HistóricoM22 preservado; Parte1aberta.

- M23/CI45510597893: lint focado corrigido eRails/concorrência anteriores passaram; primeiro caso real não chegou aoRedis porinterceptação doTestHelper. Preparada seleção doSidekiq somente paraoJob próprio apóssetup, comrestauração;3cenários preservados,ainda semaceite.

- M23/d7f17062/CI 45516626913: 3 cenários reais isolados de Redis/Sidekiq/PostgreSQL validados; 3220 Rails distintos, 1854 Vue, 272 Chrome e 632 PNG verificados. Execução manual/retry, CRM/Service Desk, recuperação operacional, PABX externo e Parte 1 permanecem abertos.

- Após o aceite da fila real em d7f17062: preparado bloco conjunto de operação selecionada, cliente original e adaptador CRM; 49 Rails, 15 Vue e 4 Chrome novos exigidos. Sem migrations, grants ou aceites intermediários simulados. Execução CRM/SD completa, F10-B e Parte 1 continuam abertos.

- CI 45530029703 bloqueou o bloco A por oito erros de preparação nativa e 16 infrações novas Ruby. Preparada correção mínima em nove arquivos, preservando 49 cenários, FKs, permissões e todos os gates. Nova execução nativa e Chrome ainda exigidos; sem aceite do incremento ou da Parte 1.

- CI 45534964667: 2925 Rails principais e 241 de concorrência passaram; o gate de execução selecionada parou antes dos 15 casos por duas infrações de linhas em branco. Correção preparada preservando todas as linhas executáveis, testes e gates. Aceite do bloco A e Parte 1 continuam abertos.

- Relatório final da CI 45534964667: sete infrações novas, incluindo as duas linhas em branco já tratadas, quatro alinhamentos de fixtures e uma associação ambígua do matcher. Correções mínimas preparadas em três arquivos Ruby, com os 49 cenários e gates preservados. Revalidação nativa e Chrome continuam obrigatórias; sem aceite do bloco A ou da Parte 1.

- CI 45540056856: 2925 Rails principais e 241 de concorrência passaram; lint focado corrigido. Dos 15 cenários selecionados, dois confundiram recusa anterior ao executor com recibo terminal de worker. Preparada correção somente dos testes: recusa permanente explícita, repetição segura e zero efeitos/alterações. Executor, SQL, gates e testes anteriores do worker preservados. Bloco A e Parte 1 ainda sem aceite.

- Relatório final 45540056856 preservado e verificado por SHA-256: 630 arquivos Ruby comparados, zero infrações novas. Falha restrita aos dois testes de pré-admissão; correção ainda requer nova CI. Frontend/Chrome ignorados não foram aprovados.

- CI 45544762024: 3269 exemplos operacionais Rails e 1869 Vue passaram; Chrome teve 273 aprovações e 3 falhas. Preparadas correção de contraste no popup escuro e sincronização com HTTP 201/identidade nativa da gravação de vínculo. Mesmo cenário extraído para preservar o limite de 400000 bytes, sem remover asserções ou aumentar timeouts. 276 cenários continuam obrigatórios; bloco A e Parte 1 ainda sem aceite.

- Bloco operacional A/28e0f440/CI 45558082951: 49 novos casos nativos verificados no mesmo SHA, 3269 Rails distintos, 1869 Vue, 276 Chrome e 644 PNG; 46 originais abertos. Sem aceites intermediários inventados. CRM completo, SD, F10-B e Parte 1 permanecem abertos.

- Bloco B após 28e0f440: adaptador Service Desk, entrega NICO prospectiva após commit e validação dos formatos de destino; 68 casos nativos novos e oito arquivos de regressão exigidos. Migration técnica vazia e sem backfill. Execução CRM/SD, recibos independentes, F10-B e Parte 1 ainda abertos.

- Após 28e0f440: agrupados adaptadores nativos Service Desk/atividade CRM/edição de chamado e formatos prospectivos para uma única CI, com os 142 cenários novos e regressões anteriores preservados. Sem aceites intermediários inventados; uma única migration técnica já auditada. Nenhum novo destino operacional habilitado. Recibos independentes, F10-B e Parte 1 permanecem abertos.

- Correção após bf8ad841: 39 infrações Ruby tratadas sem exclusões; admissão exata da migration NICO sem modificar M1–M20 nem o arquivo publicado. Conferência Chrome ampliada para exigir GET nativo e detalhe de tarefa carregado, sem alegar edição. 71 testes leves do gate aprovados; lint/Rails/Vue/Chrome desta correção aguardam CI. Os 554 requisitos, 142 cenários novos preparados e pendências F10-A/F10-B permanecem preservados.

- Após a4463ee9: corrigidos seis apontamentos restantes; o spec de esquema passou a ter nome compatível com RuleDefinition, preservando seus 13 cenários e corpos. Artefatos diagnósticos de fases diferentes agora têm nomes distintos, sem sobrescrever evidências. Lint ganhou progresso por arquivo; os sete testes originais e quatro regressões simuladas do procedimento passaram. A nova validação nativa permanece pendente.

- Correção após c737e863: a CI executou 3034 exemplos no núcleo e encontrou 13 falhas de fixture/asserção; a aprovação global permanece bloqueada. Descrições sintéticas foram acrescentadas aos chamados preparados e o rollback CRM passou a consultar registros realmente persistidos, incluindo auditoria. Verificações direcionadas de 24 casos e nove de concorrência precedem suas regressões completas; repetições não são contadas como casos novos. Nenhuma validação ou permissão de produção foi alterada.

- Correção do observador de concorrência após fc1ead7e: 3034 casos Rails e 24 direcionados passaram; um dos nove direcionados de concorrência falhou ao observar o segundo trabalhador. O teste passa a consultar os bloqueadores reais via pg_blocking_pids, exigindo bloqueio pela sessão observadora, inclusive após carregar um snapshot de atividade antes de iniciar os trabalhadores. Os seis cenários, asserções, prazos, locks e permissões do produto permanecem preservados; novo aceite nativo é obrigatório.

- A espera concorrente continuou falhando após 2cb42ad9; cache estatístico não foi confirmado como causa suficiente. O teste passa a registrar somente PIDs, estados, bloqueadores, contagens do pool e backtraces sem parâmetros; uma exceção já retornada pelo trabalhador é propagada imediatamente, preservando a fila de resultados. O mesmo bloco completo de concorrência é executado antes da regressão principal para produzir o diagnóstico mais cedo. Nenhum caso, asserção, timeout, lock ou validação foi removido. O aceite continua bloqueado.

- O diagnóstico nativo e99618db registrou o segundo worker 1345 bloqueado pelo primeiro 1344, com o observador 1343 ainda mantendo o lock. A condição anterior aceitava somente bloqueio direto. A observação passa a percorrer a cadeia viva de PIDs até a conexão proprietária exata, com UNION para limitar ciclos; um PID sem bloqueadores não passa. Os seis cenários, os dois backends, as asserções de efeito/auditoria e todos os timeouts foram preservados. A coleta limitada das stacks foi separada para corrigir a infração Metrics/AbcSize identificada, sem retirar dados do diagnóstico ou alterar configurações de lint. Não houve mudança em locks, permissões ou efeitos do produto; a correção ainda exige execução nativa.

- O bloco nativo de concorrência corrigido passou (9/0), assim como a regressão principal (3034/0). As regressões NICO/Service Desk tiveram 87 exemplos e duas falhas R15: a preparação não executava o SurveyClosureJob assíncrono responsável pela decisão que o teste precisava consultar. A preparação agora executa somente esse job real ao resolver/fechar o chamado R15, e repete explicitamente o job para verificar que não cria outra pesquisa. Não há mock do motor ou concessão nova. As duas contagens exatas dos eventos de criação foram reunidas em uma comparação agrupada equivalente para corrigir MultipleExpectations, preservando os predicados e timeouts. Dois relatórios NICO foram adicionados ao artefato de falha antecipado. A ordem com política NICO já publicada antes do fechamento continua exigindo um cenário nativo independente; não foi declarada homologada.

- A correção de R15 passou nas 87 regressões nativas NICO/Service Desk e nas duas concorrências preservadas; a regressão principal3034 e o preflight concorrente9 também passaram no SHA3447401e. Dois dos14 probes com Redis real falharam antes do workflow porque o fixture atribuía JrcCustomers::Company à associação legada Contact.company. O fixture usa agora company_id, com a funcionalidade nativa do Cadastro Mestre já habilitada e todas as validações preservadas. O bloco completo desses14 probes foi movido, sem mudanças de comandos/casos, para depois da preparação do seu banco exclusivo e antes da regressão principal. Não houve alteração de models, associações, permissões ou dados reais. A validação permanece aberta.

- Adaptadores nativos/ea09a785/CI 45631075549: 142 casos novos e regressões SD/NICO validados juntos; 3500 Rails distintos, 1869 Vue, 276 Chrome e 644 PNG, com 46 originais abertos. Sem aceites intermediários inventados. Nenhum novo destino habilitado no editor. Recibos CC independentes, executor completo, F10-B e Parte 1 permanecem abertos.

- Próximo incremento interno: recibos imutáveis por destino, executor com autoridade atual do agente original e 82 cenários preparados de integridade, atualização, concorrência e falha parcial CRM/Service Desk. A migração aditiva cria somente histórico técnico vazio; não ativa regras nem concede permissões. O editor/API público, despacho operacional e o aceite integral da figura 10/Parte 1 continuam pendentes.

- CI 45649123744/1368b12f: lint dos novos recibos encontrou 84 infrações; nenhuma homologação nativa foi atribuída. Correção pontual mantém os 82 cenários, o SQL byte a byte e os predicados de segurança. Instalação, atualização populada, recarga e todos os gates devem ser aprovados no próximo SHA.

- CI 45652076644/88fea32e: lint direcionado aprovado e instalação nova verificada. A recarga teve 251 exemplos aprovados e um fixture histórico bloqueado pelas quatro FKs novas. Correção restrita à preparação rollbackable do teste, sem CASCADE, exclusão de dados ou mudança nas migrations. Os 82 casos e o aceite integral continuam pendentes de nova CI.

- CI 45656359387/115bd763: os 252 exemplos de recarga passaram; o verificador posterior recusou casts textuais diferentes em sete CHECKs após schema dump/reload. Preparada a mesma expressão ANY com arrays text explícitos já usada por M19, sem normalizar fingerprints, alterar valores permitidos ou modificar SQLs históricos. M22 ainda não liberada exige novamente instalação, recarga e upgrade populado; esquemas existentes desconhecidos não serão reparados.

- CI 45661964796/7f03af1c: instalação, recarga e upgrade populado passaram; 3088 Rails principais e lint incremental sem infrações novas. Os25 cenários de concorrência tiveram4 falhas: a injeção BEFORE consultava destination_kind antes do gatilho nativo preencher o campo. Correção restrita ao teste usa AFTER INSERT e preserva todas as asserções de rollback, recibos e reprocessamento. O mesmo bloco25 passa a executar antes da regressão longa; artefato antecipado passa a guardar seu prefixo. Nenhum model, serviço, migration, SQL ou permissão de produção mudou. Novo aceite integral ainda exigido.

- Recibos por destino/ad8a50a1/CI 45670540681: 82 cenários nativos novos validados, incluindo falha parcial real CRM/Service Desk, concorrência PostgreSQL e repetição selecionada sem duplicação. O aceite é interno; editor/API público, despacho durável e F10-B pela interface ainda não estão homologados.

- Próximo fluxo interno: intenções duráveis após commit e entrega pelo Sidekiq próprio, com 37 cenários novos de banco, Redis e autoridade atual, incluindo vínculo CRM com a empresa original. Sem ativação pública ou alterações de grants. O editor, os eventos operacionais e F10-B pela interface continuam pendentes.


## Control Desk — entrega funcional agrupada de 26/11/2026

- [x] ACW após commit: `5d4e5b24`, CI `45768281599`, 3751 Rails distintos, 1914 Vue, 280 Chrome e 672 capturas verificadas. Projetos: agente original, rollback, retry escolhido e ação automática. Parte 1 aberta.
- [ ] Service Desk/prévia direta de áudio: candidata seguinte exige nova CI e Chrome; ver `docs/jrc_contact_center/ending_service_desk_operational_form_candidate_20261126.json`.


- Incremento funcional agrupado após a CI 45951177734 (280 Chrome aprovados, oito falhas; candidata não homologada): corrigida a compatibilidade da leitura de tarefa sem responsável e a localização do campo de atribuição no editor nativo. O retorno do editor passa a atualizar as tarefas; a revisão humana atualiza histórico e análise sem reabrir a gravação. A supervisão exibe duração do estado nativo autorizado e exclui participantes exclusivamente supervisores da contagem operacional. Seis casos Rails e 16 Vue novos preparados; aceite depende da nova CI e das capturas reais. Reutilizado o aceite literal D2-P0258-C02 do checkpoint C1, sem refazer módulo ou alegar aceite integral da figura. Registro: docs/jrc_contact_center/grouped_task_review_supervisor_candidate_20261127.json. Sem novas migrations, concessões, comandos PABX, publicação ou deploy.


- Continuidade funcional da figura 7: detalhes do agente preparados no Dialog existente, com nova consulta escopada antes de abrir, filas autorizadas e remoção imediata em troca de perfil/conta ou perda de acesso. Sete casos Vue e os quatro cenários Chrome existentes foram estendidos; aguardam execução. A CI 45966439866 confirmou 200 Vue direcionados e parou em duas infrações RSpec/MultipleMemoizedHelpers. Uma preparação intermediária de uso único foi incorporada ao let já existente, preservando os 14 casos e todas as asserções. Sem nova API, grant, migration ou comando de fornecedor. Registro: docs/jrc_contact_center/native_supervisor_agent_details_candidate_20261127.json.


- Figuras 5/16: filtro pelo uso institucional já cadastrado no áudio preparado, combinando nome/pasta/origem/formato/inspeção na mesma relação autorizada antes de totalizar/paginar. Usa o campo purpose nativo e seu limite de 160 caracteres, sem catálogo novo. Caracteres SQL especiais são pesquisados literalmente. Seis regressões Rails, quatro Vue e os quatro fluxos Chrome existentes foram preparados; nenhum foi declarado homologado. O gate Vue existente foi reutilizado (55 casos da biblioteca, 114 no bloco), preservando todos os cenários anteriores. Registro: docs/jrc_contact_center/native_audio_purpose_filter_candidate_20261127.json. Sem nova API, migration, permissão, comando PABX, publicação ou deploy.


- Correção necessária no novo popup de supervisão: o Dialog nativo emite close de forma síncrona. O handler agora apenas limpa a seleção ao receber esse evento; o fechamento programático é idempotente. O stub passou a emitir o evento real e uma regressão adicional verifica que não há reentrada. O componente compartilhado, APIs e permissões permanecem intactos. A CI do SHA pai continuará sendo coletada, mas seu popup não será declarado aceito apenas por eventual resultado verde. Essa correção seguirá no mesmo lote do filtro de uso dos áudios, sem CI concorrente.

- O mesmo lote de áudios também passa a mostrar a finalidade real salva em cada linha, conforme D2-P0155-C01; o termo buscado não é usado como dado do arquivo. Os cenários já preparados foram ampliados para conferir o texto nativo e o escape de marcação, sem criar outra rodada de CI nem alterar as contagens de casos. Aceite pendente.

- Agrupada a correção da configuração legada: troca de perfil/ator na mesma conta limpa a autoridade anterior e refaz as seis consultas nativas; atualização apenas de presença preserva o editor. Carregamento/erro deixam indicadores como não observados, mantendo zero real distinto. Seis casos Vue novos preparados, sem novos direitos, rotas, cadastros ou chamadas externas. Implementação ainda sem aceite nativo/Chrome; registro em docs/jrc_contact_center/native_legacy_settings_context_candidate_20261127.json.

- CI 45968055817: 3.941 exemplos Rails distintos, 2.123 Vue principais, 207/110 direcionados e 288 cenários Chrome passaram; o gate posterior falhou por inventário de capturas desatualizado (15, quando os quatro recibos completos contêm 19 capturas de qualidade cada). Corrigida a lista exata por modo, com bloqueio de ausência, duplicata ou captura de outro tema/dispositivo; nenhum cenário foi dispensado. O popup de supervisão continua sem aceite até a correção independente do contrato close. Registro: docs/jrc_contact_center/quality_capture_inventory_correction_20261127.json.

- CI 45982809979 / cf110966: frontend lint e Vue direcionados (114 SD/áudios e 208 gravações) aprovados. O preflight Ruby apontou dois RSpec/RepeatedExample em corpos idênticos de validação de filtros. Unificados os nove inputs inválidos em uma única matriz; preservados 16 cenários, HTTP 422, código de erro e ausência de items. Sem alteração do produto, regras de lint ou migrations. Nova validação nativa/Chrome ainda obrigatória. Registro: docs/jrc_contact_center/audio_filter_example_parameterization_20261127.json.


- Próximo complemento agrupado das figuras 19/20/23: o popup de análise original expõe o alerta de supervisão e o motivo já fornecidos pelo Nico. Booleanos explícitos são distintos de ausência/formato inválido, sentimento negativo não é transformado em criticidade e a revisão humana permanece separada. Quatro casos Rails e quatro Vue novos preparados; os quatro fluxos Chrome existentes foram ampliados sem duplicar cenários ou remover capturas. Sem novo endpoint, modelo, migration, permissão, comando ou consulta de fornecedor. A matriz mantém o status anterior até aceite real. Registro: docs/jrc_contact_center/native_nico_supervision_signal_candidate_20261127.json.


- Agrupado o atalho Ver histórico completo da figura 21: reutiliza o Cliente 360º e a timeline existentes, inicialmente na aba correta, somente com vínculo explícito da chamada ao contato e autorização nativa do Cadastro Mestre. Chamadores existentes continuam abrindo a visão geral. Seis novos casos Vue, quatro testes antigos do painel e cinco regressões Rails da timeline serão validados no mesmo lote; os quatro cenários Chrome existentes incluem uma captura adicional cada. Sem novo cadastro, API, migration ou grant. Nenhum aceite é atribuído antes da execução nativa e visual. Registro: docs/jrc_contact_center/native_contact_history_shortcut_candidate_20261127.json.


- Agrupada a recuperação de falha de persistência da figura 23: resposta específica sem detalhes SQL, mantendo rascunho e UUID até repetição explícita. Uma requisição real sem transação de fixture executará junto aos três testes de concorrência já existentes; os dois novos testes do controle sintético também exigem ambiente fechado. O Chrome acionará uma rejeição PostgreSQL temporária exclusivamente no banco próprio, verificará zero revisões/auditorias parciais e repetirá o mesmo payload após retirar somente essa injeção de falha. Nenhuma constraint de migration, trigger, permissão ou validação é removida. Nova execução nativa e visual ainda obrigatória. Registro: docs/jrc_contact_center/native_quality_persistence_recovery_candidate_20261127.json.


- O mesmo lote conclui a prova de navegador da correção herdada das configurações: perfil nativo idêntico mantém rascunho, troca autenticada de ator na mesma conta apaga o escopo anterior antes das leituras reais e exibe os totais permitidos ou estado não observado. O callback é exclusivo do fixture e consome as APIs reais, sem perfil/permissão fabricados; respostas apenas aguardam liberação, nunca são substituídas. Os quatro cenários existentes foram ampliados; não há aceite do menu global de troca de perfil nem de alteração de papel do mesmo ator. Nenhum comando PABX ou escrita operacional foi adicionado. Registro: docs/jrc_contact_center/native_legacy_profile_browser_candidate_20261127.json.


- A inspeção das capturas originais da CI aprovada identificou rótulos sobrepostos e campos comprimidos nos filtros de áudio em desktop. O mesmo lote corrige somente a grade desses seis campos, preserva os controles e acrescenta largura mínima e interseção de rótulos nos quatro cenários reais existentes. Esse trecho ainda exige a própria homologação: docs/jrc_contact_center/native_audio_filter_layout_candidate_20261127.json.


- Aceite literal delimitado: 28 cláusulas adicionais comprovadas no SHA 62f8f4b1defc467c3f5a14fd4817e36385beaebf, CI 45984659600, com evidência nativa independente e capturas originais conferidas. Matriz: 80/554 aceitas; figura 10: 14/25. Isso não encerra figuras nem homologa fornecedores. A recuperação de falha SQL permanece sem aceite até o próximo fluxo real. Registro: docs/jrc_contact_center/literal_recording_and_execution_acceptance_20261127.json. O novo lote precisa da própria CI antes de ser aceito.


- Lote funcional das figuras 21/22/23: formulário nativo de chamado a partir da gravação, solicitante e unidade derivados no servidor, permissões atuais, origem privada auditada e chave idempotente nativa. Reutilizados Cadastro Mestre e Service Desk, sem novo cadastro, migration ou grant. Preparados 25 testes Rails, 57 Vue e ampliação dos quatro fluxos Chrome existentes; ainda sem aceite. A correção do inventário final foi reproduzida contra o artefato d236 (83/10/4), com oito verificações leves do gate, sem dispensar casos ou regressões. A entrega continua no mesmo lote, preservando os 80 requisitos aceitos e as dependências externas separadas.


- Complemento funcional de chamados vinculados às gravações: lista paginada de 20 itens, título/status atuais e abertura no Service Desk existente. O filtro usa a origem privada imutável e a TicketQuery/Presenter nativas; revalida acesso à gravação e ao destino, sem novo cadastro, modelo, migration ou direito. Preparados 11 casos Rails e 15 Vue adicionais, com retorno/lista/navegação nos mesmos quatro fluxos Chrome. Agrupada a última infração ABC do seed sintético (27 das 28 anteriores já removidas), mantendo todas as condições de isolamento. Ainda sem aceite nativo/visual; os 95 passos anteriores da CI foram preservados.


## Control Desk — lote utilizável e prioridade de entrega — 27/11/2026 [WIP]

- Vínculo inicial de contato, contexto de cliente, chamados/tarefas e alertas administrativos agrupados na candidata `a042a3a6`; CI `46077439752` em andamento. A preparação E.164 do teste foi corrigida sem alterar a validação nativa. Não atribuir aceite antes da conclusão e verificação dos artefatos.
- Próximo lote preparado: página PABX já existente passa de demonstração a consultas nativas de configuração, filas/eventos/comandos locais e atalhos autorizados, com abas e estado de erro sem credenciais. Sem novo modelo, endpoint, migration, permissão ou comando de fornecedor. 23 novos casos Vue (57 dirigidos com os 34 anteriores) e quatro jornadas Chrome reaproveitadas aguardam execução própria.
- A matriz reconhece os aceites literais anteriores das figuras 20–23, preservando as divergências históricas e os itens ainda sem prova. Não reconstruir a revisão humana, transcrição, Cadastro Mestre ou tarefas já comprovados. Dependências PABX/Nico externas permanecem separadas.
- Acompanhamento a cada 24 horas efetivas de trabalho: funcionalidades utilizáveis, IDs de requisitos, fonte/evidência e esforço restante; não contar espera de CI como desenvolvimento nem estimar horas trabalhadas sem medição. Fonte: [matriz](docs/jrc_contact_center/word_traceability/index.json) e [entregas](docs/jrc_contact_center/part1_functional_delivery_windows_20261125.json).


- Correção funcional agrupada das figuras 1/11 com a consulta PABX: navegação e cockpit passam a revalidar a identidade e todos os campos de acesso nativos, inclusive elegibilidade, sem herdar capacidades do ator anterior. A alteração de presença preserva o rascunho. Preparados 12 casos Vue novos, preservados sete anteriores; os quatro cenários Chrome do mesmo lote também conferem o menu após troca autenticada de perfil e a abertura mobile. Nenhum grant, API, migration ou comando externo foi adicionado. Ainda exige testes no runner e capturas reais; os 83 aceites literais existentes permanecem inalterados.


- CI 46077439752/a042a3a6: 284 Chrome aprovados e oito falhas, em dois comportamentos repetidos nos quatro modos; candidata não homologada. Corrigida a associação acessível do campo Descrição no formulário nativo do Service Desk, com useId existente e uma regressão de dois formulários independentes; o TextArea compartilhado permanece intacto. O teste de vínculo manual passa a usar unique_id, campo real do catálogo nativo, e exige igualdade com a testemunha SQL antes da gravação. Todos os 292 casos, as validações, os escopos e as asserções de auditoria foram mantidos. Correções agrupadas com PABX/navegação para uma única próxima CI. Registro: docs/jrc_contact_center/native_recording_browser_contract_corrections_20261127.json. Ainda sem aceite nativo/visual, publicação ou deploy.

## Control Desk Parte 1 — pacote funcional em validação

- [x] Corrigir o nome da variável nativa do banco no gate de concorrência do Relacionamento; os três casos passaram no runner do checkpoint `22ce9b2d` (CI `46143565760`). O aceite consolidado ainda depende dos artefatos e do restante da CI.
- [ ] Validar o novo popup de rascunho de gravação, reutilizando unidade, filas, revisão e auditoria nativas: salvar, recarregar, remover seleções de outras páginas e recuperar conflito ou resposta perdida.
- [ ] Executar os 39 casos Rails e 21 Vue preparados, além dos quatro cenários Chrome adicionais (desktop/celular e claro/escuro), preservando os 300 anteriores.
- [ ] Conferir os artefatos, abrir as capturas e registrar somente os critérios literais efetivamente demonstrados.

O rascunho não publica configuração no PABX, não altera gravações e não executa retenção ou exclusão. Permanecem separados o contrato do PABX, a fonte de segmentos temporizados e a definição dos destinatários das notificações por encerramento. Nenhuma dessas dependências autoriza simular sucesso operacional.

- [ ] Validar a indisponibilidade isolada de contadores (figuras 1–2), sem zero fictício nem supressão de erro de autorização: três casos nativos e dois Vue preparados.
- [x] Reproduzir a falha do inventário final 83/87 com os relatórios reais; a correção exige todos os 87 casos e rejeita oito adulterações, além do controle positivo e da reprodução negativa antiga. Não equivale a uma CI completa aprovada.

- [ ] Conciliar os aceites transversais: os mesmos 554 IDs possuem 689 ocorrências nas figuras e nas diretrizes; 18 IDs já tinham estados diferentes entre famílias na origem. Nenhum estado foi alterado ou contado novamente neste pacote.


### Control Desk — entrega funcional agrupada em preparo

- Cadência: registrar uma entrega utilizável em até 24 horas efetivas de trabalho, sem contar espera passiva de CI como esforço de desenvolvimento. Não prometer conclusão por calendário nem inventar horas já gastas.
- Figura 17: exportação CSV dos metadados da pesquisa aplicada, com escopos nativos, direito de relatórios, limite técnico 1000, integridade, auditoria e cancelamento após troca de perfil. Não exporta áudio e não cria um catálogo paralelo.
- Agrupar a correção medida de alinhamento do seed com esse incremento. Preservar todos os dados do seed, gates anteriores e 304 cenários Chrome; reutilizar a mesma massa nativa de 5000 chamadas para testar o bloqueio de limite.
- Testes novos preparados: 22 Rails e 24 Vue; execução nativa/Chrome e aceite ainda pendentes. Testes direcionados antes da regressão. Nenhuma publicação, merge, deploy, comando PABX ou alteração de usuários reais.
- Documento: `docs/jrc_contact_center/native_recording_report_export_candidate_20261128.json`. O requisito composto D2-P0348-C05 permanece parcial; compartilhamento e dependências externas continuam separados.


### Control Desk Parte1 — resumo operacional das regras existentes

- Implementação candidata: mostrar motivo, destinos configurados, modo de execução e condições na lista autorizada da figura10, sem expor parâmetros privados nem inventar indicadores operacionais.
- Reutiliza a consulta, permissões, paginação, editor e destinos nativos. Cinco testes Vue e extensão dos quatro modos Chrome preparados; aceite depende da CI e das capturas reais. D2-P0223-C01 permanece parcial.
- Incremento do mesmo bloco de entrega funcional; não reinicia prazo nem atribui horas não medidas. Sem operação externa, merge, imagem ou deploy.
- Aceleração diretamente ligada ao ciclo de entrega: analisar todos os candidatos Ruby em um processo RuboCop, conservando verificações históricas por stdin, comparação e cobertura integral; 19 testes leves do controle aprovados (11 anteriores e oito novos). Equivalência nativa com o relatório do pai ainda obrigatória.


### Pause-only configurable exceeded warnings — prepared, native validation pending

- User clarification: only pause warnings; ACW behavior is unchanged.
- Reuse the existing pause catalog, original event snapshot, agent view and supervisor view. Missing flags retain the legacy warning; existing pauses are not restamped.
- Native 14 and Vue 7 new cases plus four extended Chrome duration cases await the exclusive isolated CI. No acceptance or production configuration is asserted.

### Grouped pause-only warning and native Chrome integration repairs — candidate, not accepted

- Parent63d: 3632 Rails and 2438 Vue passed; native lint850 clean. Chrome had six real failure families and the run timed out; no full acceptance.
- Preserve ACW warning behavior; keep original active-pause snapshots. Native Dialog top-layer and parent scope teardown repairs, two new lifecycle Vue cases, strict native DTO checks and child-page diagnostics await exclusive CI.
- All304 Chrome scenarios remain mandatory; stop on the first failure without accepting the unexecuted remainder. No notification activation, provider operation, image publication or deployment.

### Continuidade paralela — 30/11/2026

- [x] Reproduzir e corrigir o erro de carregamento Chrome da CI `46179972692` em worktree separado da base `c64edc26`; commit local isolado `678ba196`.
- [x] Verificar a importação e a coleta dos 304 cenários com as versões nativas, mantendo o diagnóstico e a ocultação de valores privados. Coleta não equivale a execução Chrome.
- [ ] Incorporar o delta revisado na candidata e concluir a CI e as capturas do novo SHA. A tentativa de gravação GitHub foi recusada por permissão da integração; a entrega está em commits locais, bundle e patches.
- [ ] Manter as 63 preparações de notificações separadas; obter seus bytes antes de transferir essa frente. Matriz e critérios de aceite preservados. [Evidências e integração](docs/jrc_contact_center/parallel_resume_20261130.md).

### Control Desk — complementos Word em cópia isolada, 30/11/2026

- [x] Implementar retorno com filtros, data da observação, estratégia/situação de filas, revisão visível de permissões e recuperação explícita das listas de áudio e da política ACW.
- [x] Preparar auditoria por empresa e gravações por cliente com os escopos nativos; corrigir privacidade do seletor compartilhado e atualização do contexto após salvar no Relacionamento.
- [x] Aprovar 386 testes locais de componentes, sem falhas ou pendências, e lint de 26 arquivos sem novas infrações. Esses resultados não substituem Rails, PostgreSQL ou Chrome.
- [x] Conciliar os resumos das figuras 10 e 20 sem modificar os 554 IDs, seus estados ou o histórico de requisitos.
- [ ] Executar os 22 exemplos Rails novos e os gates integrais do SHA integrado; conferir os 304 cenários Chrome e suas capturas. Escrita no GitHub indisponível nesta conexão (403).
- [ ] Recuperar os bytes dos 63 rascunhos de notificações preservados no Windows e continuar as lacunas internas e externas registradas. Nenhum deles foi sobreposto.
- Evidências, limites e próxima integração: [complementos conforme Word](docs/jrc_contact_center/parallel_word_gaps_20261130.md) e manifesto JSON associado. Nenhuma figura inteira recebe aceite por esta rodada local.

### Control Desk — equipes, categorias e isolamento de fontes, 30/11/2026

- [x] Implementar resumos autorizados de equipes/filas e acesso ao popup nativo de supervisão, sem inferir relação equipe–fila ou elegibilidade.
- [x] Organizar o editor nativo em quatro categorias preservando rascunho, revisão e o formulário compartilhado dos outros módulos.
- [x] Usar somente capacidades nativas para abrir o contexto do cliente e preservar as leituras independentes após falha de Chamados.
- [x] Aprovar 126 testes locais de componentes em oito arquivos; lint sem erros ou novos avisos. Os 21 requests Rails preparados e a prova Chrome continuam pendentes.
- [ ] Obter autorização específica de publicação no repositório público: a revisão automática recusou a gravação antes de criar o blob. Nenhuma nova CI foi criada.
- [ ] Integrar a cadeia revisada, executar os gates do SHA resultante e revisar as 20 capturas adicionais exigidas nos 304 cenários preservados.
- [ ] Recuperar os bytes dos 63 arquivos de notificações do Windows e concluir os critérios compostos e contratos externos ainda abertos.
- Evidências e limites: [equipes, permissões e contexto](docs/jrc_contact_center/parallel_internal_followup_20261130.md). Nenhum dos 554 IDs foi promovido a aceito nesta rodada.


### Continuidade isolada do Control Desk em 02/12/2026

Integracao incremental das notificacoes nativas preservadas e correcao do seletor de edicao de pausas na branch `codex/control-desk-homologacao-20261202`, derivada de `5d82b56c`. A branch publicada original e a main permanecem preservadas. Notificacoes, migration prospectiva M27 e interface ainda exigem CI e Chrome no novo SHA. Relatorio e limites: [homologacao](docs/jrc_contact_center/control_desk_homologacao_20261202.json). Nenhuma figura ou Parte 1 e declarada concluida por este registro.


### Control Desk 02/12 — native evidence and remaining Chrome acceptance

A CI `46916014499` de `e6297f72` teve 73 relatorios RSpec positivos (sobrepostos), incluindo 82 exemplos de notificacoes, 61 do feed nativo e 3770 da regressao Rails; 2713 casos Vue passaram. A migration M27 passou em instalacao, recarga e upgrade legado populado, sem retroatividade. O Chrome teve 43 aprovados, uma falha de seletor relativo no rotulo de alerta de pausa e 260 nao executados. A captura confirma o campo real; o seletor foi corrigido mantendo contraste 4.5. O historico cronologico reutiliza Audited e ainda depende de CI/Chrome no novo SHA. Os 554 estados formais, os tres arquivos originais e o rascunho de 63 caminhos permanecem preservados. Nenhuma figura inteira, imagem Docker ou Parte 1 e declarada concluida. [Evidencias e limites](docs/jrc_contact_center/control_desk_homologacao_20261202.json).


### Control Desk — Central compacta, candidata local

- [ ] Validar o agrupamento dos 15 cards e dos paineis reais de atividade/alertas contra as figuras 1/2, nos quatro projetos Chrome. Alteracoes de template preparadas sobre `2a914938`; tres scripts de producao identicos, nenhum indicador ou estado externo inventado. A CI ativa desse SHA nao inclui esta alteracao local. [Escopo](docs/jrc_contact_center/control_desk_homologacao_20261202.json).


### Control Desk — contraste real de pausa, correcao preparada

- [x] Verificar por SHA-256 o artefato de `2a914938`: 87 exemplos nativos de notificacoes, cinco novos cenarios cronologicos e 2716 casos Vue aprovados; sem aceite Chrome completo.
- [ ] Revalidar o aviso de pausa em operador/supervisor e a Central compacta. Contraste real anterior 4,2665:1; token amber-12 preparado, limite 4.5 mantido, captura da pagina filha antes do cleanup e 304 casos preservados. Nenhuma publicacao Docker ou implantacao autorizada.


### Control Desk — permissões: prova visual preparada durante indisponibilidade Actions

- [ ] Executar a extensão do cenário existente do popup de permissões: medir as quatro abas nos quatro estados selecionados e nos quatro projetos Chrome, com contraste mínimo 4.5 e cores reais anexadas ao relatório. A captura anterior pode registrar uma transição CSS; não é prova de defeito persistente. Nenhum direito, API, fluxo de revisão ou componente de produção alterado. SHA remoto `7043f0cb` preservado; sem nova publicação ou CI. [Limites](docs/jrc_contact_center/native_role_category_visual_QA_20261202.json).


### Control Desk — timeline: atualização nativa explícita no Chrome

- [x] Verificar logs e SHA-256 do artefato de `7043f0cb`: bootstrap aprovado; 73 relatórios RSpec e 14 Vue positivos; Chrome 71 aprovados, um timeout e 232 não executados.
- [ ] Revalidar o cenário após usar o botão nativo Atualizar histórico. O observador anterior aguardava nova requisição ao selecionar uma aba já aberta. Nenhum timeout, permissão ou componente de produção alterado; manter os 304 casos e a QA de categorias já preparada localmente. [Causa e evidências](docs/jrc_contact_center/native_recording_timeline_refresh_QA_20261202.json).


### Control Desk — modelo informado pela fonte, candidata interna

- [x] Preparar captura do modelo da resposta fora do conteúdo gerado, persistindo apenas metadados descritivos no payload já existente e reutilizando a apresentação original e o histórico imutável. Registros antigos não recebem o modelo atual por inferência; confidência de sentimento continua desconhecida quando ausente.
- [ ] Executar os 17 exemplos Rails novos, o preflight nativo com 120 casos exatos e a extensão do cenário Chrome existente nos quatro modos. A CI 46965626423 de `9a3da0ce` não inclui este incremento local e não foi alterada. Nenhuma chamada externa, migration, concessão ou regravação histórica. [Escopo e limites](docs/jrc_contact_center/native_analysis_model_provenance_candidate_20261202.json).


### Control Desk — entrada operacional de Pós-atendimento

- [x] Substituir o atalho demonstrativo pela composição dos componentes nativos de ACW, com permissão existente, contexto atual, rascunho, revisão de conflitos, confirmação explícita e histórico. Nenhum motor paralelo, início automático ou comando PABX.
- [ ] Validar 13 novos casos Vue e o cenário Chrome existente nos quatro modos usando a rota real, negação de chamada estrangeira, persistência/recarga, relógio visível e exatamente duas escritas. A CI anterior permanece intacta; aceite das figuras 9/10 e Parte 1 não promovido. [Escopo](docs/jrc_contact_center/native_after_call_route_candidate_20261202.json).

- [x] Conciliar o preflight nativo compartilhado com os dois novos casos do cliente: 13 exemplos do arquivo e 90 totais exatos. O verificador independente rejeita a contagem antiga; 27 regressões estáticas passaram. [Inventário](docs/jrc_contact_center/native_model_preflight_inventory_20261202.json).


### Control Desk — medição de contraste após a transição nativa

- [x] Verificar o artefato e os relatórios de `9a3da0ce`: 73 RSpec e 14 Vue positivos; 22 Chrome aprovados, um erro de medição e 281 não executados. A leitura aprovada pelo poll e a leitura registrada pertenciam a frames diferentes da transição global de 200 ms.
- [ ] Revalidar a leitura única após as transições reais, anexando as 16 medidas antes da asserção de 4.5. Não declarar cores finais conformes sem nova prova; nenhuma cor do produto, permissão ou timeout alterado. [Diagnóstico](docs/jrc_contact_center/native_role_contrast_frame_QA_20261202.json).

- [x] Proteger a restauração automática da seleção do novo Pós-atendimento: rascunho sujo, conflito ou gravação em andamento impedem troca da URL. Nenhuma mudança no motor compartilhado.
- [ ] Validar dois casos adicionais (15 no componente e 2731 na suíte ampla). A CI ativa de `b8262562` não inclui essa proteção posterior; aguardar seu resultado definitivo antes de publicar. [Escopo](docs/jrc_contact_center/native_after_call_draft_restore_guard_20261202.json).


### Control Desk — rastreabilidade nativa das figuras 20/22

- [x] Relacionar 29 cláusulas aos componentes e relatórios nativos efetivamente presentes no artefato verificado de `9a3da0ce`, incluindo concorrência em seus relatórios separados. Nenhum módulo refeito, referência antiga removida ou estado formal promovido.
- [ ] Concluir a homologação visual nos quatro modos e a fonte/gráfico de sentimento por trecho, sem deduzir emoções ou timestamps. Testes Vue com mocks e limites de fornecedores continuam identificados. [Mapa](docs/jrc_contact_center/native_transcript_actions_traceability_refresh_20261202.json).


### Control Desk — quatro ocorrências incrementais do modelo

- [x] Corrigir `exclude?`, retirar a variável intermediária desnecessária da análise e aplicar somente o alinhamento exato da fonte sintética confirmado por hash. Não alterar regras, baseline ou sugestões de arquivos alheios.
- [ ] Reexecutar lint e testes afetados; a CI de `b8262562` parou antes de Rails/Vue/Chrome. A infração histórica de tamanho do método é diferenciada do acréscimo novo, sem exclusão. [Diagnóstico](docs/jrc_contact_center/native_model_lint_followup_20261202.json).


### Control Desk — eventos nativos no teste de Pós-atendimento

- [x] Corrigir os dois nomes de eventos para `confirmReason` e `useRemote`, conforme as declarações existentes; ajustar somente três avisos do link novo. O Ruby incremental já passou em `42ace42c`.
- [ ] Executar os 15 casos Vue e demais gates: a CI anterior parou no lint frontend, sem resultados funcionais novos. [Diagnóstico](docs/jrc_contact_center/native_after_call_lint_followup_20261202.json).


### Control Desk — identificação nativa entre as abas da gravação

- [x] Exibir chamada, ramal, unidade, fila, data e duração do DTO público já autorizado acima das abas. Não criar consultas, permissões nem nomes de agente inferidos.
- [ ] Validar o caso de privacidade/seleção já existente e o histórico Chrome nos quatro modos, com identidade exata e dois contrastes por projeto. Manter os 304 casos e todas as limitações explícitas. [Escopo](docs/jrc_contact_center/native_recording_identity_candidate_20261202.json).


### Control Desk — fixture de navegação operacional

- [x] Preservar as quatro páginas quando a capacidade nativa de operação está explicitamente presente; exigir nova consulta e retirada do Pós-atendimento ao revogá-la. A fixture anterior era somente leitura e pressupunha a antiga página demonstrativa. Nenhuma regra do produto relaxada.
- [ ] Revalidar os mesmos nove casos de layout e a suíte focada de 39, mantendo a negação de supervisão e os 15 casos da página operacional. Ruby e frontend lint passaram em `bdb7e61d`; demais gates ainda pendentes. [Diagnóstico](docs/jrc_contact_center/native_after_call_navigation_fixture_followup_20261202.json).


### Control Desk — destinos renderizados e checks rápidos

- [x] Corrigir o stub de navegação para renderizar rótulos e verificar os quatro destinos exatos, sem substituir o requisito por mera contagem. A contagem com operação explícita já passou; a falha seguinte era o slot descartado pelo stub automático.
- [x] Antecipar lint frontend e Vue focado, mantendo os dois checks Ruby demorados byte a byte idênticos e obrigatórios após eles. Nenhum baseline, condição, contador ou runner alterado; 27 verificações estáticas passaram.
- [ ] Revalidar a fixture, os 15 casos operacionais e o restante da CI. [Diagnóstico e prova de preservação](docs/jrc_contact_center/native_navigation_rendered_stub_and_fast_checks_20261202.json).


### Control Desk — fuso nativo no cabeçalho da gravação

- [x] Encaminhar o fuso já retornado pelo catálogo autorizado e formatar a data do cabeçalho sem usar o fuso do navegador. Preservar o timestamp técnico original e evitar conversão por adivinhação se o fuso nativo não for suportado.
- [ ] Validar o caso existente com America/Sao_Paulo e o catálogo HTTP nativo nos quatro modos. Manter 28 casos do componente, 2731 Vue e 304 Chrome. O incremento ainda não integra a CI ativa de `1575e82a`. [Escopo](docs/jrc_contact_center/native_recording_identity_timezone_candidate_20261202.json).

- [x] Preservar o nome legado do fuso e acrescentar seu identificador IANA autoritativo nas duas respostas nativas. O frontend prioriza esse identificador, sem mapear nomes por adivinhação.
- [ ] Validar os dois exemplos HTTP existentes com Brasilia, seus escopos e a restauração do fuso da thread, mantendo todos os contadores. Nenhuma configuração de conta real é alterada. [Compatibilidade](docs/jrc_contact_center/native_recording_canonical_timezone_candidate_20261202.json).


### Control Desk — agente da chamada na gravação

- [x] Exibir o participante informado pela API nativa autorizada na aba Contexto, sem nova consulta ou inferência por ramal/usuário conectado.
- [x] Preparar provas de nome, ausência, retirada de acesso e resposta de outra origem; exigir as cinco capturas já geradas pelo cenário nativo.
- [ ] Homologar em Rails/Chrome no próximo SHA; não reutilizar a CI ativa de 1575e82a como aceite desta mudança. [Rastreabilidade](docs/jrc_contact_center/native_recording_attendant_candidate_20261202.json).


### Control Desk — reuso da invalidação de autoridade do layout pai

- [x] Confirmar que ContactCenterLayout já desmonta a rota ao revalidar conta, usuário e membership; manter essa proteção e seus 21 casos.
- [x] Preservar o checkpoint local 9c5c9483 e retirar sua proteção duplicada antes do push; não há vazamento confirmado na rota de produção.
- [ ] Conferir o artefato completo da CI atual. [Revisão e correção do diagnóstico](docs/jrc_contact_center/native_call_route_current_authority_candidate_20261202.json).


### Control Desk — navegação do chamado e orçamento do fluxo integrado

- [x] Verificar o artefato 15670897348 por SHA-256: 73 relatórios RSpec e 15 Vue positivos; Chrome 71 aprovados, um timeout e 232 não executados.
- [x] Exigir rota nativa e título antes/depois da recarga; manter readback HTTP 200, idempotência e negações.
- [x] Preservar os 304 cenários e os limites por ação; adequar somente o orçamento total do cenário encadeado de 180 para 300 segundos, conforme os horários reais de suas fases.
- [ ] Validar a correção e os ajustes locais agrupados na nova CI, após conferir o remoto e os 66 hashes protegidos. [Diagnóstico e provas](docs/jrc_contact_center/native_ticket_navigation_and_chain_budget_followup_20261202.json).


Control Desk: figura 11 com busca local no catalogo autorizado e popup nativo 5xl, selecoes ocultas preservadas e Enter sem envio. Matriz limitada com rolagem por teclado e recibos de geometria nos quatro modos preparados. CI 47006174508 falhou apenas na nova complexidade de index; hash de periodo extraido sem mudar contrato. 81 blocos Python/29 testes leves aprovados; novos testes nativos e Chrome ainda pendentes. Ver docs/jrc_contact_center/native_role_search_and_layout_candidate_20261202.json.


Control Desk: CI 47014193154/83e883b0 confirma 73 relatorios Rails e 15 Vue positivos (amplos 3787 e 2734/210), build/probe e 71 Chrome. A nova busca/matriz da figura 11 passou no desktop claro com persistencia real; demais modos pendentes. Proxima falha confirmou que oportunidades do fixture nao tinham unidade comercial, corretamente excluidas pela cobertura BUSINESS_UNIT. Correcao restrita ao seed, com nova regressao SQL e preflight de 50 casos preparados, sem alterar autorizacao do produto. Ver docs/jrc_contact_center/native_customer_records_fixture_scope_followup_20261203.json.


Control Desk: ausencia real de analise separada de indisponibilidade da fonte (D2-P0386-C01). Reautorizacao final preservada antes de revelar ausencia; sem inventar processamento, pontuacao ou transcricao. Testes Rails/Vue existentes estendidos, prova Chrome com HTTP/SQL reais e upstream Nico sintetico preparada. 81 blocos Python e 31 testes leves aprovados; validacao nativa e visual deste incremento ainda pendente. Ver docs/jrc_contact_center/native_quality_absence_candidate_20261203.json.


A CI 47026506996 confirmou 73 relatorios Rails e 15 Vue positivos (amplos 3788 e 2734/210), mas o Chrome ficou em 71 aprovados, uma falha e 232 nao executados. A tarefa foi criada com 200/recibo; a lista nao exibiu o vinculo. O componente descartava revisoes recebidas durante leitura; agora prepara uma unica recarga apos sucesso e invalida a fila em erro, troca de autoridade ou desmontagem. Sete regressoes Vue e a espera por GET real com request ID exato estao preparadas, sem alterar deadlines, idempotencia ou 304 casos. O Dockerfile final passa a declarar FFmpeg exigido pelos dois leitores existentes; oito testes estaticos passaram e a compatibilidade Alpine sera testada em container-base descartavel, sem construir imagem do produto. Nada disso concede aceite nativo antecipado. Ver native_manual_task_refresh_race_followup_20261203.json e native_audio_runtime_dependency_candidate_20261203.json em docs/jrc_contact_center.


A prova Alpine de 2bde4cd4 passou: Ruby 3.4.12, Alpine 3.24.4, FFmpeg/FFprobe 8.1.4, fd nos dois processos e hash PCM exato. Artefato 15690330146 conferido integralmente por SHA-256 935fff2e9f5562b14dcdb19e6f2a1a8e6419176a1362c6a85f2425ed1f4d6326; fontes conferidas contra os blobs exatos do commit, sem confundir CRLF local com LF do runner. O gate Ruby identificou duas novas infracoes entre 924 caminhos: alinhamento no probe e complexidade 8/7 no helper sintetico. Somente a indentacao e a extracao literal do predicado privado mudam; mesmas guardas e estados. O restante da CI, incluindo Chrome, nao foi executado e nao e aprovado por heranca. Ver docs/jrc_contact_center/native_runtime_and_read_state_lint_followup_20261203.json.


A CI 47044634033 passou o lint incremental dos 924 caminhos sem novas infracoes e repetiu a prova Alpine. Dos 525 Vue direcionados, 524 passaram; os 21 da lista de tarefas, incluindo sete regressoes de corrida/privacidade, passaram. Um novo teste de recuperacao de transcricao omitia a resposta de sucesso apos o terceiro clique. A preparacao agora fornece payload autorizado explicito; texto original, ausencia de alerta, tres consultas exatas e nenhuma reproducao continuam exigidos. Nenhuma mudanca do produto, exclusao ou reducao de casos. Rails amplo e Chrome nao foram executados nesta rodada. Ver docs/jrc_contact_center/native_transcript_recovery_fixture_followup_20261203.json.


CI 47047749545: 525 Vue aprovados; teste Rails de ausencia corrigido para exigir envelope completo com conta/versao, sem mudanca funcional. Novo aceite nativo e Chrome pendentes.


Figura 11: catalogo nativo do CRM exposto apenas com feature ativa, sem novos grants; tres regressoes Vue e persistencia API preparadas. Incremento separado, fora da CI 47052603152; aceite pendente.


CI 47052603152: 73 relatorios Rails e 15 Vue positivos; amplos 3788/2741. Chrome 71/1/232: seletor generico de heading tornou-se ambiguo apos a lista nativa correta carregar. Exigir h3 unico/nome exato preserva contraste >=4.5. Tarefa nativa comprovada no primeiro modo com GET 200, unico POST e recibo/SQL correspondentes; demais modos e aceite integral pendentes.


CI 47065935001: uma infracao nova no teste CRM (for...of proibido); mesma verificacao das quatro operacoes convertida para forEach. Regras mantidas. Artefato 15698624214 conferido; Rails/Chrome desta rodada nao executados.


Contexto do cliente: estados comerciais usam catalogo nativo sem reescrever status; preparado link real para negocio CRM, recarga e retorno a gravacao/chamado. Guardas nativas preservadas com store explicito apenas na fixture. Sete novas regressoes Vue, oito capturas por modo e checks de permissao/privacidade preparados; aceite nativo pendente. Relatorio: docs/jrc_contact_center/native_customer_crm_destination_candidate_20261203.json.


CI 47071569431: Rails, Vue, migrations, lint, assets e bootstrap passaram; Chrome falhou ao retornar do CRM porque a nova expectativa exigia somente o titulo do chamado. O componente nativo inclui #ID — titulo. Corrigida apenas a expectativa exata, preservando numero, titulo, permissao e demais assercoes. Sem aceite Chrome antecipado. Ver native_customer_link_label_QA_20261203.json.


Preparado complemento de confianca da analise: projeção do enum nativo confianca_analise (alta/media/baixa), separado de sentimento, transcricao e nota. Baixa gera aviso explicito de estimativa incerta, sem limiar inventado, acao automatica ou mutacao do original. Tres Vue e um caso nativo adicionais, preservando ausencias/valores invalidos e negacao apos troca de origem; os 304 casos Chrome ganham recibo e contraste nos quatro modos. Gates aumentados para 528 Vue dirigidos e 2750 amplos. CI do pai 47089989821 preservada; incremento ainda sem aceite. Ver native_analysis_confidence_candidate_20261203.json.


Privacidade dos filtros: apos negativa real da lista com perfil em cache inalterado, nomes de unidades e filas continuavam montados, embora o filtro de cliente fosse retirado. Os dois seletores nativos agora usam a mesma capacidade recordings_view. A retirada existente desmonta e invalida respostas antigas, sem mudar APIs, escopos ou consultas selecionadas. Regressao existente ampliada, sem aumentar contagens; aceite nativo e Chrome pendente. Ver native_recording_filter_denial_candidate_20261203.json.


Confronto visual das figuras 20/21 e captura nativa b28d1871: popup xl de 576px quebrava as cinco abas no desktop. Apenas RecordingDetailsDialog passa a usar 5xl ja suportado pelo Dialog nativo, preservando foco, scroll contido e ciclo dos modais. Teste existente reforcado; Chrome exigira largura real 960..1024px e uma linha de abas no desktop, limites horizontais de 390px no celular, nos dois temas. Sem mudanca global do Dialog, permissao ou aceite antecipado. Ver native_recording_popup_word_width_candidate_20261203.json.


Filtros aprovados de gravacoes: ultimo atendente identificado pelo ordenamento nativo; equipes atuais explicitamente vinculadas a fila, com rotulo de criterio atual. Reuso de escopos e autoridade nativa independente, sem concessoes. Preparados oito casos Rails, cinco Vue e quatro Chrome com CSV real e concorrencia PostgreSQL; aceite pendente. Ver native_recording_people_filters_candidate_20261203.json.


Protocolo aprovado: numero do chamado Service Desk vinculado. Preparada consulta por origem manual imutavel ou recibo automatico genuino, com TicketQuery/Policy e escopos nativos atuais; leitura compartilhada entre filtro/lista/historico. Sem busca por mesmo telefone/cliente, novos modelos ou concessoes. Doze casos nativos, um recibo automatico real, uma revogacao concorrente PG e extensao dos quatro modos Chrome preparados; aceite pendente. Ver native_recording_ticket_protocol_candidate_20261203.json.

- [ ] **CC-CLIENT-COMPANY-FILTER-20261203:** Seletor nativo da empresa do cliente, cobertura do Cadastro Mestre e vínculo explícito pelo contato; sete cenários Rails e extensões Vue/Chrome preparados. Sem aceite nativo até a próxima CI. Referência: docs/jrc_contact_center/native_recording_customer_company_candidate_20261203.json.

- [ ] **CC-QUALITY-READ-PROBE-20261203:** Falha de `de119980` isolada no observador Chrome de transcrição: caminho correto é `quality_review/transcript`. Correção sem alterar timeout ou API, com regressão do contrato e preservação do filho antes do fechamento. Artefato verificado e 74/308 Chrome aprovados; demais 233 não executados. Exige nova CI integral da candidata.

- [ ] **CC-CSV-AUDIT-BASELINE-QA-20261203:** Os novos filtros, empresa, protocolo e estados da análise passaram no desktop claro de `621e7b4b`. A validação posterior de CSV encontrou uma exportação legítima anterior na mesma conta. Preparada conferência por delta exato de IDs, preservando o histórico anterior e a exigência de dois novos eventos com ator/hash/IDs corretos. Sem alteração no produto ou auditoria. Exige nova CI e os 308 Chrome completos.

- [ ] **CC-RELATIONSHIP-HEADING-QA-20261203:** A CI de `bff919a8` aprovou os gates nativos e o cenário CSV corrigido, avançando para 75 Chrome aprovados. O título da atividade existe no cabeçalho do registro, na tabela e no painel lateral nativos. O probe passa a exigir o heading h2 exato do AgendaRecord antes/depois da recarga, sem escolher first/nth, alterar funcionalidades ou retirar as verificações de identidade, persistência, revogação e idempotência. Regressão leve preparada; nova execução integral dos 308 cenários ainda necessária. Ver native_recording_relationship_heading_QA_20261203.json.

- [ ] **CC-TEAM-POPUP-WORD-WIDTH-20261203:** Comparação real da figura 12 identificou seis abas em duas linhas no popup 2xl. Apenas a edição de equipe reutiliza o Dialog 5xl e seis colunas a partir de lg; celular e outros cadastros preservam seus limites. Testes existentes ampliados para largura/tema/overflow e os mesmos fluxos reais de criação, edição, participantes, recarga e cancelamento, sem aumentar ou reduzir os 308 casos. Incremento separado da CI ativa do pai ca3601fb; exige sua própria validação nativa antes de qualquer aceite. Ver native_team_popup_word_width_candidate_20261203.json.

- [ ] **CC-PERMISSION-FUNCTION-ROWS-20261203:** Figura 11: uma permissão nativa por linha funcional, com cabeçalho do módulo, a mesma operação/checkbox e rótulo acessível. Mantidos os direitos agregados, IDs, v-model, busca, revisão, persistência e recusas nativas. As verificações Vue/Chrome existentes e o gate dos quatro modos passam a conferir linhas únicas e recibos do popup de equipe; nenhum caso removido e nenhuma permissão criada. Incremento ainda fora da CI ativa ca3601fb e sem aceite nativo. Ver native_permission_function_rows_candidate_20261203.json.

- [ ] **CC-ACTION-PLAN-ORDER-20261203:** Figura 22: as mesmas tarefas e chamados nativos passam a preceder o histórico paginado, sem alterar fontes, permissões, recibos ou estados. Verificação Vue existente ampliada e o fluxo Chrome real exige a ordem visual após recarga com uma única tarefa persistida. Mantidos os 308 casos e todas as verificações anteriores; aceite depende da próxima CI do incremento, separado da CI ativa ca3601fb. Ver native_recording_action_plan_order_candidate_20261203.json.

- [ ] **CC-FINAL-EVIDENCE-GATE-20261203:** CI ca3601fb executou 308/308 Chrome (77 por modo), 74 relatórios Rails e 15 Vue positivos, mas o gate final falhou. Corrigidos contadores obsoletos das quatro capturas e seis arquivos/43 testes CRM, mais o sombreado da variável Path da matriz. Mantida a exigência de quatro contas: o cenário nativo de auditoria agora reutiliza o gerador existente para isolamento por modo e comprova negativa401 entre contas. Regressões leves executam os fragmentos reais do gate; nenhuma evidência antiga vira aceite da nova fonte. Exige nova CI de todos os incrementos agrupados. Ver native_final_evidence_gate_correction_20261203.json.

- [ ] **CC-RELATIONSHIP-AUDIT-CORRELATION-20261203:** Lacuna da figura22: preservar nos novos eventos nativos o UUID real já validado do registro no Relacionamento e retorná-lo apenas para a origem autorizada exata. Sem backfill, inferência de correlação histórica, novo ledger, privilégio ou alteração no Context compartilhado. Preparados três cenários API e a extensão da concorrência PostgreSQL real, com um único registro e o mesmo UUID nos recibos de criação/reuso. Chrome e gate exigirão a leitura nativa nos quatro modos; incremento separado da CI ativa285855a5, ainda sem aceite. Ver native_relationship_request_correlation_candidate_20261203.json.


- [ ] **CC-QUALITY-HEADING-CONTRAST-20261203:** Figura19: captura real ca3601fb mostra titulo escuro sobre fundo roxo; a tipografia global h1 define cor propria. Cor explicitamente branca apenas no modo de sentimentos, sem alterar CSS compartilhado, filtros, conteudo ou permissoes. O mesmo Chrome nativo verifica RGBA real e contraste >=4.5 em ambos os extremos opacos e validos do gradiente nos quatro modos; seis cartoes e todos308 casos preservados. 54 checks leves de workflow e23 de inventario aprovados; aceite nativo e visual ainda pendente. Ver native_quality_heading_contrast_candidate_20261203.json.


- [ ] **CC-NATIVE-FIXTURE-DIRECTION-QA-20261203:** Setas dos selects sobrepostas ao texto nas capturas ca3601fb: a fixture portuguesa omitia o dir=ltr fornecido por App.vue, necessario aos seletores ltr/rtl do CSS nativo. Acrescentado somente esse atributo HTML, sem alterar produto ou CSS compartilhado. Mesmo Chrome existente exige direcao e posicionamento computados em tres seletores nativos nos quatro modos;55 checks leves e23 de inventario passaram. Prova visual do proximo SHA ainda pendente. Ver native_fixture_direction_QA_20261203.json.


- [ ] **CC-NATIVE-LIBRARY-RETURN-EVIDENCE-20261203:** Figura18: o player preservado nao substitui a evidencia visual da biblioteca principal. O mesmo fluxo real de qualidade registra agora a pagina completa ao retornar pelo menu nativo, com20 linhas reais e modo/filtros conferidos. Preservadas as cinco imagens anteriores e todos308 casos; gate exige os seis estagios nos quatro modos.56 checks leves e23 de inventario passaram; nova captura depende da proxima CI. Ver native_recordings_library_return_evidence_candidate_20261203.json.


- [ ] **CC-NATIVE-ATTENDANT-COLUMN-20261203:** Figuras17/19: completar a coluna de ultimo atendente no mesmo quadro de gravacoes/qualidade e nos cards mobile. Mesmo ordenamento nativo e chamada/conta autorizadas, apenas ID/nome; sem participante identificado retorna ausencia real. Preservados todos os campos anteriores, filtros, escopos e contrato CSV. Casos Rails/Vue e quatro Chrome existentes ampliados para origem/empate/ausencia/retirada e persistencia apos pagina/recarga/qualidade.57 checks leves e23 de inventario passaram; aceite nativo pendente. Ver native_recording_attendant_column_candidate_20261203.json.


- [ ] **CC-NATIVE-NEW-SPEC-STYLE-QA-20261203:** Revisao previa dos incrementos detectou expectativas novas acima do limite7 do RuboCop. Agrupadas as mesmas comparacoes de ausencia/privacidade, UUID criado/legado e recibos concorrentes em tuplas exatas; nenhuma condicao, caso ou regra removida. Checks leves57/23 aprovados; lint Ruby oficial e testes nativos aguardam proxima CI. Ver native_new_spec_expectation_style_QA_20261203.json.


- [ ] **CC-ATTENDANT-UNKNOWN-SCOPE-QA-20261203:** A preparacao do caso sem atendente respeita AccessScope: retirar os vinculos de agente torna a chamada inacessivel no escopo pessoal. O teste primeiro exige lista vazia; apenas depois concede supervisao explicitamente ao perfil sintetico e exige ausencia real de atendente. Sem alteracao nas permissoes do produto, ampliacao implicita do escopo ou casos removidos. Check57 aprovado; execucao nativa pendente.


- [ ] **CC-PERMISSION-LABEL-CONTAINMENT-QA-20261203:** CI285855a5:74 relatorios Rails e15 Vue positivos,3824/2757 amplos; Chrome22 aprovados,1 falha real de overflow do popup e285 nao executados. Rotulos sr-only absolutos das novas linhas nao tinham ancestral posicionado local a matriz. Preparado apenas relative no contenedor do checkbox, preservando tabela/scroll/rotulo/grants. Mesmo caso Vue e quatro Chrome passam a exigir offsetParent local e dimensoes reais; criterio estrito de popup sem overflow permanece, com diagnostico anexado antes da falha.58 checks leves e23 de inventario passaram; nova CI integral ainda obrigatoria. Ver native_permission_label_containment_QA_20261203.json.

Control Desk: CI47236295807/9e21df46 falhou depois de92 exemplos Rails positivos porque dois totais do verificador ainda exigiam90. Inventario dos11 arquivos e tres casos de auditoria do Relacionamento preservados; totais exatos alinhados a92.59 regressoes leves,23 verificacoes do inventario Chrome e85 AST passaram. Prova offline reproduz a falha antiga e valida o novo gate sobre o JSON nativo preservado, sem simular aceite. Os308 cenarios Chrome nao foram executados nesta CI. Ver docs/jrc_contact_center/native_completion_count_followup_20261203.json.

Control Desk: figura19/D2-P0384-C02 com indicacao da ultima revisao humana autorizada na linha de qualidade. Reutiliza QualityReviewScope historico e ledger nativo; nao substitui sentimento/nota originais ou denominadores. Preparados2 casos Rails,1 Vue e extensao dos mesmos4 fluxos Chrome, com recarga, contraste e24 capturas que preservam as23 anteriores. Contagens exatas alinhadas a25 exemplos do arquivo nativo,536 Vue direcionados e2758 amplos/210 arquivos. Validacao nativa deste incremento ainda pendente; CI47239115660 continua no parent ea79ffbd. Ver docs/jrc_contact_center/native_quality_human_review_indicator_candidate_20261203.json.

Control Desk: cabecalhos dos detalhes e da correcao do Nico passam a exibir o ultimo atendente do DTO nativo autorizado, sem buscar outro usuario nem supor o agente autenticado. Mantidos os6 campos anteriores e acrescentado o atendente; ausencia e troca de chamada nao conservam nome antigo. Dois casos Vue existentes e os mesmos4 fluxos Chrome estendidos;61 verificacoes leves do workflow e85 AST aprovados. Sem novo caso/contador Vue ou Chrome neste incremento. Homologacao nativa pendente; CI47239115660 continua separada. Ver docs/jrc_contact_center/native_recording_popup_attendant_candidate_20261203.json.

Control Desk: CI47239115660/ea79ffbd verificou74 relatorios Rails e15 Vue positivos,3826/2757 amplos; Chrome70 aprovados,1 falha e237 nao executados. Probe e assets passaram. Falha localizada na suposicao do teste de que a troca para qualidade manteria pagina2: changeMode nativo volta a pagina1. Mantida a prova de uma linha na pagina2 e acrescentada conferencia exata das20 linhas/nomes/IDs da resposta nativa na qualidade, total21 e recibo vinculado ao mesmo CSV. Sem alteracao funcional, timeout maior ou criterio reduzido; mesma cobertura308 exige proxima CI.61 checks leves,23 de inventario e85 AST passaram. Ver native_quality_mode_pagination_QA_20261203.json.

Control Desk: aceites limitados aos casos desktop-claro ja executados emea79ffbd: popup nativo de equipe1024px,6 abas em uma linha, participantes e dados gerais persistidos sem participacao implicita nas filas; matriz de permissoes1024px sem overflow externo, rotulos absolutos contidos, mesmas10 operacoes e CRM401→200→401 apos selecao explicita e restauracao. Dois PNGs e recibos extraidos do artefato foram efetivamente conferidos, com hashes e5 arquivos de fonte identicos ao parent8215fbc8. Isto nao promove os554 requisitos nem substitui os outros3 modos/308 casos/gate final. Ver native_team_and_role_bounded_UI_evidence_20261203.json.

Control Desk: D2-P0386-C01/figura19 com leitura opcional do estado registrado em chamadas_pabx.status quando o detalhe nao possui analise. Reutilizado GET existente com422, sem criar endpoint/modelo/migration/grant ou interpretar status_monitoria como processamento. Estados nativos processando/erro/concluido e ausencia not_reported; nao comprovam heartbeat. Ator autenticado, escopos atuais e identidade revalidados depois do I/O externo fora do mutex. Preparados19 novos exemplos Rails (inclui1 corrida PG com backends distintos),3 Vue e extensao dos mesmos4 Chrome (308 totais), com18 capturas por modo preservando as6 anteriores.62/23 checks leves e85 AST passaram; testes nativos aguardam proxima CI, separados da atual47328022754/625873ea. Fornecedor simulado apenas nas provas sinteticas, sem homologacao externa. Ver native_processing_state_candidate_20261204.json.

- 2026-12-04 — CI47328022754/source625873ea reached71 Chrome passes before the old playback table expectation failed (7 expected /8 native columns including last attendant). Preserve the actual column and assert all8 exact Portuguese headers; all308 cases and the remaining native playback/audit assertions remain mandatory. New processing-state increment remains native/browser-pending. Evidence: docs/jrc_contact_center/native_recording_table_header_QA_20261204.json.

- 2026-12-04 — CI47344290923/ac5d9f55 stopped at incremental Ruby lint:6 new offenses in4 processing-state sources/specs (938 inspected paths). Only explicit assignment, protocol-row helper extraction, unchanged authorized original render extraction and stub-chain alignment were prepared;26 unrelated formatter suggestions were not applied. Eight early Vue reports passed, while native Rails/broad Vue/Chrome did not execute. Native revalidation remains required. Evidence: docs/jrc_contact_center/native_processing_state_lint_followup_20261204.json.

- 2026-12-04 — Control Desk Reports: replace catalog fallback and absent-as-zero with actual native facts/unknowns; measured zero remains valid, count and TMA semantics corrected. Clear data on account/profile/actor changes; apply native from/to period without inventing unit filters or export. Prepared13 Vue cases plus native date/scope/no-report-authority assertions within the same308 Chrome cases/four modes, not simulated external PABX acceptance. Light62/23 tools and85 AST passed; exact-SHA native/browser acceptance pending. See docs/jrc_contact_center/native_reports_observations_candidate_20261204.json.

- 2026-12-04 — Prepared opt-in exact-SHA Control Desk image homologation job, independently bound to prior74 Rails/15 Vue/308 Chrome native evidence. Preserved original native workflow verbatim except explicit selector/early tool checks; image never starts on push. Hosted Linux only,8GiB/3GiB admission/750reserves, no registry permissions/login/push, existing image/Backoffice smokes plus real built-app native login/CRUD/access UI. Tool15+5+4 checks passed; Linux syntax/lint, final-SHA native evidence, image construction and smokes remain mandatory and pending. No image or registry digest claimed. See docs/jrc_contact_center/isolated_image_homologation_preparation_20261204.json.

- 2026-12-04 — Anticipated existing no-nested-ternary rule in Reports before publishing: preserve presentation with explicit status branches/details array. Complete current frontend config checked against only the two affected files using existing dependencies, fix=false and256MiB Node heap;0 errors/warnings in5seconds. No lint rule/config modified and no product tests/build executed on Windows. Native final-SHA validation still required.

- 2026-12-04 — Independently accepted native CI47347646161/source2e122d59: artifact15862086628 SHA256d525d0ded84a6098f5751a52a41bf0d4825704dcfc5b8ef126d19da0794c33c2;74 Rails/15 Vue reports valid,3846/2761 broad cases,308/308 Chrome across all4 modes. Rechecked source-bound review/Task/pagination/CSV receipts and viewed12 original screenshots. One mobile-dark picker image was captured during lookup loading; strengthened the existing case to await the real native selected name and enabled/nonloading field before capture. Same308 cases, no timeout/stub weakening. Current Reports/image-tool changes still require a new exact-SHA CI; whole554/Parte1 and external providers not accepted. See native_all_modes_acceptance_2e122d59_20261204.json.

- 2026-12-04 — CI47378356480/source82791abd stopped at one Style/IfUnlessModifier in the synthetic image seed.15+5 Python and4 Node guard tests and Linux Bash/Ruby syntax passed; later product/Rails/Vue/Chrome were skipped, not accepted. Corrected only the single-body if into a modifier, within150columns. Artifact15863361854 SHA256bb9f405a7f6286e8519f2d12924509ad1bd785cab0da9137e1b17742ef2ccc61/logs retained. Raw API confirms image_candidate skipped with steps[] and no runner; connector steps:null is only normalization, and the strict raw-API verifier was not weakened. No image build/publication/deploy.

- 2026-12-04 — CI47379976006/cb933689 passed Linux image guard/syntax/Ruby seed lint and92 native-notification Vue cases, then stopped at2 alignment offenses on the same continued DailyFact fixture line. Aligned with its first argument; no value or logic change. Artifact15861804769 SHA25617f871a2c2bc2a22921ca3315a317c20109498c444bee882579c18ae6571922b preserved. Remaining Rails/broad Vue/308 Chrome stayed unexecuted, not approved.

- 2026-12-04 — CI47381635759/93ec5168 passed prior lint and reached52 navigation Vue cases (51passed/1failed); Reports12/13. The failure reads child render props before the Vue update flush, not after an authorization response. Strengthened with a deliberately unresolved read: after rendering require unknown observations and loading=true while permissions are pending, then reject and require unknown/error/loading=false. Same13 cases/52 targeted/2774 broad/308 Chrome. Source logic and all safety assertions preserved; light ESLint0errors/0warnings. Artifact15865880176 SHA2568c593f0cebdc666e8f65e81f0573b04d6119c73d80b131a1839d19f2395f20e2 retained.

## PAUSE-WITHDRAWAL-20261207

- User approved: every pause blocks new-call eligibility; show a checked disabled option and explain the call/ACW transition.
- Preserve backend/catalog/legacy behavior; do not add a new policy flag or provider command.
- Added one Vue regression and extended the existing four-mode native pause case; exact new SHA validation pending.
- Preserve native run 47855678706 for its original SHA; repin image infrastructure only after the final increment passes.

- Extended the approved pause policy to each catalog row (Word figure7), with checked/disabled editor and four-mode assertions.
- Shared routeHelpers (26) and permissionsHelper (9) regressions are now mandatory alongside all10 CC navigation cases; main Vue contract increases to2818/213 files without removing any cases.
- A new workflow-guard regression rejects removal of these existing shared tests even when aggregate counts remain present.

- [ ] **CC-RECORDING-ARCHIVE-LINT-20261207:** Corrigidas as 29 infrações novas identificadas na CI 47885163776, mantendo validação, escopos, concorrência e recibos. Grupo Vue antecipado: 562 casos/35 arquivos, sem retirar os 539 anteriores. Popup condicionado à autoridade atual. Ferramentas locais aprovadas; aceite nativo e Chrome aguardam nova CI. [Diagnóstico e limites](docs/jrc_contact_center/recording_archive_lint_candidate_20261207.json).

- [ ] **CC-TIMED-INVENTORY-QA-20261207:** A CI 47890057196 executou os 140 exemplos de revisão humana sem falhas; o gate reteve o SHA porque duas cópias ainda exigiam 139. Mapas alinhados ao oitavo caso de origem temporal, com regressão contra mapa antigo e relatório de 139 casos. Nenhuma aplicação/permissão alterada; nova CI integral obrigatória. [Evidência e limites](docs/jrc_contact_center/timed_transcript_inventory_QA_20261207.json).

- [ ] **CC-CLEAR-FILTERS-QA-20261208:** Falha da CI47895226943/8d4963f0 localizada na assercao de20 linhas durante recarga autorizada, antes da resposta da lista. Piloto isolado48055727302 passou87Vue e4Chrome nos4modos com o mesmo codigo da aplicacao; ZIP16165797271/SHA256a7693ac3...607824 recuperado e conferido em memoria, sem arquivo no C:. Assercao de20 linhas preservada e resposta200/coorte exata acrescentadas. Ferramentas68+16 passaram; nova CI integral308 ainda obrigatoria antes do Docker. [Diagnostico e limites](docs/jrc_contact_center/recording_clear_filters_QA_20261208.json).
- 2026-12-08 — Customer360/Relationship audit SQL: shared native authorized ID relations through per-statement Arel CTEs, retaining current account/BUSINESS_UNIT/source/snapshot/JSON checks and the14s timeout. Directed Linux run48114467694 independently verified36 Rails,87 Vue and28 Chrome (all four modes), zero failures/pending/flaky; artifact16196390468 SHA2562df4a383e4a2ae0b55debf7c4b744dd3996fb25edce864b2f3b136d799672180. Native audit sample2,586,940bytes/865.963ms; not a production latency claim. Preserved the prior three-file experiment and66 sealed paths. Quality preflight now147 (retains140 plus7 regression cases), broad Vue214files; no acceptance weakening. Full exact-SHA308 and protected image/8UI still required. No whole figure/554/vendor acceptance. See docs/jrc_contact_center/customer360_audit_query_QA_20261208.json.
# Control Desk — continuidade integrada em 09/12/2026

- [x] Reler os dois Word, conferir hashes, imagens e todas as referências literais; consolidar 554 IDs/23 figuras em uma matriz com origem individual preservada. Cinco regressões leves de proveniência aprovadas. Nenhum aceite funcional novo concedido pela consolidação.
- [ ] Validar os modelos estruturais no editor nativo de URA: fila, menu DTMF e calendário, apenas em fluxo novo vazio, sem referências ou tempos operacionais presumidos. Mantidos importação/exportação, versões, simulação, permissões e bloqueio de publicação sem contrato.
- [ ] Validar os atalhos de 15 segundos do player existente, habilitados somente no detalhe do Control Desk; sem reprodução automática nem concessão de download. Testes preparados para limites reais, troca de mídia e preservação da autorização.
- [ ] Concluir a CI dirigida corrigida, publicar o checkpoint somente após os resultados exigidos, executar nova CI integral no SHA final e atualizar os aceites literais. A primeira QA falhou corretamente em cinco guardas de banco de concorrência; corrigida a preparação, não a guarda. Main, candidata publicada, 66 caminhos e experimentos anteriores preservados.
- [ ] Prosseguir na conciliação das avaliações históricas e demais lacunas internas; os 308 casos e a imagem de `3c25e85d` não aprovam automaticamente este delta. PABX/ACK, síntese Nico e parâmetros operacionais externos continuam separados. Sem GHCR, merge ou deploy.


### 2026-12-09 — Contrato Word integrado e revisão literal

- Os dois Word compõem um único Control Desk: 554 IDs, 752 origens literais, 23 posições visuais em cada arquivo. Atualizações explícitas de legenda não apagam funções da base.
- Onze cláusulas de Ações e Histórico tiveram sua implementação nativa localizada e vinculada a código/testes específicos, sem novo aceite. Não recriar os fluxos. Contagens canônicas: 91 implementadas com aceite histórico, 12 implementadas aguardando aceite literal, 422 parciais, 13 pendentes, 16 bloqueadas.
- Templates de URA e controles de áudio novos continuam pendentes de aceite Chrome. A QA passou 132 Rails + 5 concorrência e 86 Vue, lint e build protegido, mas o filtro Chrome não coletou casos; seletor corrigido com inventário estrito de 16 identidades. A tentativa seguinte foi bloqueada por HTTP 404 externo no pacote Ubuntu libheif-dev, antes dos testes. Nenhum sucesso integral atribuído.
- Sem push do produto até validar a correção dirigida, sem build Docker novo, GHCR, merge ou deploy.


### 2026-12-09 — Recuperação limitada de pacote Ubuntu indisponível

- Corrigida a preparação APT para renovar índices assinados e repetir somente downloads com HTTP 404 reconhecido, no máximo duas instalações por mirror HTTPS aprovado (seis no total). Erros de assinatura, hash, certificado, dependência e códigos desconhecidos interrompem imediatamente. Mesmos pacotes, quatro suites, keyrings e limites de rede.
- 29 regressões leves do parser/fontes passaram. O fluxo Bash terá testes herméticos no Linux antes da instalação real, sem sudo/APT reais nos testes unitários; a disponibilidade real e a integridade continuam obrigatórias na etapa seguinte.
- Nova QA direcionada exigirá as mesmas 16 identidades Chrome e os recibos nativos, sem promover os 554 requisitos por contagens. Checkpoints anteriores e 66 caminhos preservados.


### 2026-12-09 — Seleção gráfica da transcrição nativa (candidata)

- Linha temporal interativa no componente existente de transcrição, com intervalos posicionados somente pelos timestamps validados da mesma chamada/áudio. Clique/Enter/Espaço reutilizam o seek nativo; não iniciam reprodução, buscam outra mídia nem reprocessam análise. Sem áudio com SHA correspondente, os pontos permanecem indisponíveis.
- Não há curva ou classificação emocional inventada: a limitação da fonte é explícita. Requisitos D1-P0215-C01, D2-P0394-C02 e D2-P0399-C01 recebem implementação interna parcial e cenários preparados; aceite depende de CI/Chrome. Mesmas APIs, permissões, auditoria e 308 identidades preservadas.
- Dois novos Vue preparados (transcrição 27; conjunto amplo esperado 2854/215 arquivos; preflight de gravações 567). Estendido o caso Chrome temporal existente nos quatro modos, com posição real 85s e verificação de sincronização sem novas consultas.
- QA anterior resolveu APT e passou 137 Rails/86 Vue, mas o novo teste de modelo de URA tentou reabrir o registro mantendo o filtro do rascunho anterior. Corrigida apenas a navegação do teste pelo filtro nativo, mantendo 201, persistência, revisão e escopo obrigatórios. Próxima QA agrupa esses casos e os trechos temporais.


### 2026-12-09 — Remuneração declarada no catálogo nativo de pausas (candidata)

- Acrescentada escolha opcional por motivo: não informada/remunerada/não remunerada. Ausência antiga não vira falso; falso explícito permanece armazenado. Mesmos serviços, conta, revisão, auditoria e opt-in do catálogo, sem regra salarial ou parâmetros corporativos presumidos. O snapshot da pausa preserva a política declarada na ocasião.
- Cinco exemplos Rails e três Vue preparados; quatro casos Chrome existentes ampliados para persistência/recarga/cancelamento/legado. Aceite ainda pendente. Conjunto amplo esperado 3877 Rails e 2857 Vue/215 arquivos, sem retirar cobertura; preflight de gravações 567 e 308 identidades Chrome mantidos.
- QA agrupada preparada: 179 Rails incluindo 42 de catálogo, 134 Vue/9 arquivos e 24 Chrome, com lint nativo incremental dos três Ruby, permissões atuais e provas independentes por modo. Sem CI concorrente nem aprovação por documentação.

### 2026-12-09 — Conciliação funcional da figura 20 durante a QA

- Cinco cláusulas antes marcadas como pendentes foram conferidas individualmente no código existente: cinco abas na mesma gravação, abertura da revisão humana, ações nativas de chamado/Relacionamento, qualidade separada do sentimento e autorização independente do contexto. Classificadas como implementadas sem aceite, com caminhos e hashes próprios; nenhum fluxo foi recriado nem requisito aprovado por contagem.
- Matriz atual: 554 IDs, 752 origens e 23 figuras; 91 aceites históricos, 17 implementadas sem aceite, 422 parciais, oito pendentes e 16 bloqueadas. A QA 48323876709 valida o overlay exato da candidata; não substitui a CI integral do SHA final.

### 2026-12-09 — Proveniência da análise no popup existente (candidata)

- Identidade da inferência, estado literal informado pela origem e SHA-256 da fonte passam a aparecer na aba Análise do Nico, reutilizando o DTO autorizado existente. Nenhum endpoint, campo de fornecedor, mutação, concessão ou estado de sucesso foi criado. Versão humana permanece separada; valores ausentes não viram conclusão.
- Duas regressões Vue preparadas e retirada imediata dos metadados em revogação ampliada no teste existente; quatro casos Chrome nativos passam a comparar UI com GET e com a primeira revisão persistida. Lint antecipado dos seis arquivos do incremento sem erros ou avisos novos. Testes nativos desta alteração ainda não executados; não estão na QA48326119235 atualmente em curso.
- Próxima candidata exigirá 3877 Rails, 2859 Vue/215 arquivos, 569 no preflight de gravações e 308 Chrome, além dos oito casos de aplicação completa somente depois da CI final. Relatório: docs/jrc_contact_center/native_analysis_source_identity_candidate_20261209.json. Nenhum aceite novo concedido.

### 2026-12-09 — Evidência literal de permissões e espera HTTP da URA

- Aceites pontuais D2-P0245-C02/C04: quatro casos Chrome históricos recuperados, quatro modos visualmente conferidos, sete fontes nativas sem alteração e mesmo teste após formatação Prettier. Categorias preservam seleção e salvamento exige revisão/confirmacão com GET real. Figura11 inteira continua parcial. Matriz:93 implementadas com aceite,17 sem aceite,420 parciais,oito pendentes,16 bloqueadas;554 IDs e752 origens preservadas.
- QA48326119235:179 Rails/134 Vue, lint nativo e build protegido aprovados; Chrome0/24, primeiro caso falhou e23 não rodaram. A espera comparava URL exata sem query e exigia q ao mesmo tempo, embora a lista já mostrasse o novo rascunho. Corrigido apenas o predicado observado;200, IDs exatos, reload, revisão1 e escopo permanecem obrigatórios. Onze testes utilitários anteriores preservados, sete adicionais aprovados (18 totais).
- Relatórios:docs/jrc_contact_center/native_role_literal_acceptance_20261209.json e native_ivr_filtered_response_QA_20261209.json. Nova QA deve incluir os metadados de análise preparados depois, sem reutilizar134 Vue como aprovação dos154 novos. Sem push do produto até validação dirigida.


### 2026-12-09 — Navegação nativa da distribuição da equipe (candidata)

- O atalho de distribuição da fila vinculada abria regras de entrada. Corrigido para Gestão de Filas existente, com busca da fila, página 1, retirada do status antigo e preservação do contexto de retorno da equipe. Horários também preservam o contexto. Nenhuma API, concessão, participação ou comando PABX foi acrescentado.
- Oito Vue preparados (um novo) e quatro casos Chrome existentes ampliados: GET autenticado da fila exata, editor nativo, mesma unidade, temas, ausência de transbordamento e nenhuma participação criada. QA48332342641 não contém este incremento; aceite continua pendente.
- Inventário final exigido: 3877 Rails,2860 Vue/215 arquivos,308 Chrome. Gate exige recibos e duas capturas por modo; 71 testes do workflow e18 do verificador passaram. Os 66 caminhos protegidos foram novamente conferidos por SHA-256. As três cláusulas relacionadas permanecem parciais; capacidade/configuração externa de DAC não foi presumida.


### 2026-12-09 — Aceite literal limitado da sincronização temporal

- QA48332342641:179 Rails,154 Vue e24 Chrome aprovados; leitura independente repetiu todas as validações e confirmou os32 hashes do overlay contra2f752402. Os129 JSON,32 PNG originais e log sanitizado foram preservados e recuperados do repositório privado (0c9102a8), com SHA-256 integral c8e9e8c0982734a4a394efdeaedff10617d7c70459e28a2303a9eb05c9c7ee27.
- Quatro aceites literais: D1-P0215-C01,D2-P0394-C01,D2-P0396-C01,D2-P0399-C01. Quatro modos efetivamente conferidos: fala e ponto do gráfico movem áudio/indicador para85s de uma fonte real de90s, com tolerância0,05s, sem autoplay, nova mídia, edição ou reprocessamento. Nenhum sentimento por trecho foi inventado. Figura20 e candidata inteira continuam parciais.
- A análise por trecho ainda tem lacuna interna: o cliente Nico existente produz sentimento agregado. A extensão de produção/validação/apresentação por segmento precisa ser implementada; a homologação real do fornecedor é dependência adicional. Não classificada como bloqueio exclusivamente externo para ocultar desenvolvimento pendente.

### 2026-12-09 — QA de equipe exige cobertura própria

- Rodada48344529992 aprovou14 Rails,23 Vue,lint eassets; Chrome0/4 (um422, três não executados). A equipe genérica não possuiTeamScope, e a coberturaGROUP do ator não deve ser herdada. Segurança preservada.
- O cenário mantém essa rejeição e verifica vínculos vazios. O caminho permitido usa equipe sintética independente comTeamScopeBUSINESS_UNIT explícito, na mesma unidade da fila. Sem membros, concessões operacionais ou participação. Fixtures continuam exclusivas deGHA e banco descartável. Sem alteração de autorização, API ou dados reais.
- Novo gate exige ambos os resultados (422 sem cobertura e200 com vínculo válido), mesma navegação econtagens. Inventário amplo3877 Rails/2860 Vue/308 Chrome preservado; aprovação positiva ainda pendente.


### 2026-12-09 — Equipes validadas e Nico por trecho em QA

- QA48349574369:14 Rails,23 Vue e4 Chrome aprovados. Os49 arquivos da próxima QA não alteram esse aceite limitado da navegação de equipes. A rodada anterior validou os36 blobs de2dbadf17, rejeição422 semTeamScope e vínculo200 com coberturaBUSINESS_UNIT explícita, sem concessões ou participação. As quatro capturas de gestão nativa foram conferidas visualmente;15 arquivos de evidências recuperados e verificados no privado1313de4f. DAC/PABX completo não foi declarado homologado.
- Checkpoint8dcbb361 implementa sentimento estimado por trecho na mesma requisição Nico existente: IDs exatos, confiança qualitativa, modelo efetivamente informado e vínculo a chamada/texto/áudio/timeline. Não cria tempos nem reutiliza sentimento agregado como classificação de cada fala. Legado, limites do snapshot e permissões preservados.
- QA48356753327 em andamento, infraestruturae35815fd e49 blobs remotos conferidos contra8dcbb361.110 Vue e4 Chrome exigidos; Rails deve executar todos os exemplos coletados dos15 arquivos nativos, com contagem positiva e zero falhas/pendências/erros. Lint leve passou; nenhum aceite literal novo antes da prova nativa. Integração real com fornecedor continua distinta desses testes internos.


### 2026-12-09 — Continuação exclusivamente remota e aceite dos trechos Nico

- A árvore Git f790f6f43e5914794a96819bb0e4f90ea622a548 preserva integralmente o checkpoint local4534528a em branch remota própria. Checkout,66 arquivos protegidos, main e candidata3c25e85d permanecem intactos.
- QA48365136883 passou213 Rails/110 Vue/4 Chrome, sem falhas/pendências/erros. Artefato16316916803, SHA-256d5d4bb3235b124c434a3cb697883114e639c16e7f3a1d427c85d06ef9224db8e;25 arquivos/91 entradas originais recuperados e verificados no privado1424b5cd. Continuidade e arquivador autônomo preservados nodcf3ca6c.
- Quatro cláusulas literais sobre tempos, locutor, estimativas e gráfico foram confrontadas com as quatro capturas originais e os relatórios nativos. Matriz:101 implementados,17 sem aceite,417 parciais,3 pendentes,16 bloqueados=554.752 origens preservadas; nenhuma figura ou Parte1 declarada concluída.
- Próxima validação direcionada exige controles reais de reprodução/pausa/velocidade/volume, além da seleção/persistência/cancelamento de perfis de pausa. Asserções e recibos acrescentados, ainda sem aceite de execução.
- Nico por motivo continua uma lacuna interna: a figura10 pede classificar atendimento, resumir e sugerir ações. O callback Nico do Service Desk não substitui esse fluxo de voz. Contratos e operações reais externas permanecem separados.
- Não houve build Docker novo, GHCR, merge, deploy, alteração em produção nem gravação do desenvolvimento no C:.

### 2026-12-10 — Aceites literais limitados de áudio, metadados e perfis

QA48542857409:265 Rails,131 Vue,8 Chrome e3 probes PostgreSQL verificados independentemente; ZIP SHA-256 3de3b1430275898772842607779acca294303c1e27106963e0947aa4ab702cbe e31 arquivos privados recuperados (41d27eff). Seis cláusulas receberam aceite literal com fontes inalteradas no checkpoint 8d803cb778cbae16c91ba5821d3b02e7757d20c2; não há aceite integral da candidata ou figura. A decisão de síntese usa o provedor da conta apenas quando suportado: os16 bloqueios históricos foram reclassificados em10 integrações internas parciais e6 funcionalidades pendentes, sem alegar implementação. Matriz preserva554 requisitos/752 origens:107 aceitos,15 sem aceite,425 parciais e7 pendentes. Homologações externas, executor Nico por encerramento, revisão individual restante e308+novos Chrome/Docker continuam necessários.

### 2026-12-10 — Retentativa e vínculo exato da análise Nico

- O retry passa a registrar processando sob o lock nativo antes do download, preservando a leitura sem escrita de análises concluídas.
- A revisão identificou respostas Supabase da mesma conta, mas de outra chamada, aceitas no registro ou na conferência do pai. A correção exige também call_id/id exatos antes de devolver o registro ou gravar transcrição, análise e status. Seis regressões novas;13 exemplos de escopo e18 do Processor. Nenhum endpoint, permissão, timeout, migration ou SQL alterado.
- Gate nativo de conclusão ampliado de132 para145 exemplos, com inventário obrigatório por arquivo e regressão estática contra a remoção dessa cobertura. Não é aprovação antecipada da figura10 nem homologação externa.
- A referência histórica20261125060000 permanece intacta; seu caminho está protegido por teste. Próxima QA direcionada é exclusivamente backend, com278 Rails/131 Vue/3 probes PostgreSQL esperados; os308+novos Chrome eDocker final permanecem obrigatórios.

### 2026-12-10 — Contrato de síntese vinculado ao provedor da conta

- Candidata separada implementa configuração opt-in explícita no provedor nativo selecionado, validação de texto/voz/velocidade/entonação suportados e cliente de áudio limitado por bytes/tempo. Sem fallback, modelo implícito, redirecionamento ou repetição automática de requisição incerta. Autoridade e configuração são revalidadas antes/depois do HTTP.
- O adaptador Speech legado documentado tem retirada em06/01/2027 e falha fechado nessa data. Modelos Realtime não são enviados a esse endpoint. Nenhum provedor foi ativado nem recebeu chamada real.
- Quarenta e oito exemplos preparados; validação nativa pendente. Esse incremento não entrega ainda o assistente, recibo durável, prévia autorizada ou salvamento/versionamento Nico. As cláusulas continuam sem aceite; não são disfarçadas como homologação externa concluída.
- A falha do teste novo de retry era a mistura de receive ordenado e have_received no mesmo método. Expectativas ordenadas agora preservam processando → download → concluido, com conclusão exatamente uma vez.

### 2026-12-10 — Entrada nativa de gravações para o executor Nico

- Candidata isolada reutiliza a relação de gravações autorizada, o leitor nativo de PABX e o motor existente de transcrição/análise. Não converte identificadores por telefone, não cria URL fictícia, não inventa endpoint e não muda o fluxo legado.
- O adaptador exige chamada encerrada, revalida origem/conexão/conta/unidade/ator e permite aplicar a autoridade do encerramento dentro da leitura nativa. O engine permanece compartilhado, incluindo lock por chamada, limites, resultados originais e leitura sem regeneração do legado.
- Vinte e quatro cenários preparados em banco nativo, com transporte binário e IA substituídos explicitamente. Validação ainda pendente. Faltam a opção versionada por motivo, a intenção/resultado duráveis e a orquestração do executor; nenhuma dessas lacunas é chamada de homologação externa concluída.


### 2026-12-10 — Configuração de voz e consulta por unidade

- Configuração explícita conferida em157d9179/CI48611490672:364 Rails,158 Vue,3 probes PostgreSQL e12 Chrome (4 da configuração), sem falhas/pendências. Evidências no privado60ee6ffa. Aceite limitado à configuração, sem geração externa ou conclusão da figura5.
- Proteção da API genérica contra alteração da voz sem revisão e perda concorrente:21 casos de API e2 disputas PostgreSQL. CI48626084769 encontrou5 infrações Ruby; CI48628056944 reduziu para1. CI48629918965 aprovou38 caminhos sem novas infrações,158 Vue e372/373 Rails; as duas disputas foram comprovadas. O teste restante contaminava headers compartilhados com o override de JSON GET. cb8e2ba5 preserva401 nos sete endpoints e verifica o verbo real; seu pré-teste48635445977 passou actionlint/Bash/Ruby/RuboCop e o artefato16449598900 foi recuperado por SHA2564f62c620dfcbed9fe135372f20fb70143011e23a872f04cbf7bfd8783262e20c.
- QA48636195821: etapa Rails, cinco probes PostgreSQL e build protegido dos assets passaram; Chrome e conferência independente final ainda pendentes neste registro. Isso não aprova a candidata inteira.
- Próximo incremento preparado: consulta das opções de voz por unidade autorizada, com12 casos de API, sem chamada externa ou concessão administrativa. Sua própria validação ainda é obrigatória.
- Permanecem internos o rascunho/resultado durável da síntese, prévia/salvamento com origem imutável e orquestração Nico por encerramento. PABX/ACK e fornecedores reais continuam separados. Matriz conserva554 IDs,689 avaliações,752 origens e23 figuras. Sem aceite integral, Docker novo, GHCR, merge ou deploy.


## 2026-12-11 — Current-unit voice capability API: scoped native acceptance

- Producta2c519da2a5ceee1b1a6c2ebda3d1b8e036f3f51; infrastructure94caf9a9fc862ddcdd2a05502d2e92b1b46c2404; CI48655309555 passed47/47 native examples (12new API +35reused audio/account-provider regressions). Independently verified artifact16459743776/SHA25684e7784391bd84dd796cd1ef7a3494e00ce51f905a70a44f7e11987438fa2f29,104 source hashes, exact collection/execution identities, three changed Ruby paths with no new offenses and fresh audio schema receipt.
- Reused AudioLibraryAccess current account/unit/configure authority and existing account speech configuration. No credentials, provider call, audio/usage/audit writes or administrative grants. Foreign units, current revocations and disabled feature/provider are denied.
- The two failed assertions were corrected against the unchanged native422 parameter-error contract. Their failed runs remain historical, not approvals.
- Four assessments across figures5/6/16 now reference this exact native proof.554unique requirements,689assessments and752Word origins retained; statuses remain107implemented/15without literal acceptance/425partial/7pending. No whole figure or Part1 is accepted.
- Remaining internal: durable generation/outcome, operational Nico wizard/preview/native immutable save, ending-specific Nico opt-in/executor. Real speech/PABX homologation is separate. Full3955Rails/2899Vue/312Chrome and eight image-UI scenarios are prepared release requirements, not results from this47-case scope.
- Main, protected local files/checkouts, production, Docker/WSL/5379, registry and deployment are untouched. Only result metadata is recorded here; new raw-evidence archival still requires its separate explicit approval.
- Report: docs/jrc_contact_center/unit_speech_metadata_native_verified_20261211.json.


## CC-NATIVE-RECORDING-LOAD-20261214 [WIP]

- A CI privada 49379684888 aprovou oito cenários nativos de aprovação/consentimento. A extensão Service Desk/Cliente 360º falhou ao exigir linhas enquanto a nova página ainda carregava a lista Rails; captura preservada em Actions.
- O helper aguarda o corpo da resposta autenticada exata e exige conta, página, total 21, vinte itens e as mesmas vinte linhas no DOM. Nenhum timeout de banco ou critério de aceite foi alterado.
- Native Rails/Vue são reutilizáveis somente mediante a equivalência de código e hashes já verificada; o novo helper Chrome ainda exige execução. Não representa aceite da Parte 1.

- Segunda execução dirigida 49384407270 parou na abertura inicial do chamado, antes de alcançar o protocolo: o mesmo limite de cinco segundos se aplicava à página ainda carregando. Agrupada a sincronização das três entradas nativas em um helper que valida o corpo da API e as mesmas contagens/IDs no DOM. Nenhum teste reduzido; nova prova ainda necessária.


### 2026-12-14 — Destino NICO e revisão agrupada Chrome (candidata em validação)

- Preparado o destino NICO no editor/executor nativo, com definição explícita, permissões atuais, admissão durável e recibos independentes. ACW e demais destinos continuam independentes do NICO.
- Revisados conjuntamente os seis pontos de entrada Chrome e auxiliares: esperas exatas da API em 19 pontos adicionais, nove regressões do matcher e fechamento de duas páginas já concluídas; sem reduzir asserções, reserva de recursos, filtros ou cenários concorrentes.
- A última QA executou quatro cenários desktop SD/Relacionamento aprovados; interrompeu o mobile pela reserva de memória. Não equivale a aceite do conjunto.
- Pendentes nesta candidata: lint real, Rails/API, concorrência, migração prospectiva em instalação/upgrade/recarga, Vue e Chrome afetado. Nenhuma homologação externa, imagem ou publicação foi efetuada.

- Incremento de correção agrupado: alinhamento real do lint, métodos pequenos para validações já existentes, proteção adicional da origem NICO recuperada, regressões de ciclo da conta e novo cenário Chrome de rascunho NICO inativo. O NICO utiliza o popup nativo do editor, sem um segundo Dialog sobreposto. A coleta prevista passa de 312 para 316 casos, sem retirar os 308 anteriores; execução e aceite ainda pendentes.

- QA privada 49400289192: schema vazio/upgrade populado/idempotência/recarga aprovados; 605/734 Rails e 254/269 Vue positivos, Node aprovado. O conjunto não foi aceito. As guardas recusaram 126 casos executados no banco geral em vez do banco sintético corporativo exigido. Preparada correção da infraestrutura sem alterar guardas, mais correções dos três setups NICO e do mock de capacidades do editor. Incluída prova de ACW ainda pendente e de independência dos privilégios de Projetos; validação atual ainda necessária.


### 2026-12-14 — grouped Chrome review and native CRM contention regression

- Preserved the 24 passing native Nico destination examples and 271 passing Vue examples from private run 49404475963; aggregate run remains failed until its CRM contention observer and actual source lint pass.
- The duplicate-worker spec polled pg_stat_activity twice inside one observer transaction. Its retained statistics snapshot could hide the second backend. Observe the live PostgreSQL lock manager via pg_blocking_pids instead, requiring the observer PID to be an actual blocker. Existing eight-second bounds, distinct worker PIDs, single native Lead/audit and fresh revocation assertions are unchanged.
- Prime pg_stat_activity before either worker starts to reproduce the stale-statistics condition deterministically. All six native CRM concurrent scenarios must pass again before Chrome.
- Applied formatter output only after matching exact before/after SHA-256; preserved functional source, historical migrations and all Chrome assertions.
- No external provider homologation, Docker build, registry publication, merge or deployment is implied.


### 2026-12-14 — transitive native CRM lock observation

- Run 49410460759 passed current source lint, 24 Nico native examples and all 271 Vue examples; the duplicate-CRM observer still timed out. This run remains failed.
- A later row-lock waiter can wait on the first worker's tuple lock rather than directly on the original Account-lock holder. Require a live path through pg_blocking_pids restricted to the known synthetic workers and observer, with cycle protection.
- Retain uncached polling. The duplicate-worker regression now deliberately primes a negative query-cache result before releasing each worker and primes transaction statistics before either worker connects. No timeout, native write/audit, distinct-worker or revocation assertion is removed.
- On timeout, capture only synthetic backend PIDs, states, wait types and blocking PIDs to a private runner report; never SQL text or credentials.


### 2026-12-14 — native CRM contention proved

- Private run 49414044029 proved all six native PostgreSQL CRM concurrency scenarios with two distinct workers, one native Lead/audit, actual lock chains, negative query-cache priming and fresh revocation checks. Together with 730 individually verified unchanged positive examples, the native family has 736 positive identities. The 271 unchanged Vue examples remain separately hash-bound to their actual execution.
- The aggregate run remains failed because the test worker exceeded the unchanged ABC limit (27.28/26). Reuse the Account instance already loaded and freshly locked by OriginalActorContext instead of performing a redundant Account.find inside that same transaction. No application authorization, timeout, assertion or lint rule changes.
- Revalidate the six affected native cases, actual source lint and the affected Chrome flows before acceptance. No whole-product or external-provider homologation is claimed.


### 2026-12-14 — native Nico Chrome list synchronization

- Run 49415869444 proved current source lint, all six current native CRM concurrency cases, 730 unchanged positive Rails identities, 271 unchanged Vue examples and complete collection of 316 Chrome identities. Native Service Desk and Relationship passed desktop-light with real destination APIs and PostgreSQL; no external supplier homologation is implied.
- The new Nico case timed out at its first list observation. Its exact bare-URL matcher omitted the q/status/page/per_page query used by the actual native editor. The private screenshot proves the real dialog was already loaded, with no page errors or prohibited calls. Aggregate run remains failed (2 browser passes, 1 timeout; remaining modes not run).
- Match the initial list semantically while requiring the exact owned origin/account/path/GET, q/status empty, page 1 and the native editor's per_page 10; reject duplicates, foreign origins, filters and rule-specific detail reloads. Nine Node regressions preserve all existing 22 matcher cases, including an independent read of the native producer's actual page-size contract. Recordings continue to require their own 20-row page; the two lists are not conflated. No status/body, persistence, permission, overflow or theme assertion is removed; no timeout or retry added.

- Before another CI, the joint source review caught that ending-rule lists use 10 rows (recordings use 20). Corrected the unexecuted matcher fixture and added a source-contract regression; no UI page size or 20-recording-row assertion was changed.


## Control Desk — client recording criteria (2026-12-15)

- [x] Preserve validated source 886dcc3c and private native proof 49547065904.
- [x] Implement explicit client-company criteria using the existing Cadastro Mestre directory and native permissions; retain schemas 1/2/3.
- [x] Prepare current-permission, scope, priority, schema compatibility and footer regressions, including an actual PostgreSQL revocation race.
- [ ] Execute current-source lint, Rails and Vue; no prior proof approves changed runtime.
- [ ] Validate native policy editor in four real Chrome modes with owned PostgreSQL and no mocked responses.
- [ ] Reconcile proven acceptance into V8 without claiming external PABX application or whole-project completion.

## Control Desk — 16/12/2026 — catálogo de áudios e Contexto do NICO

- [x] Implementar retirada individual e dos selecionados somente do catálogo, com revisão explícita, escopo atual, recibos imutáveis e preservação de arquivos, versões, histórico e vínculos.
- [x] Preservar a elegibilidade de vínculos existentes sem permitir novas versões, cópias ou novas seleções de áudios retirados.
- [x] Tratar localmente a disputa na primeira leitura do limite de upload, sem alterar o serviço global nem aumentar o limite configurado.
- [x] Corrigir a busca dos retirados com nome e pasta, preservando a relação autorizada e comprovando a ambiguidade anterior no PostgreSQL.
- [x] Exibir resumo original e fatores sustentados na transcrição no Contexto do NICO, mantendo fontes indisponíveis independentes do núcleo operacional.
- [x] Registrar a decisão da figura 11: manter os direitos nativos e indicar ações sem controle próprio como indisponíveis, sem novas concessões.
- [x] Validar as fontes deste incremento: 384 identidades Rails, 309 Vue e 44 Chrome afetadas (oito reexecutadas e 36 preservadas por fonte); desktop/celular e claro/escuro. Relatórios, capturas e recibos completos permanecem privados.
- [x] Conferir no schema gerado os 360 conjuntos de colunas anteriores, 935 FKs, 206 CHECKs, quatro predicados de índices e 106 blocos de funções/gatilhos históricos. As 400 tabelas geradas incluem as migrations já existentes e o novo ledger prospectivo.
- [ ] Validar a aplicação completa e a imagem Docker com pelo menos 8 GiB de RAM física efetivamente disponível e 3 GiB de disco; preservar as reservas de segurança.
- [ ] Homologar contratos e capacidades externos do PABX e dos provedores de IA em ambiente expressamente autorizado; não inferir estados aplicados, ACKs ou referências publicadas.
- [ ] Conciliar separadamente a evolução da main antes de uma futura integração. Esta branch não incorpora automaticamente os commits concorrentes da main.

Os dois Word continuam complementares e a matriz única mantém 554 requisitos, 752 referências e 23 figuras. Esta validação dirigida não declara o projeto integralmente aceito, não publica imagem e não autoriza implantação.

## Consumo NICO — 23/11/2026

- [x] Implementar candidata com controle pelo provedor e teto local opcional; preservar reservas incertas e isolamento. Ver ADR0007.
- [ ] Concluir testes nativos/CI, publicação das imagens e implantação autorizada na Branef. Validação local não comprova ambiente atualizado.

## Groq HTTP 429 — 23/11/2026

- [x] Reproduzir ausência de espera após Retry-After e implementar recuperação limitada à inferência rejeitada, sem repetição de ferramentas.
- [ ] Executar regressão completa, CI do SHA final e publicar runtime.
- [ ] Implantar somente no ambiente autorizado e homologar conhecimento. Registro: docs/adr/20261123-groq-retry-after.md.

## Campanhas do GoPure no JRC — 27/11/2026

- [x] Integrar o assistente e as regras de Campanhas, preservando permissões e conectores do JRC. [Decisão](docs/adr/0014-campanhas-fluxo-validado-gopure.md)
- [ ] Confirmar a regressão da candidata, a equivalência das referências remotas e a imagem publicada por digest.

## Catálogo e envio de propostas no CRM — 28/11/2026

- O formulário de proposta vinculada ocultava o catálogo, e a criação pela API copiava somente os itens do negócio. A proposta agora combina os itens herdados com produtos adicionais autorizados. A etapa **Revisão e envio** oferece prévia do PDF e escolha de canal a partir do rascunho salvo.
- Aceite local com dados sintéticos: adicionar produto mantendo os itens herdados, salvar o rascunho, abrir prévia e destinatário e acionar o envio apenas pelo canal escolhido. Passaram 90 testes de frontend, 59 exemplos Rails e o fluxo simulado no Chrome. A regressão em `spec/requests/api/v1/accounts/crm/proposal_homologation_spec.rb` verifica os itens e o total persistido.
- Escopo local, sem CI remoto, publicação, implantação ou envio real.

## CRM somente layout — 30/11/2026

- [x] Preparar candidata visual independente sobre `eef23c3f` e manter o checkpoint funcional `22c4203c` separado.
- [x] Adaptar as referências e registrar os controles que a base oferece. [Mapa das 11 telas](docs/adr/crm-layout-11-telas-20261130.md)
- [x] Verificar as telas no Chrome com transporte sintético e testar os endpoints existentes no PostgreSQL descartável.
- [ ] Homologar a interface com o aplicativo autenticado e executar o CI antes de uma publicação autorizada.

## CRM — propostas, 02/12/2026

- [x] Proposta vinculada busca o negócio pelo ID e abre em Itens e valores. O formulário exibe uma seção por vez e bloqueia aberturas concorrentes.
- [x] Envio direto inclui chave idempotente de tentativa. O formulário de destinatário mantém o conteúdo e distingue recusa de acesso, registro indisponível e conflito.
- [x] Validação local com 39 testes Vitest de propostas e ESLint dos arquivos alterados. O teste de navegação confirma a consulta individual e a alternância entre seções.
- [ ] Confirmar o erro original de envio e o carregamento geral de negócios com o retorno das APIs no ambiente. Publicação, implantação e aceite real seguem pendentes.

## Control Desk em 18/12/2026

- [x] Separar a visualização dos 15 cartões das permissões de ação para administradores da conta 1. A regressão está em `ControlDeskPage.spec.js`. A implantação permanece separada. [Decisão](docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md).

## Navegação do Control Desk em 18/12/2026

- [x] Abrir as 15 seções para administradores da conta 1, mantendo os controles por recurso. [Decisão](docs/adr/20261218-control-desk-navegacao-administrativa.md).

## Consulta do Control Desk em 19/12/2026

- [x] Preparar [consultas administrativas](docs/adr/20261219-control-desk-consulta-administrativa.md) das 15 seções na conta 1, preservando os controles de escrita.
- [ ] Validar as rotas no Rails isolado e conferir a matriz de acesso no navegador em homologação.

## Controle de acesso por agente em 19/12/2026

- [x] Integrar a [matriz da Figura 11](docs/adr/20261219-control-desk-matriz-de-acesso.md) ao vínculo e à revisão de alterações.
- [ ] Validar as ações com os responsáveis antes de qualquer implantação.
