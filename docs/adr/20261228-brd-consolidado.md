# Catálogo, monitor e histórico bRd no Contact Center

Esta decisão complementa a [leitura paginada dos ramais](20261228-brd-extension-pages.md) no LAB2. A validação é local com dados sintéticos. O contrato observado foi informado pela equipe. A homologação da central continua pendente.

## Inventário e diagnóstico

| Área existente | Problema ou limite | Decisão |
| --- | --- | --- |
| Client, Provider, BrdInventory, Diagnostics e ScopeMapping | O dashboard podia identificar a conta somente em filters. Um novo token podia invalidar a prova anterior. | Conferir a identidade declarada e a sessão que autorizou a leitura. Divergência, ausência de identidade e erro explícito bloqueiam a operação. |
| BrdCatalog, BrdExtensionPages, BrdDetails | O mapa de status dos ramais e os demais envelopes paginados têm formatos diferentes. | Manter o leitor de ramais, compartilhar conferência de páginas e usar projeções por recurso. Só pedir páginas numéricas no caminho original. Verificar tamanhos, totais, IDs e conta antes da revisão. Limites de 500 páginas e 25 mil registros. |
| PabxCatalogSync, PabxEntry e filas de voz | Recursos de origens ou unidades distintas podem compartilhar um identificador. | Restringir o catálogo à origem e ao escopo da unidade. Preservar as etapas de revisão, leitura local e sincronização local. Falha parcial não deve provocar remoções. |
| PabxMonitorPage e PabxMonitorController | Credenciais locais, cadastro remoto e indicadores técnicos têm populações diferentes. | Cruzar número reversível, ID, equipes e unidade. Manter todos os usuários de um ramal compartilhado. Mostrar ausência de informação e falha de coleta separadamente. |
| PabxPublicationPlan, Options, Scope, Publisher, BrdCommand e BrdPublicationProbe | Código da fila e número administrativo podem divergir. HTTP de sucesso pode representar apenas validação. | Diferenciar id, name e qId. Preservar revisão assinada, reserva, confirmação, auditoria e reconciliação por leitura. Bloquear perda de membros e recusar confirmação ambígua. |
| Editor de URA, catálogo local e formulário de publicação | Os menus salvos precisavam de simulação vinculada ao DID e à unidade. | Caminho interativo local com teclas, áudio, timeout, repetições, retorno, alertas de ciclos e referências não resolvidas. Manter as edições e a publicação nos fluxos próprios existentes. |
| Contract, Sync, Access, CallHistoryPanel e TelephonyCallRecord | Datas sem fuso, cliente diferente do tenant, múltiplos segmentos e termos em português. | Exigir mapeamento explícito, guardar as referências opcionais de relatório, proteger o cursor e impedir ambiguidade na importação. |
| Gravações, qualidade e NICO | A referência de download para arquivo_audio ainda carece de confirmação. | Tratar a indicação sanitizada de presença separadamente. Preservar os controles existentes e manter a integração externa dependente de autorização. |

Foram reaproveitadas as rotas Rails existentes de monitor, sincronização do catálogo, configuração de telefonia e histórico. Os componentes ficam no Control Desk, Monitor PABX e Webphone. A solução não exige alterações de menu global, proxy, Docker ou imagem base.

## Contrato de leitura e permissões

- A identidade do dashboard pode vir de `accountcode` ou `filters.accountcode`. Se ambas forem declaradas devem concordar. Cada linha paginada precisa de identificação de conta. O escopo publicado permanece separado da leitura.
- Ramais usam `ramais.data` e aceitam a lista legada. DIDs, URAs, áudios, expedientes e detalhes de filas administrativas usam o paginador de recursos. Para importar filas, continua valendo o catálogo de filas do dashboard. A administração e o monitor consultam também `/admin/filas`.
- Na leitura de números, `alias` pode trazer o DID. A referência R aponta para um ID remoto. A via T fica sem conversão automática. A escrita anterior de U foi preservada. O simulador resolve referências locais únicas na unidade. O código não cria ramais, agentes ou vínculos de fila ao abrir a página.
- O monitor ampliado exige acesso completo sem restrição organizacional, permissões de configuração e administração, integração ativa em HTTPS e a conta autorizada em `JRC_BRD_READ_ACCOUNT_ID`. Os demais perfis seguem os controles originais. O cache sanitizado dura 10 segundos. A reserva temporária para evitar consultas simultâneas depende de um cache Rails compartilhado entre processos com gravação condicional. Os vínculos locais são recalculados a cada leitura. O departamento exibido usa a categoria da unidade.
- Indicadores do dashboard são da central. Os contadores do quadro usam os ramais filtrados. O registro de cadastro e o estado operacional podem diferir. Grupos com apenas uma contagem não identificam pessoas. O horário de geração remoto exige data com fuso explícito. Detalhes brutos de chamadas, canais e credenciais ficam fora da interface.
- As opções de tronco permanecem em **Ramais**, condicionadas à autorização de publicação da unidade. As estratégias, mídia MP3/WAV, limite de 20 MB, versionamento, restrições de chamada internacional, permissões e módulos externos conservam seus fluxos existentes.

## Configuração do CDR

No painel da integração, um Super Admin pode declarar o identificador de cliente independentemente do tenant. Antes de mudar a identidade, desligar a sincronização, confirmar o identificador com o provedor e informar fuso explícito e o campo `tenant` do mapeamento como `cliente_id`. O servidor registra a autorização com `scope_mapping.cdr_identity` no formato `cliente_id:<ID>`. O campo em branco conserva a autorização. Mudanças de escopo revogam as concessões de histórico afetadas. Revisar essas concessões antes do uso.

| Opção | Condição de uso |
| --- | --- |
| `cdr_rows_path`, `cdr_total_path`, `cdr_page_parameter` | Conferir `resultado.data`, `resultado.total` e `page`. Se também vier `data.total`, conferir a consistência. Usar o tamanho de página suportado pela central. |
| `unique_id`, `segment_id` | Usar `uniqueid` e, somente se confirmado, o identificador estável do segmento. Duplicidade sem desambiguação interrompe o lote. |
| `started_at`, `direction`, `status` | Mapear a data confirmada, por exemplo `calldate`, e os campos `direcao` e `status`. Horários locais ambíguos ou inexistentes são rejeitados. Valores desconhecidos permanecem desconhecidos. |
| `extension` ou `inbound_extension`, `outbound_extension`, `local_extension` | Confirmar qual campo identifica o ramal em cada direção. Uma fila ou número público pode aparecer em origem ou destino. Não preencher com base apenas na aparência numérica. |
| `duration_seconds`, `answered_seconds` | O uso de `tempo_total` e `tempo_atendimento` depende da confirmação explícita do significado e da unidade em segundos. |
| `did`, `queue_id` | Mapear somente quando confirmados. A unidade é resolvida por uma fila de voz local com referência bRd. |
| `recording_reference` | Para `arquivo_audio`, sinalizar presença quando reconhecida, sem guardar o caminho como chave de download. Manter a reprodução protegida até homologação. |

A consulta pessoal conserva a janela de autorização SIP. O filtro de ramal apenas restringe a relação já autorizada. A consulta supervisionada não permite exportar nem filtrar por gravação. CSV e XLSX abrangem a página pessoal atual, com permissão de relatórios e sem bloqueio de exportação. As colunas excluem credenciais e referências de gravação.

## Homologação isolada

1. Usar a branch consolidada em ambiente de teste com PostgreSQL e Redis descartáveis, dependências dos lockfiles e saídas externas bloqueadas. Usar `RAILS_ENV=test` e confirmar o banco antes de rodar `bundle exec rails db:migrate`. A migration `20261228151000` adiciona `report_did` e `report_queue` opcionais a `telephony_call_records`. Não exige carga retroativa.
2. Manter `JRC_BRD_PUBLISH_SCOPE` sem novas concessões. Configurar `JRC_BRD_READ_ACCOUNT_ID` somente para a conta de teste. Nenhuma variável nova é obrigatória. Preservar chaves de criptografia do ambiente, sem expô-las nos registros. Usar apenas respostas sintéticas.
3. Em **PABX JRC → Sincronizar cadastros**, selecionar a unidade ativa e verificar os catálogos. Conferir pesquisa, paginação, origem, identificação interna e técnica, duplicidades e rejeição de conta divergente. A sincronização local mantém `provider_applied: false`.
4. Em **Monitor PABX**, conferir 40 cadastros, 48 identificadores, 37 Web, cinco disponíveis e 35 desconectados no cenário sintético. Verificar duas pessoas no mesmo ramal, filtros, indicadores indisponíveis, dez filas e vinte participações. Conferir a recuperação quando o provedor voltar.
5. Em **PABX JRC → URAs**, selecionar os registros salvos da unidade. Simular DID e teclas, incluindo destino ausente e ciclo. Conferir o editor de rascunhos e a revisão em separado.
6. No histórico, verificar período, direção, resultado, ramal, fila, unidade, DID, duração, gravação, página CSV/XLSX e negativa para outro usuário. Repetir o lote e simular falha na última página. Conferir que o cursor e o lote anterior permanecem íntegros.
7. Simular a publicação apenas com dublês. Verificar expiração após envio, estado `uncertain`, ausência de reenvio, reconciliação por leitura e auditoria. Não acionar a central real.

## Reversão e pendências

- Não houve implantação. Para descartar a avaliação basta voltar à referência de base em outro checkout. Preservar esta branch para auditoria.
- Caso uma implantação futura seja autorizada, guardar a referência anterior da aplicação e dos workers, backup do banco e configuração segura. Suspender sincronização e novas publicações, revisar operações pendentes e manter a auditoria. Restaurar o código e a configuração compatível, incluindo os mapeamentos CDR anteriores, e revalidar permissões. Manter as colunas adicionais para preservar dados. Em teste descartável, a reversão específica é `bundle exec rails db:migrate:down VERSION=20261228151000`. Ela exclui os dados dessas duas colunas.
- Pendem confirmação externa de T, equivalência dos campos de tempo, ramal por direção, IDs de segmentos, dados de gravação e edição de filas com atributos desconhecidos. Os fluxos de edição remota continuam condicionados ao escopo e à revisão. Não reenviar uma publicação incerta.
- O trabalho reaproveita a navegação e as integrações atuais. Não inclui um novo painel autônomo de troncos, um novo cadastro de departamentos, transcrição por IA ou um novo fluxo de gravações em CRM, Cadastro Mestre, Visão 360, Relacionamento e Service Desk. A validação sintética não habilita esses recursos nem comprova o comportamento da central real.
