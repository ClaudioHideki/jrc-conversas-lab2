# Contrato externo único — Control Desk / JRC PABX

Revisão de 14/12/2026. Este é o pedido consolidado ao fornecedor para os dois Word complementares. Não contém credenciais nem autoriza chamadas reais, publicação ou comandos. A presença de um caminho no código não comprova sua homologação.

## Endpoints já usados pelo cliente nativo

Fontes: `app/services/pabx/provider.rb`, `client.rb`, `contract.rb` e `scope_mapping.rb`.

| Método e caminho existente | Entrada usada pelo cliente | Contrato que precisa ser confirmado |
| --- | --- | --- |
| POST `/api/v1/auth/login` | Nomes dos campos: `email`, `password`; não enviar valores neste documento | Caminho real do token, validade, renovação, escopos e erros |
| GET `/api/v1/admin/dashboard-extension` | Sem filtros no cliente atual | `accountcode`, `statusMap`, identidade técnica do ramal e vínculo autorizado tenant/conta/unidade |
| GET `/api/v1/admin/ramais` | Sem filtros no cliente atual | IDs estáveis, número humano versus identidade SIP, unidade, estado, revisão, capacidades, paginação e limites |
| POST `/api/v1/admin/ramais/search` | `search`: ramal | Formato da busca, resposta e escopo por unidade; é consulta, não provisionamento |
| GET `/api/v1/admin/ramais/web` | Sem filtros no cliente atual | Ramais WebRTC disponíveis e suas identidades/escopos, sem expor segredos SIP |
| GET `/api/v1/admin/ramais/my-trunks` | Sem filtros no cliente atual | Identidade e estado dos troncos; escopo e capacidades permitidas |
| GET `/api/v1/dids` | Sem filtros no cliente atual | ID/número, tenant/accountcode/unidade, estado, revisão, destinos atuais e áudio associado; filtros e paginação reais |
| GET `/api/v1/admin/filas` | Sem filtros no cliente atual | IDs, unidade, agentes/equipes autorizados, distribuição, estado, capacidade e revisão |
| POST `/api/v1/admin/relatorio-cdr/search` | `datainicial`, `datafinal`, `horainicial`, `horafinal`, `paginacao`; `ramais` opcional; parâmetro da página configurado explicitamente | Mapeamento real de IDs, tenant, ramal, datas/fuso, duração, atendido, direção, status e gravação; total e páginas. Não inferir valores ausentes |
| GET `/api/v1/admin/relatorio-cdr/gravacoes-solicitadas` | Sem filtros no cliente atual | Envelope atualmente conferido: `solicitacoes.data`; confirmar estados, autorização e ligação com chamada/gravação |
| POST `/api/v1/admin/relatorio-cdr/download` | `link` autorizado da gravação | Referência e proprietário, tipo/bytes do áudio, limites, expiração e erros; download pelo proxy autorizado, sem URL pública improvisada |

A forma atual do CDR é provisória e configurável: total normalmente em `data.total`, linhas em `resultado.data` e página em `resultado.current_page`. Esses caminhos devem ser conferidos com exemplos reais sanitizados. O código não os trata como prova de um CDR real observado.

## Operações sem endpoint homologado

Não há método/caminho confirmado a preencher por suposição. Para cada linha, o fornecedor deve fornecer **método, caminho, parâmetros, esquema de resposta e exemplos sanitizados**.

| Domínio | Informação/operação necessária | Uso no Control Desk |
| --- | --- | --- |
| Campanhas telefônicas | Listagem e detalhe por unidade; ID estável, tenant, estado, revisão, finalidade e referências de áudio. Filtros, paginação e erros | Vincular áudios às campanhas do PABX; não utilizar campanhas WhatsApp/e-mail ou CRM |
| URA | Listagem/detalhe/versionamento; nós, entradas, ações e destinos; mapeamento do ID PABX ao rascunho/versão local | Comparação, simulação interna, aprovação e futura publicação |
| Áudios institucionais | Catálogo, leitura, upload/versionamento e usos; ID externo/versão, finalidade, codec, formato, taxa, canais, duração/tamanho máximos e checksum | Vinculação a URA/fila/DID/campanha, sem confundir áudio institucional com gravação de chamada |
| Configuração | Provisionar/alterar DID, ramal, fila, URA, distribuição, calendário e política de gravação; validação prévia e dependências | Aplicar somente versão explicitamente autorizada |
| Agentes e telefonia | Presença real, participação/elegibilidade, pausa/retorno e ACW; capacidades de originar, reter, transferir, monitorar e callback | Complementar a operação nativa sem inventar comandos/ACKs |
| Calendários | Horários, exceções, feriados, fuso e versão aplicada; limites de publicação | Preservar exceção da data → feriado → expediente semanal |
| Política de gravação | IDs autorizados de fila, URA, ramal, equipe e tipos de chamada; aplicação, aviso, retenção e armazenamento | E entre categorias preenchidas, OU dentro da categoria; unidade obrigatória; sem critério adicional exige confirmação explícita |
| Retenção e impedimento legal | Metadados confiáveis de retenção/bloqueio, referência de armazenamento, proprietário e operações suportadas | Impedir descarte indevido; não transformar prazo pretendido em prazo aplicado |
| Estado aplicado/ACK | Consulta do estado e versão efetivamente aplicados, IDs de operação e correlação | Diferenciar solicitado, aceito pelo gateway, pendente, falha e confirmado no PABX |
| Reversão | Operações reversíveis, leitura do estado atual, revisão base, dependências e chamadas em andamento; resultado e nova versão | Criar nova operação auditada; nunca apagar história nem presumir que aprovação aplicou a alteração |
| Eventos | Transporte, assinatura, cabeçalhos, algoritmo, timestamp/janela de replay, ID único, ordem e reentrega | Reconciliar eventos de chamada, fila, agente, gravação, configuração e ACK no tenant correto |

## Regras comuns obrigatórias para todos os contratos

1. Identidade explícita de tenant/accountcode e unidade em cada recurso, incluindo recursos sem unidade ou compartilhados. O Account autenticado é definido pelo JRC, não por payload do fornecedor.
2. IDs externos estáveis e distintos dos IDs locais; mapeamento de revisão/versão sem reaproveitar identidades de outra conta.
3. Concorrência (`expected_version`, ETag ou mecanismo real do fornecedor), idempotência, correlação, atomicidade e forma de consultar o resultado de uma requisição incerta.
4. Catálogo real de capacidades e permissões técnicas por operação. Ausência de capacidade não pode se tornar sucesso.
5. Estados e erros de validação, autorização, inexistência, conflito, limite, indisponibilidade e timeout. Não repetir comandos de resultado desconhecido por suposição.
6. Contrato de ACK e leitura posterior da versão aplicada. Aprovação comercial/administrativa não substitui confirmação técnica.
7. Consulta de impactos em chamadas em andamento e dependências antes de publicar/reverter.
8. Exemplos de paginação vazia/populada e respostas 400/401/403/404/409/422/429/5xx, além de timeout e duplicidade, quando suportados.
9. Documentação/OpenAPI e exemplos JSON **sanitizados**, sem tokens, senhas, credenciais SIP, gravações ou dados reais de clientes.
10. Ambiente/tenant exclusivo para homologação, catálogo sintético e autorização específica antes de qualquer chamada externa.

## Limites atuais

O adaptador `JrcContactCenter::Providers::BaseAdapter` mantém as capacidades externas como `pending_contract` e bloqueia `dispatch`. A integração de leitura existente, os rascunhos locais, as permissões, a auditoria e a Central de Aprovações devem continuar sendo reutilizados. Nenhum endpoint novo foi inventado e nenhum comando real foi executado nesta revisão.

A comparação, a justificativa e o impacto de propostas, a preparação de restauração local, os critérios combinados da política e o destino interno NICO já possuem implementações nativas e evidências dirigidas registradas na matriz V8. Não devem ser reconstruídos. A validação consolidada, os assets de produção e a imagem ainda têm gates próprios abertos; presença de código ou CI parcial não significa aceite integral.

A leitura da versão aplicada, a reversão no fornecedor e os vínculos publicados continuam dependendo do contrato externo. A remoção segura de áudios também precisa de uma consulta autoritativa e completa das referências publicadas (recurso, ID/versão do áudio, tenant, unidade e estado aplicado), com paginação/completude verificável. Ausência de contrato não comprova ausência de uso. Nenhum caminho, parâmetro ou retorno de fornecedor é presumido.

Em 16/12/2026, foi aprovada a retirada somente do catálogo local para novos usos, preservando arquivos, versões, históricos e todos os vínculos existentes. Essa ação não exclui arquivos nem altera configurações ou versões publicadas no PABX e não depende de inventar uma consulta externa. A consulta autoritativa e completa acima continua necessária para qualquer futura operação que possa excluir, substituir ou publicar um áudio no fornecedor. A exclusão física permanece bloqueada. A geração de voz e a execução de IA continuam independentes da operação principal e dependem das capacidades reais do provedor da conta para a homologação externa.
