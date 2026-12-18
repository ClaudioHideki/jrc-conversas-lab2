# Grupo JRC · Control Desk, Flow e bRd

## Onde cada decisão acontece

O PABX mantém o número de entrada, o áudio da chamada, o teclado, as filas telefônicas e o toque nos ramais. O JRConversas organiza unidades, horários, equipes, agentes, permissões e revisões da URA. O Broker mantém o editor e a execução dos bots de mensagens por caixa. O registro do Broker não autoriza controle telefônico.

```mermaid
flowchart LR
  A[Administrador] --> B[Flows no JRConversas]
  B --> C[Bot por caixa]
  C --> D[Registro e sessão no Broker]
  B --> E[Revisão de URA]
  E --> F[Teclas, calendário e destino]
  F --> G[Fila de voz do Control Desk]
  G --> H[Conferência do ID da fila]
  I[API bRd em leitura] --> H
  H -. homologação pendente .-> J[Fila do PABX]
  K[Número atual] --> L[Rota atual do bRd]
  L --> M[Atendimento atual]
  J -. após homologação .-> N[Ramais e equipe]
```

## Preparar a conta 1

1. Confirme a organização Grupo JRC no [Broker](https://jrc-broker.jrcws.cloud/integracoes). O destino já aponta para a conta 1 do JRConversas. Preserve o cadastro, o histórico, as caixas e os números.
2. Em [Flows](https://jrcgrupo.jrcws.cloud/app/accounts/1/flows), abra Bots e automações. A instalação nativa precisa de origem e credencial própria, desafio de registro com código de transferência e caixas autorizadas. Verifique o vínculo antes de renovar. A chave de controle das conexões WhatsApp não substitui essa credencial. Na interface observada não havia emissor visível do desafio. A API do Broker precisa estar habilitada para essa emissão. Nunca copie segredos para a ata, logs, JSON ou chat.
3. Em [Ramal → Configuração da API PABX](https://jrcgrupo.jrcws.cloud/app/accounts/1/ramal/configuracao), um Super Admin informa a origem HTTPS de produção sem caminho, o tenant esperado, ramal autorizado para diagnóstico, e-mail e senha da API. Confirme esses dados com o administrador da central. A especificação aponta para desenvolvimento por HTTP. Não usar esse host, a URL da documentação, senha de ramal ou token de WhatsApp. O servidor obtém o Bearer pelo login e o mantém em cache por até cinco minutos. O campo token_path indica a chave da resposta, normalmente token.
4. Salve com sincronização CDR desligada. Em Diagnóstico, teste a conexão, confirme a identidade da empresa, ramais e status. Em caso de divergência, interrompa a consulta. O mapeamento entre tenant, accountcode e identidade de CDR exige autorização explícita do Super Admin. Diagnóstico não prova disponibilidade de gravações.
5. Em [Control Desk](https://jrcgrupo.jrcws.cloud/app/accounts/1/contact-center/control-desk), confira cobertura e acesso à unidade operacional ativa. Cadastre equipes, agentes e membros com ramais em serviço. Em [Filas](https://jrcgrupo.jrcws.cloud/app/accounts/1/contact-center/control-desk/queues), use filas de voz ativas da unidade. Confira estratégia, vigência, espera máxima, escala, pausas e contingência. A atribuição local de um agente não muda a fila do PABX.
6. Em URA de voz crie um rascunho, escolha a unidade e o modelo Menu com duas opções. Use áudio versionado, calendário e fuso. Ligue 1 a Comercial, 2 a Suporte, silêncio e duas tentativas inválidas a uma recepção autorizada. Configure cinco segundos como exemplo. Fora do horário, use o caminho fechado. Salve e reabra a revisão.
7. Em Flow · bRd, consulte o inventário com escopo integral da conta 1. Na candidata, preencha o campo ID da fila no bRd no cadastro de filas. Use o ID exato da fila, nunca o ramal, nome, DID ou ID local. O formato interno brd:queue:ID preserva referências anteriores de outros fornecedores. Uma referência legada bloqueia a substituição nesta tela. Limpar o campo remove apenas esse vínculo local.
8. Na candidata, use Conferir destino no bRd. Teste 1, 2, 91, 99 e campo vazio, e confira percurso, unidade, vigência, ID local e destino externo. O modo consulta usa o relógio do servidor. Para outro instante use o simulador de calendário. Nenhuma destas ações toca um ramal.

## Mapa técnico

Os caminhos JRConversas abaixo usam o prefixo /api/v1/accounts/1. Todos exigem o escopo da conta e as permissões do módulo.

| Etapa | JRConversas | bRd ou Broker | Efeito |
|---|---|---|---|
| Acesso ao editor | PUT /jrc_flow_delegation/configuration, POST /jrc_flow_delegation/registration e /jrc_flow_delegation/sessions | Broker /v1/flow-delegations/native-credentials, native-registration-challenges, native-registrations e native-sessions | Emissão e uso têm permissões distintas. A sessão limita caixas e ações |
| Configurar telefonia | GET ou PUT /telephony_integration e POST /telephony_integration/test_connection | POST /api/v1/auth/login, GET /api/v1/admin/dashboard-extension | Configuração local e diagnóstico de identidade |
| Filas e membros | /jrc_contact_center/queues e /jrc_contact_center/queue_memberships | GET /api/v1/admin/dashboard-queue e /api/v1/admin/filas | Consulta externa e administração local separadas |
| Desenhar | /jrc_contact_center/ivr_drafts, POST /preview na coleção e POST /simulate no item | Sem escrita externa | Rascunho, revisão e simulação |
| Conferir | POST /jrc_contact_center/ivr_drafts/:id/brd_plan | GET dashboard-extension e dashboard-queue quando inventory é true | revision obrigatória e dtmf opcional |
| Outros inventários | Consultar conforme disponibilidade do adaptador | GET /api/v1/dids, /api/v1/admin/ramais, /api/v1/admin/audios, /api/v1/admin/uras | A existência de uma rota no fornecedor não garante que o painel a implemente |
| Histórico | POST /telephony_integration/synchronize quando homologado | POST /api/v1/admin/relatorio-cdr/search | Conciliação posterior, fora do caminho de voz |

Exemplo de ensaio sem chamada, na revisão 3 de uma URA autorizada.

```json
{"revision":3,"inventory":true,"dtmf":"1"}
```

O servidor determina a fila. Um ID de destino enviado pelo navegador não seleciona a transferência. O modelo de transporte isolado recebe conta, chamada, unidade, fila local e fila externa. O teste usa um transporte falso que deduplica por conta e chamada. Aceite do comando não confirma atendimento. Resposta incerta requer reconciliação antes de qualquer repetição.

## Ativação ainda pendente

A [especificação bRd](https://pabxdev.jrcpabx.com.br:8080/docs/client/openapi.yaml) foi novamente consultada. A versão 1.0.0 coincide com a matriz de 129 operações. Ela descreve administração de URAs e filas, sem operação HTTP documentada para transferir uma ligação viva. Não usar a atualização de fila como transferência. O PUT de fila pode substituir membros e o de URA pode substituir opções.

Para DTMF, priorizar execução no próprio PABX em uma URA de homologação separada. Validar áudio, opções Q para fila, U para submenu, H para horário e F para encerramento, confirmação de identidade, repetição, silêncio e resposta inválida. Confirmar com o fornecedor o formato de opcao e a semântica de cada destino. Não publicar nem mudar DID sem autorização. Para decisão dinâmica por chamada, exigir interface de mídia/eventos suportada pelo bRd ou um ramal SIP dedicado de homologação. O webphone de um usuário não é o executor autônomo. O transporte real precisa de eventos autenticados, armazenamento durável da decisão, confirmação de entrada na fila e atendimento humano, reconciliação e contingência independente do navegador.

Medir separadamente entrada até primeiro áudio, tecla até toque, toque até atendimento e latência da API. Testar fora de horário, lotação, abandono, falha de áudio, chamada duplicada, falha de rede, operador pausado e isolamento entre empresas. Conferir registro, gravação autorizada e pós-atendimento no Control Desk. Não passar áudio ou decisão síncrona pela fila do Sidekiq.
