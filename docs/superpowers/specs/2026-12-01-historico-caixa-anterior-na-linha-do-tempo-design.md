# Histórico da caixa anterior na linha do tempo do JRC Conversas

## Decisão e objetivo

O agente consulta as mensagens da caixa antiga na mesma linha do tempo da conversa atual. A consulta lê os originais já gravados no JRC sob demanda. Mostra texto e anexos ainda disponíveis, com horário e caixa de origem. O atendimento ativo continua usando a rota de envio da conversa atual.

## Alternativas avaliadas

- Uma aba na mesma tela simplifica a paginação e exige uma ação adicional para consultar mensagens antigas. O usuário escolheu a própria linha do tempo.
- Importar registros históricos permite usar o leitor atual, mas cria cópias, ocupa a fila de importação e exige conciliação com os originais. O fluxo atual de importação também tem escopo próprio de mídia e origem. [Persistência de histórico existente](../../../app/services/jrc_broker/history_sync_messages.rb)
- Consultar registros originais com paginação própria e encaixá-los na lista existente atende à escolha do usuário. Exige vínculo explícito e regras separadas de leitura e interação no frontend.

## Vínculo e acesso

- Na primeira versão, o vínculo indica uma caixa anterior por caixa atual. Um administrador da mesma conta confirma esse par por operação administrativa auditável. A primeira versão usa essa operação para configurar o piloto. Definir a representação e a reutilização de uma superfície administrativa existente no plano técnico após conferir as tabelas de vínculo.
- Registrar o início comprovado da associação do número à caixa anterior e a data de corte da migração. A faixa de leitura começa no primeiro instante verificável e termina imediatamente antes do corte. Começar com uma caixa que tenha origem estável durante a faixa. Se houve troca de número, geração ou instância, liberar apenas a faixa para a qual houver prova de continuidade da identidade.
- O servidor confere a mesma conta e o mesmo número empresarial por evidência do vínculo ou identificação administrativa verificada. Nome da caixa e telefone exibido no contato não bastam como prova. Vínculo ausente, revogado, ambíguo ou divergente deixa o histórico indisponível.
- Resolver o contato no servidor, pelo mesmo registro da conta e seus vínculos nas duas caixas ou por correspondência individual comprovada. Casos com registros duplicados ou sem correspondência inequívoca ficam fora da consulta até revisão. O cliente fornece a conversa atual, e o servidor determina a origem autorizada.
- Autorizar leitura da conversa atual e de cada conversa legada antes de selecionar suas mensagens. Aplicar a mesma regra a anexos, cursores e reconsultas. A primeira versão reúne mensagens públicas individuais anteriores ao corte. Para acesso ao histórico, valem as permissões da caixa de origem. [Política de conversa](../../../app/policies/conversation_policy.rb)

## Leitura e apresentação

- A consulta de histórico retorna páginas limitadas de mensagens com identidade de origem, horário, caixa e dados públicos necessários à renderização. Buscar a primeira página sob demanda ao carregar mensagens mais antigas. Falha do histórico oferece nova tentativa no mesmo ponto e preserva a leitura e a resposta no atendimento atual.
- Ordenar a apresentação por data original em UTC e usar a origem e o ID como desempate estável. Usar cursor próprio para os originais legados. O endpoint atual de mensagens permanece com seus cursores por conversa. Mesclar páginas e mensagens ao vivo no cliente sem usar IDs legados como âncoras de paginação atual. [Paginação atual](../../../app/finders/message_finder.rb) · [Lista de mensagens](../../../app/javascript/dashboard/components-next/message/MessageList.vue)
- Mostrar o rótulo “Caixa anterior” com a origem na própria linha do tempo. A leitura usa a identidade do registro original. Se já existir uma cópia importada, esconder a duplicata na lista somente quando os identificadores de origem comprovarem equivalência. Texto ou horário iguais não comprovam a equivalência.
- Os itens históricos são de leitura. Ações sobre mensagens do atendimento, contadores de não lidas, automações, encaminhamento e composição usam a conversa atual. O leitor de anexos aplica a autorização da origem e indica quando o arquivo já está indisponível.

## Aceite inicial

- Duas caixas sintéticas da mesma conta e do mesmo número empresarial. O mesmo contato tem mensagens e um anexo na caixa anterior, além de mensagens novas e ação de responder na caixa atual.
- Exibir tudo em uma linha do tempo, em ordem cronológica, com origem e horário preservados. Testar timestamps iguais, múltiplas páginas, duas mensagens iguais de originais distintos e uma cópia importada cuja identidade canônica coincide.
- Validar recusa para outra conta, outro número, contato ou vínculo ambíguo, origem anterior à primeira data comprovada, revogação de acesso e tentativa de abrir anexo por cursor ou mensagem de outra caixa. Incluir navegação entre conversas durante o carregamento, recebimento ao vivo, falha da página histórica e repetição da consulta.
- Conferir que a leitura não cria mensagens nem trabalhos de envio e que a resposta normal continua usando a caixa atual. Medir o carregamento da primeira página da conversa e da página de histórico em separado.

Decisões propostas para a primeira versão incluem um único vínculo anterior por caixa, confirmação administrativa auditável, intervalo verificado de origem, leitura paginada sob demanda e aplicação das permissões de origem. A homologação começa com dados sintéticos e pode depois usar uma dupla de caixas autorizada do Grupo JRC.

### Configuração da candidata

O Rails lê `JRC_LEGACY_TIMELINE_BINDINGS_JSON` com uma lista de vínculos atestados. Cada vínculo contém `account_id`, `current_inbox_id`, `legacy_inbox_id`, `legacy_channel_id`, `legacy_channel_type`, `legacy_channel_updated_at`, `integration_id`, `instance_id`, `identity_revision`, `number_sha256`, `valid_from` e `cutover_at`. IDs Rails são inteiros. Datas estão em UTC. O número esperado entra como SHA-256 do E.164 com `+`, e a conta e o canal atuais são revalidados no banco. O campo opcional `legacy_history_account_identity` serve para reconhecer uma cópia importada quando a identidade da origem tiver sido confirmada. A operação de configuração registra o par, o intervalo e a evidência da identidade sem expor telefone ou cadastro de clientes nos logs. `[]` desabilita a leitura em todos os vínculos. O conteúdo é somente de leitura, protegido pelas permissões existentes. O download autenticado verifica novamente caixa, vínculo, contato, mensagem e anexo. Referências externas e arquivos com políticas específicas de custódia aparecem como indisponíveis nesta modalidade.

## Recorte operacional do Grupo JRC

A leitura utiliza a prova local de identidade enquanto ela estiver válida. Quando a prova vence, uma consulta autorizada pode atualizá-la sob demanda, com prazo conjunto de dois segundos e intervalo mínimo de 30 segundos por vínculo. A leitura histórica continua fechada se o Broker não puder comprovar a mesma identidade. A primeira página do atendimento fica fora dessa consulta.

- Pausar entrada, saída, automações e renovação de catálogo de grupos no fluxo QR do Grupo JRC. Preservar o histórico existente. O piloto deve medir a espera individual antes e durante a pausa e registrar o que ocorre com grupos recebidos nesse intervalo. Alterações na Evolution compartilhada ficam sujeitas à janela própria.
- Suspender a importação retroativa automática para as caixas do recorte. Manter a consulta aos registros existentes e o importador já disponível para uso manual por administrador autorizado. Identificar os disparadores automáticos antes da alteração e manter a recuperação de mídia das mensagens novas como parte do atendimento ao vivo.
- Usar 20 MiB por anexo como teto proposto para envio de mídia pelo atendimento via Broker. A base observada usa 16 MiB no validador do Broker e na entrada de mídia correspondente do JRC. Validar o menor limite aplicável ao tipo e ao provedor e alinhar o limite aceito na tela, nos endpoints relevantes, no proxy e nos workers. Cobrir arquivos abaixo, exatamente no teto e acima do teto. Medir o efeito em memória e tempo de processamento. As campanhas da Meta seguem seu próprio contrato de mídia.
- Verificar recebimento e saída individual de texto, foto, voz e PDF, com correlação de recibos. Medir o tempo até o primeiro despacho e confirmar que a leitura histórica não cria mensagens nem trabalhos de envio.
