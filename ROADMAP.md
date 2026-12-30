<!-- jrc-operational-init:v1 -->
# Roadmap operacional — JRC Conversas LAB2 — Grupo JRC

A [autenticação individual do JRC Operadora](docs/adr/20261230-brd-operadora-individual.md) amplia a delegação por unidade. A ativação depende da conferência do segundo fator na API da operadora e de homologação integrada.

O [teste de atualização do Dokploy](docs/adr/20261229-dokploy-init.md) verifica instalação limpa e duas inicializações com a imagem candidata antes da liberação.

O [receptor da caixa API da Operadora](app/services/jrc_broker/meta_api_inbox.rb) foi integrado à revisão `87610d89e` do Control Desk, incluindo a delegação de acesso. A [validação da candidata](.github/workflows/jade-meta-62.yml) exige a presença das duas revisões e verifica a preservação do PABX. A ativação permanece separada da implantação. Exige conferir o escopo da caixa, o relógio de entrada da Meta e o envio de uma única resposta após o aceite humano.

O [cartão Números](docs/adr/20261229-brd-exibicao-did.md) identifica o DID completo para administradores da unidade e explica o destino informado pelo PABX. A validação local usa dados sintéticos.

A [importação de filas e a leitura dos destinos de atendimento](docs/adr/20261229-brd-filas-horarios.md) passaram pela validação sintética local. A próxima etapa é conferir o conjunto em CI isolada e validar os destinos autorizados por unidade.

O [incremento do Control Desk para a API bRd](docs/adr/20261229-brd-integracao.md) separa as operações do cliente e as da operadora, com revisão, histórico e conferência por leitura. A próxima validação integrada deve cobrir a conta sintética e a aplicação autenticada antes de habilitar operações externas.

O [Control Desk consulta o PABX ao abrir cada cartão de catálogo](docs/adr/20261228-brd-consulta-automatica.md). A interface identifica o horário da leitura e preserva a confirmação antes de salvar. A validação em CI inclui a escolha da unidade e a atualização manual.

A [versão consolidada do Contact Center](docs/adr/20261228-brd-consolidado.md) reúne o catálogo, a pesquisa de participantes, o monitor, os troncos autorizados, o mapa e a simulação de URA e os relatórios CDR. O aceite externo de cada operação continua separado das verificações sintéticas.

A [leitura paginada de ramais bRd](docs/adr/20261228-brd-extension-pages.md) preserva a revisão por unidade. Falta conferir em homologação autorizada a lista da central e a correspondência com os ramais SIP locais.

A [publicação revisada no PABX](docs/adr/20261223-pabx-publication.md) complementa a importação. Homologar separadamente cada combinação de conta, central, unidade e recurso antes de permitir escrita.

O [catálogo por unidade](docs/adr/20261223-pabx-unit-sync.md) acrescenta importação revisada de ramais, números, URAs, áudios e horários no cartão PABX JRC. A validação com uma central autorizada continua separada da homologação com dados sintéticos.

Em 23/12/2026, o [catálogo de telefonia](docs/adr/20261223-control-desk-pabx-catalog.md) concentra consultas ao bRd no cartão PABX JRC e permite vincular filas a uma unidade local. Publicar rotas na central exige homologação separada.

Em 22/12/2026, a [integração de URA e filas bRd](docs/adr/20261222-control-desk-brd.md) permite conferir destinos de voz por revisão. A próxima etapa exige validar identidade e respostas na central de homologação e medir o encaminhamento real em uma unidade isolada.

Referência inicial: INIT solicitado pelo usuário em 2026-11-13. É uma trilha documental Brownfield, não uma declaração de conclusão do produto.

## Fase 1: Fundação e alinhamento de contexto

- [x] Identificar o projeto e preservar as regras existentes em AGENTS.md.
- [x] Organizar o domínio em docs/domain/ e a arquitetura em docs/architecture/.
- [x] Configurar o pipeline documental de tarefas em TASKS.md e o registro ADR.
- [ ] Revisar os mapas iniciais com os responsáveis do projeto e manter as fontes atualizadas.

## Fase 2: Operação e desenvolvimento ativo

- [x] Implementar e testar localmente o histórico pessoal de chamadas no Webphone. [ADR 0007](docs/adr/0007-webphone-historico-por-agente.md).
- [x] Exibir ramais e histórico de agentes em filas supervisionadas no Call Center. [ADR 0007](docs/adr/0007-webphone-historico-por-agente.md).

- Simplificar o envio e o acompanhamento das pesquisas de satisfação por unidade do Service Desk. [Decisão de implementação](docs/adr/0017-pesquisa-automatica-service-desk.md).

- [x] Completar o cadastro de ativos de TI, mostrar as médias de SLA em minutos e simplificar propostas e a Central de Aprovações. [Decisão de implementação](docs/adr/0016-cadastro-ativos-sla-aprovacoes.md).

- [x] Adicionar confirmação administrativa de destinatários compartilhados no Service Desk.

- [x] Reorganizar Atendimento, Conversas e Detalhes na página do chamado do Service Desk. Exibir em Atendimento as notas e as etapas do chamado até o encerramento.

- CRM com navegação por área, ordenação de contatos e acesso à agenda após criar o negócio. Os layouts de Pipelines, Propostas e Gestão de equipe usam os dados disponíveis no módulo. [Validação local](TASKS.md).

- Negócios com visualizações Lista e Kanban e abertura contextual de chamados na Empresa 360°. Validação local registrada em [TASKS.md](TASKS.md).

- Relatórios gerenciais do Service Desk a partir de 2026 com filtros, gráficos, indicadores de SLA e exportações HTML, XLSX, PDF e CSV. [Escopo](docs/adr/0012-relatorios-gerenciais-service-desk.md) · [Indicadores e exportações](docs/adr/0013-indicadores-e-exportacoes-gerenciais-service-desk.md).

- Manual de Cultura JRC: candidata local com portal HTTPS próprio, ciência por versão, administração e arquivos privados. [Homologação](docs/jrc_consolidation/manual-de-cultura-homologacao-20261123.md).

- [x] Validar localmente a abertura interna com SLA publicado, autorização manual preservada e rascunho mantido após recusa de operação. 1.068 cenários Rails cobertos com revalidação direcionada, 22 concorrentes e 1.153 Vue aprovados. Publicação e homologação permanecem pendentes de autorização posterior; ver SD-SAVE-403-20261123 em TASKS.md.

  Ajuste final validado com 176 Rails e 87 Vue: escolha de responsável de outras equipes/filas, independência de padrões inválidos, autenticação ativa do destinatário e nenhuma substituição silenciosa.

- [x] Validar e publicar a abertura interna por destinatário de outros departamentos da unidade e recuperação da rota de criação (ADR0008), preservando a imagem responsiva f494fd38. Produto ab6bba04; [evidências](docs/jrc_consolidation/abertura-chamados-agentes-release-20261119.md). Implantação e aceite permanecem separados.

- [x] Validar e publicar a visualização responsiva de mensagens, com editor adaptável e botão Ampliar conversa (ADR0007). Produto f494fd38; [evidências](docs/jrc_consolidation/inbox-responsive-release-20261118.md). Implantação permanece separada.

- [ ] Corrigir e publicar a passagem da intenção de encerramento manual pelo cliente HTTP real, sobre a imagem 68862610, preservando as regras da ADR0005.

- [x] Validar e publicar o encerramento manual sem requisitos extras, com tempo e SLA reais preservados (ADR0005), sobre a imagem a5d5e1a. Produto 68862610, digest 53b9ebc6; [evidências](docs/jrc_consolidation/encerramento-livre-sla-release-20261117.md). Implantação permanece separada.

- [x] Validar e publicar o incremento de destinatários de chamados, indicadores e projetos por responsável/participante (ADR0004), preservando a imagem funcional d468beb8. Produto a5d5e1a, digest7fbe9fc9; [evidências](docs/jrc_consolidation/chamados-projetos-release-20261117.md). Implantação permanece separada.

- [ ] Reconciliar conversas por caixa e a política de acesso Minhas/compartilhadas/exclusivas.
- [ ] Manter homologação de voz, histórico e mídias distinta de teste sintético e de publicação.
- [ ] Registrar critério de aceite, teste pertinente e evidência de cada alteração funcional autorizada.

## Fase 3: Estabilização e manutenção

- [ ] Documentar casos de borda comprovados e dependências operacionais.
- [ ] Otimizar rotinas repetitivas somente após medir a necessidade.
- [ ] Revisar proveniência, isolamento e versões a cada candidata de release.

Veja [TASKS.md](TASKS.md). Roadmaps e planos anteriores continuam válidos no seu escopo.

### Continuação da Parte 1 — 30/11/2026

O pacote até `56ec6323` foi recuperado em uma worktree própria. A candidata acrescenta vínculos explícitos entre equipes e filas, popup composto, matriz dos direitos reais, compartilhamento interno auditado de gravações, histórico de ações das fontes nativas e suporte a segmentos temporais de transcrição vinculados ao áudio. As evidências locais e os limites estão no [relatório da continuação](docs/jrc_contact_center/control_desk_completion_candidate_20261130.md). O próximo aceite requer CI no SHA final e homologação das dependências externas; não encerra as 23 figuras nem converte implementação em implantação.

## Publicação integrada — 16/11/2026

- [x] LAB2d468 e Broker publicados e implantados após CI/E2E, preservando os incrementos já aprovados. Recibos de persistência e retenção conferidos no schema/runtime.
- [ ] Aceite físico e reconciliação de grupos, distribuição e acervo antigo. Não inferir completude a partir de conexão ativa, capability ou HTTP200.

[Recibo da publicação](docs/jrc_consolidation/release-20261116-result.md). Esse resultado atualiza a situação dos incrementos descritos abaixo sem apagar suas evidências intermediárias.

### Incremento autorizado de 16/11/2026

Detalhes da proposta passam a abrir em popup sobre a lista, mantendo ações e rascunhos. Exigir testes de abertura/fechamento e preservação das permissões, além da identidade da nova imagem. [Decisão e aceite](docs/adr/20261116-proposta-popup.md).

Remover o filtro visual de segmento em todos os módulos consumidores e gerar uma nova imagem candidata sobre o código da última publicação. Preservar cadastros e permissões; exigir testes e identidade do artefato no SHA alterado. Escopo e aceite: [ADR](docs/adr/20261116-remocao-filtro-segmento.md).

Concluído: produto `c8efa1d6`, CI `43941168985` aprovada e imagem publicada por digest em 16/11/2026. O incremento entrega a remoção visual e o artefato; não inclui implantação no servidor.


### Incremento autorizado de 15/11/2026

Respostas rápidas contextuais e configuração/importação da Central de Aprovações evoluem os módulos existentes. Aceite exige testes nativos e interface real em desktop/celular, claro/escuro. A importação não ativa regras, não cria aprovadores por nome e mantém integrações não mapeadas como pendências explícitas.

Release funcional `5c3fb7f` publicada e implantada no Grupo JRC após CI 49/49, Chrome 13/13 e testes integrados privados. Runtime, API, migrations e interface foram conferidos. O aceite operacional de histórico, autoridade e mídias continua parcial; a validação física foi adiada pelo usuário. Detalhes e evidências em `CONTINUE-AQUI.md` e `docs/jrc_consolidation/quick_replies_whatsapp_release_20261115.md`.

### Parte 1 do Call Center — continuidade autorizada em 17/11/2026

Concluir primeiro a revisão concorrente, herança explícita, elegibilidade e auditoria por escopo das etapas 0–2; depois seguir os contratos e dependências das etapas 3–8. A matriz das 23 figuras é o controle de aceite. A revisão esperada usa ampliação aditiva documentada em docs/adr/20261117-call-center-role-revision.md. A main concorrente e os ambientes permanecem preservados. CI, interface nativa e homologação externa continuam estados distintos.

A revisão esperada foi validada em 80632726 (431 Rails/185 Vue/56 Chrome). Próximo bloco: auditoria administrativa nativa com escopo duplo e proteção de escritas concorrentes; seguir depois com herança, elegibilidade e etapas 3–8. A aprovação deste sub-bloco não encerra 0–2 nem a Parte 1.

- Auditoria administrativa: contratos e duas corridas transacionais passaram no PostgreSQL sintético; interface e correções de lint aguardam CI do novo checkpoint. Sem aceite integral F14 ou Parte 1.

- Próximo checkpoint: revisão de cadastros com rascunho preservado, comparação explícita e descarte por conta; correção de contraste auditável no popup. Nova validação pendente. Sem conclusão de 0–2 ou Parte 1.

- Auditoria e revisão de cadastros validadas no 3c5054ac. Próxima frente executável: impedir perda de perfil por campo omitido no atualizador nativo, preservando permissões dos demais módulos; nova CI pendente.

Call Center 17/11: ampliar a proteção contra concessões implícitas na retirada de perfis antes de implementar herança/elegibilidade. Preservar acesso nativo dos demais módulos e validar cada incremento em banco sintético.

Call Center: proteção de retirada de perfis validada no SHA 30fbf0b1. Próximo incremento implementa elegibilidade/herança de forma explícita, com fixtures sintéticas identificadas, upgrade populado e nova execução nativa; interface e demais figuras permanecem abertas.

Call Center: evoluir a área Permissões com Perfil/Equipe/Usuário, mantendo os 68 cenários Chrome anteriores e ampliando para 80; revalidar backend e banco junto à interface real, antes de qualquer aceite de F11/F12.

- 22/11/2026 — calendário nativo: inventário de filas aceito em da6ee6e9. Próximo incremento: desvio interno de URA pela versão exata do calendário, com simulação determinística e escopo nativo; candidato ainda sem aceite Rails/Chrome. Os23 referenciais e o contrato operacional PABX continuam abertos.


## Confirmação do motivo antes do ACW — 22/11/2026 [WIP]

- [ ] **CALL-CENTER-ENDING-CONFIRMATION-20261122:** Implementação isolada preparada, com 86 casos Vue leves e 142 verificações estáticas de migrations. Execução nativa, lint Ruby e quatro novos cenários Chrome permanecem pendentes; não conclui a figura 10 nem as 23 figuras. Confirmação salva o rascunho e fixa o motivo, mantendo o ACW aberto. Automações de destino continuam separadas. Critérios e limites: [relatório](docs/jrc_contact_center/ending_confirmation_preparation_20261122.json) e [ADR](docs/adr/20261122-call-center-confirmed-ending-before-acw.md).

- [ ] Confirmação do motivo: CI45082939258/ce5d06b6 preservada,199/200 testes de recarga aprovados e13 apontamentos Ruby. Os187 casos anteriores continuam aprovados; recibos fresh/reload coincidem. Corrigidos o cenário que contrariava a retenção nativa da conta e os apontamentos, sem alterar migrations/SQLs/gates. Nova execução nativa,260Chrome e revisão real ainda obrigatórias. Relatório: docs/jrc_contact_center/ending_confirmation_first_native_failure_20261122.json.

- [ ] Confirmação do motivo: ADC43BAB/CI45084892809 preservada,2583/2585Rails e200/200recargas. Todos os2550 casos anteriores aprovados; dois testes novos usavam objeto anterior à confirmação. Corrigida a preparação e acrescentada rejeição da revisão anteriormente válida. Seis apontamentos Ruby tratados, com rename revisado dos dois cenários de formulário. Pré-teste curto23 adicionado antes da regressão completa, sem substituir gates;12Node/44Python sintéticos e verificações estruturais aprovados, não equivalentes a Rails/Chrome. Nova execução e260Chrome pendentes. Relatório: docs/jrc_contact_center/ending_confirmation_stale_native_failure_20261122.json.

- [ ] Confirmação:2a0fc2de/CI45087999785 comprovou2809Rails distintos,200recargas separadas,23pré-testes repetidos,1795Vue e260Chrome, todos sem falhas/pendências. Encerramento falhou porque exigia256Chrome. Corrigida somente a contagem e acrescentada regressão inicial8casos (antes2falhas; depois0). Código funcional/migrations/SQLs iguais; nova CI e revisão das imagens ainda obrigatórias. Relatório: docs/jrc_contact_center/ending_confirmation_counter_gate_findings_20261122.json.

- Call Center: confirmação de motivo e aprovações de pausa preservadas. Ajustes focados de instrução e observação nativa preparados; não concluir figura 10 nem os 23 requisitos sem execução das integrações por destino. Ver docs/jrc_contact_center/ending_confirmation_visual_followup_20261122.json.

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


### Entrega funcional Control Desk — 26/11/2026

Priorizar grupos utilizáveis e reaproveitar provas: ACW/ações nativas, Service Desk e prévia de áudio. Acompanhamento em blocos de 24 horas efetivas. Dependências PABX/NICO externas separadas; checkpoint e candidata discriminados em TASKS.md e na matriz dos554 requisitos.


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


### Prioridade funcional da Parte 1 — 27/11/2026

Agrupar entregas utilizáveis, preservando os dois Word e os 554 requisitos: concluir o lote em CI de gravação→cliente→chamados/tarefas e alertas de origem; em seguida validar a consulta técnica nativa do PABX e os atalhos já existentes. Reutilizar aceites literais anteriores, sem reconstruir funcionalidades. Cada24horas efetivas deve haver demonstração dos fluxos concluídos, requisitos com evidência e esforço restante. Contratos/ACKs e homologação externa PABX/Nico continuam registrados separadamente e não impedem as entregas internas seguras. Build/publicação/deploy permanecem fora deste trabalho.


- Correção funcional agrupada das figuras 1/11 com a consulta PABX: navegação e cockpit passam a revalidar a identidade e todos os campos de acesso nativos, inclusive elegibilidade, sem herdar capacidades do ator anterior. A alteração de presença preserva o rascunho. Preparados 12 casos Vue novos, preservados sete anteriores; os quatro cenários Chrome do mesmo lote também conferem o menu após troca autenticada de perfil e a abertura mobile. Nenhum grant, API, migration ou comando externo foi adicionado. Ainda exige testes no runner e capturas reais; os 83 aceites literais existentes permanecem inalterados.


- CI 46077439752/a042a3a6: 284 Chrome aprovados e oito falhas, em dois comportamentos repetidos nos quatro modos; candidata não homologada. Corrigida a associação acessível do campo Descrição no formulário nativo do Service Desk, com useId existente e uma regressão de dois formulários independentes; o TextArea compartilhado permanece intacto. O teste de vínculo manual passa a usar unique_id, campo real do catálogo nativo, e exige igualdade com a testemunha SQL antes da gravação. Todos os 292 casos, as validações, os escopos e as asserções de auditoria foram mantidos. Correções agrupadas com PABX/navegação para uma única próxima CI. Registro: docs/jrc_contact_center/native_recording_browser_contract_corrections_20261127.json. Ainda sem aceite nativo/visual, publicação ou deploy.

## Control Desk Parte 1 — entregas funcionais agrupadas

A próxima entrega reúne o fechamento da integração de gravações com atividades nativas do Relacionamento, o acesso filtrado à Central de Aprovações e o rascunho local da política de gravação por unidade. Reutiliza os serviços, permissões, persistência, revisão e auditoria existentes; não cria um cadastro paralelo nem publica comandos no PABX.

Registrar uma entrega a cada 24 horas efetivas de trabalho, com funcionalidades utilizáveis, IDs dos requisitos aceitos, evidências nativas e visuais e esforço remanescente. Checkpoints e quantidade de testes não representam, por si, conclusão da figura ou da Parte 1. Avançar nos grupos internos independentes enquanto a CI estiver em execução, sem sobrepor CIs.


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

A retomada em worktree separado produziu uma correção isolada do carregador dos diagnósticos Chrome (`678ba196`), com importação aprovada e os 304 cenários descobertos. A execução funcional e a homologação visual continuam pendentes; a branch local ainda não foi publicada porque a integração GitHub recusou a gravação. Incorporar o delta após revisão, mantendo as 63 preparações de notificações e os 554 requisitos separados desse aceite. [Evidências e integração](docs/jrc_contact_center/parallel_resume_20261130.md).

### Control Desk — complemento paralelo conforme Word, 30/11/2026

A cópia Linux acrescenta nove complementos funcionais com 386 testes locais aprovados e mantém o carregador Chrome corrigido. Auditoria por emissora, gravações por cliente e atualização autorizada do contexto possuem cenários nativos preparados; o aceite depende da CI e das capturas do SHA integrado. Os 554 requisitos permanecem com seus estados anteriores. A gravação GitHub foi recusada pela integração e os 63 rascunhos de notificações ainda precisam ser transferidos do Windows. [Delta, evidências e pendências](docs/jrc_contact_center/parallel_word_gaps_20261130.md).

### Control Desk — próximo aceite interno, 30/11/2026

A cópia paralela acrescenta resumos autorizados de equipes/filas, quatro categorias no editor de permissões e leitura estreita das capacidades do contato para isolar falhas entre fontes. Os 126 testes locais passaram; o aceite Rails/PostgreSQL e visual continua dependente da CI do código integrado. A publicação no repositório público foi bloqueada pela revisão automática de aprovação; o pacote permanece local e revisável. Preservar a matriz de 554 requisitos, os 63 rascunhos de notificações e as dependências reais de PABX/Nico/transcrição. [Escopo e evidências](docs/jrc_contact_center/parallel_internal_followup_20261130.md).


### Continuidade isolada do Control Desk em 02/12/2026

Integracao incremental das notificacoes nativas preservadas e correcao do seletor de edicao de pausas na branch `codex/control-desk-homologacao-20261202`, derivada de `5d82b56c`. A branch publicada original e a main permanecem preservadas. Notificacoes, migration prospectiva M27 e interface ainda exigem CI e Chrome no novo SHA. Relatorio e limites: [homologacao](docs/jrc_contact_center/control_desk_homologacao_20261202.json). Nenhuma figura ou Parte 1 e declarada concluida por este registro.


### Control Desk 02/12 — continuation with preserved acceptance limits

A CI `46916014499` de `e6297f72` teve 73 relatorios RSpec positivos (sobrepostos), incluindo 82 exemplos de notificacoes, 61 do feed nativo e 3770 da regressao Rails; 2713 casos Vue passaram. A migration M27 passou em instalacao, recarga e upgrade legado populado, sem retroatividade. O Chrome teve 43 aprovados, uma falha de seletor relativo no rotulo de alerta de pausa e 260 nao executados. A captura confirma o campo real; o seletor foi corrigido mantendo contraste 4.5. O historico cronologico reutiliza Audited e ainda depende de CI/Chrome no novo SHA. Os 554 estados formais, os tres arquivos originais e o rascunho de 63 caminhos permanecem preservados. Nenhuma figura inteira, imagem Docker ou Parte 1 e declarada concluida. [Evidencias e limites](docs/jrc_contact_center/control_desk_homologacao_20261202.json).

### Control Desk — 07/12/2026

A regra aprovada de retirada obrigatória durante pausas foi explicitada na interface. O próximo incremento fecha a seleção de gravações da figura 17 usando o leitor e a auditoria nativos, sem alterar originais. O aceite exige nova CI com 308 cenários Chrome e testes de concorrência; imagem e fornecedores continuam separados. Consulte as candidatas registradas em TASKS.md.

### Validação dirigida das gravações — 07/12/2026

A CI 47885163776 rejeitou 29 infrações Ruby novas antes dos testes nativos. A correção preserva as regras e os 308 cenários; antecipa 562 verificações Vue de gravações para detectar problemas antes da regressão ampla. Não concede aceite ao novo código; detalhes no [registro](docs/jrc_contact_center/recording_archive_lint_candidate_20261207.json).

### Consistência dos inventários de transcrição — 07/12/2026

O incremento temporal acrescentou um caso real ao conjunto nativo de revisão. O gate recusou a contagem antiga apesar de 140/140 exemplos aprovados; as cópias e o verificador independente passam a exigir exatamente 140, incluindo os oito casos da origem sintética. A reprovação permanece no histórico e o próximo SHA exige CI própria, sem reutilizar este resultado como aceite integral. [Registro](docs/jrc_contact_center/timed_transcript_inventory_QA_20261207.json).

- 2026-12-08 — Limpeza dos filtros de gravacoes: piloto dirigido isolado aprovado sobre8d4963f0 com apenas patch de testes (87Vue/4Chrome,20linhas obrigatorias). Corrigida sincronizacao com a resposta nativa, sem alterar aplicacao, permissoes ou migrations. Proximo aceite exige uma CI completa do novo SHA com308Chrome; somente depois iniciar build protegido e8cenarios reais da imagem. Fornecedores externos e Parte1 integral continuam separados. [Evidencia](docs/jrc_contact_center/recording_clear_filters_QA_20261208.json).
- 2026-12-08 — Audit timeline performance correction: directed native/privacy/revocation36, Vue87 and Chrome28 accepted only for the sealed six-file patch on bccc5c25. Account/unit/source rules and14s timeout preserved. Repeated authorized SQL is factored within each statement, with no cached permitted IDs. Next: publish the reviewed checkpoint, require a new complete308-case CI, then isolated Docker/8UI; no registry/deploy. [Evidence and limits](docs/jrc_contact_center/customer360_audit_query_QA_20261208.json).
# Control Desk integrado — 09/12/2026

Os dois Word compõem um único contrato funcional: base preservada, complemento cumulativo e precedência apenas de atualizações explícitas. A matriz única mantém 554 IDs e 23 figuras, com fontes e divergências históricas rastreáveis. A retomada implementa criação de URA por modelo no editor versionado existente e controles relativos do player nativo; o aceite depende das novas provas dirigidas e da CI do SHA final. Não há nova imagem ou homologação de fornecedor por este registro. [Decisão de integração](docs/adr/20261209-control-desk-single-word-contract.md).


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

### 2026-12-09 — Evitar reconstrução das abas e ações nativas

- Reconciliadas cinco cláusulas da figura 20 com os componentes e testes já existentes. Permanecem sem aceite literal da candidata; os hashes das fontes e as evidências históricas compatíveis estão separados da QA atual. A presença do código não aprova a figura inteira nem a integração externa do Nico.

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


### 2026-12-10 — Configuração de voz e consulta por unidade

- Configuração explícita conferida em157d9179/CI48611490672:364 Rails,158 Vue,3 probes PostgreSQL e12 Chrome (4 da configuração), sem falhas/pendências. Evidências no privado60ee6ffa. Aceite limitado à configuração, sem geração externa ou conclusão da figura5.
- Proteção da API genérica contra alteração da voz sem revisão e perda concorrente:21 casos de API e2 disputas PostgreSQL. CI48626084769 encontrou5 infrações Ruby; CI48628056944 reduziu para1. CI48629918965 aprovou38 caminhos sem novas infrações,158 Vue e372/373 Rails; as duas disputas foram comprovadas. O teste restante contaminava headers compartilhados com o override de JSON GET. cb8e2ba5 preserva401 nos sete endpoints e verifica o verbo real; seu pré-teste48635445977 passou actionlint/Bash/Ruby/RuboCop e o artefato16449598900 foi recuperado por SHA2564f62c620dfcbed9fe135372f20fb70143011e23a872f04cbf7bfd8783262e20c.
- QA48636195821: etapa Rails, cinco probes PostgreSQL e build protegido dos assets passaram; Chrome e conferência independente final ainda pendentes neste registro. Isso não aprova a candidata inteira.
- Próximo incremento preparado: consulta das opções de voz por unidade autorizada, com12 casos de API, sem chamada externa ou concessão administrativa. Sua própria validação ainda é obrigatória.
- Permanecem internos o rascunho/resultado durável da síntese, prévia/salvamento com origem imutável e orquestração Nico por encerramento. PABX/ACK e fornecedores reais continuam separados. Matriz conserva554 IDs,689 avaliações,752 origens e23 figuras. Sem aceite integral, Docker novo, GHCR, merge ou deploy.


## 2026-12-11 — Native voice-generation prerequisite

Current-unit capability metadata is verified ata2c519da2a5ceee1b1a6c2ebda3d1b8e036f3f51:47/47 native Rails cases (12API +35reused regressions),104 independent source hashes, no new Ruby offenses; CI48655309555. Next internal work is durable generation/outcome, the operational synthesis wizard and authorized native preview/save with true synthesis provenance; then ending-specific Nico execution. Preserve manual upload/capture and all immutable historical audio. No whole-figure, image or external supplier acceptance is inferred. See docs/jrc_contact_center/unit_speech_metadata_native_verified_20261211.json; full release gates remain mandatory.

## Control Desk — checkpoint de catálogo e Contexto, 16/12/2026

A biblioteca existente passa a permitir retirada somente do catálogo, individual ou em lote revisado, preservando os arquivos e as referências anteriores. O Contexto reutiliza a análise original do NICO e separa indisponibilidade de IA da operação principal. A matriz de permissões preserva os direitos realmente oferecidos por cada módulo, incluindo Gerenciar agregado.

O incremento possui validação nativa e Chrome dirigida, com reutilização comprovada das fontes que permaneceram iguais. O schema é o gerado no PostgreSQL sintético e mantém as estruturas históricas verificadas. O aceite dos dois Word, da aplicação completa e da imagem continua sujeito aos respectivos critérios: não é inferido pela quantidade de testes.

Próximas condições: runner privado autorizado com pelo menos 8 GiB efetivamente livres para o build protegido; validação da aplicação completa na imagem; revisão individual das evidências na matriz; contratos autoritativos e homologação externa do PABX/provedores. A main, as alterações concorrentes e os ambientes existentes permanecem separados.

### Consumo NICO — 23/11/2026

Candidata isolada sobre LAB2 e6bd4cc9: registro confirmado e estimado separado, limite local opcional e observação dos limites da API. Histórico incerto preservado; sem alteração de outros ambientes. CI e implantação continuam gates próprios. Ver ADR0007.

### Fluxo de Campanhas — 27/11/2026

> Levar o fluxo validado de Campanhas do GoPure ao JRC Conversas com aprovação de público e recibos por caixa. O aceite exige validação sobre o SHA consolidado. [Escopo](docs/adr/0014-campanhas-fluxo-validado-gopure.md)

### CRM somente layout — 30/11/2026

Adaptar as onze referências de organização e configurações sobre a imagem publicada `eef23c3f`. Usar os cadastros e permissões nativos. O pacote funcional permanece em seu próprio checkpoint. [Escopo e diferenças por tela](docs/adr/crm-layout-11-telas-20261130.md).

## Control Desk em 18/12/2026

- [x] Mostrar a grade completa do Control Desk para administradores da conta 1 e preservar as autorizações de cada seção. [Decisão](docs/adr/20261218-control-desk-visibilidade-dos-cartoes.md).

## Navegação do Control Desk em 18/12/2026

- [x] Abrir as 15 seções para administradores da conta 1, mantendo os controles por recurso. [Decisão](docs/adr/20261218-control-desk-navegacao-administrativa.md).

## Consulta do Control Desk em 19/12/2026

- [x] Preparar [consultas administrativas](docs/adr/20261219-control-desk-consulta-administrativa.md) das 15 seções na conta 1, preservando os controles de escrita.
- [ ] Validar as rotas no Rails isolado e conferir a matriz de acesso no navegador em homologação.

## Controle de acesso por agente em 19/12/2026

- [x] Integrar a [matriz da Figura 11](docs/adr/20261219-control-desk-matriz-de-acesso.md) ao vínculo e à revisão de alterações.
- [ ] Validar as ações com os responsáveis antes de qualquer implantação.
