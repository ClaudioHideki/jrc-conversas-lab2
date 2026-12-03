# Parte 1: equipes, compartilhamento interno, histórico e transcrição temporal

- Data: 30/11/2026.
- Estado: Proposta implementada na candidata; validação nativa e aceite integral pendentes.
- Continuidade: `56ec632392749afb6602d0e522b5451a4e149476`, recuperado do pacote recebido, sobre `c64edc26da5002a6f9afb7152fcbc33653e45050`.
- Escopo: figuras 3, 11, 12, 17, 20 e 22 da Parte 1, com efeitos limitados nos leitores das figuras 18–19.

## Contexto

A revisão dos dois documentos da Parte 1 e do código recuperado encontrou lacunas internas concretas. Equipes e filas eram relacionadas por projeções de participação, sem vínculo administrativo explícito; o popup da equipe não reunia os controles pedidos. O compartilhamento de gravações não tinha operação própria com autorização e auditoria. A aba de ações reunia leitores separados, sem uma linha cronológica dos eventos nativos. O cliente de transcrição conservava apenas texto, descartando marcações de tempo quando o modelo as fornecia.

O histórico de aceite existente continua válido somente para seus SHAs, cenários e limites. Acrescentar código e testes locais não comprova execução em Rails, implantação ou homologação do PABX.

## Decisão

### Equipes e filas

Persistir a associação administrativa explícita em `JrcContactCenter::TeamQueueLink`, com migration aditiva, unicidade do par e chaves estrangeiras compostas que preservam a conta. O serviço aplica escopo corporativo atual, revalidação transacional, revisão otimista e auditoria nativa.

O vínculo organiza a equipe. A participação dos agentes, a supervisão, a elegibilidade, as concessões e os comandos de telefonia continuam nas respectivas fontes nativas. O popup reúne controles existentes; horários e distribuição abrem os editores nativos das filas vinculadas. A matriz de permissões organiza os direitos reais por módulo e ação, mantendo um controle por identificador de permissão. Uma capacidade agregada permanece agregada; a interface não cria novos direitos por coluna.

### Compartilhamento interno de gravações

Acrescentar o direito nativo independente `jrc_contact_center_recordings_share` e uma migration aditiva que amplia as listas fechadas de direitos admitidos sem atribuir novas permissões aos usuários existentes. O compartilhamento exige o direito atual e acesso à gravação e à chamada, revalidados na transação de autoridade da conta.

A operação prepara somente um caminho para a página autenticada de gravações, vinculado aos identificadores da gravação e da chamada. Ela não obtém mídia do provedor, não contém credenciais e não envia mensagens. Um identificador de solicitação reutiliza o recibo de auditoria da mesma intenção; reutilizá-lo para outro alvo retorna conflito.

Quem abre o endereço precisa das próprias permissões atuais. A leitura do destino confere a identidade da chamada antes de projetar seus metadados. Ouvir e baixar continuam operações independentes. A interface diferencia link preparado de link copiado e oferece seleção manual se a área de transferência não estiver disponível.

### Histórico de ações

Criar uma projeção de leitura, sem novo livro de eventos. Consultar análise disponível, revisões humanas, auditorias de tarefas, eventos de chamados, auditorias do Relacionamento e tentativas de automação. Cada fonte mantém autorização, paginação e falhas próprias.

O estado atual, responsável e prazo vêm do destino atualmente autorizado. Dados históricos de auditoria não concedem acesso ao destino nem substituem seu estado atual. A fonte Nico conserva apenas a análise disponível; a interface informa esse limite. A lista ordena os eventos das páginas carregadas e não se apresenta como um histórico integral quando há outras páginas ou fontes indisponíveis.

### Transcrição e áudio

Conservar os segmentos efetivamente retornados pelo serviço de transcrição no JSON nativo `payload_completo`, sem outra tabela externa ou alteração de schema do Supabase. O envelope registra versão, modelo, chamada, duração informada, digest do texto e digest dos bytes de áudio enviados. IDs, tempos, ordem e limites de tamanho são validados. Textos globais diarizados podem conter rótulos que não aparecem nos textos dos segmentos; ambas as representações permanecem intactas.

O campo de timing e o motivo de indisponibilidade são reservados ao pipeline de transcrição. Qualquer conteúdo com esses nomes produzido pelo modelo de análise é removido antes de adicionar a proveniência verificada. As análises antigas continuam imutáveis e não são reprocessadas automaticamente.

O endpoint de mídia informa o digest dos bytes entregues após sua autorização. A interface só habilita o salto temporal quando chamada, seleção e digest do áudio correspondem à transcrição. O player nativo recebe uma solicitação de posição vinculada à sua URL, aguarda a duração real e não começa a tocar por causa do salto. A autorização e a auditoria anteriores a cada reprodução continuam vigentes.

O leitor de análise possui limite de 1 MiB. O cálculo para persistência considera o envelope inteiro, incluindo resumo e texto repetidos fora de `payload_completo`, escape JSON e reserva para identificadores. Se apenas os segmentos fizerem esse limite ser ultrapassado, a análise e o texto completos permanecem legíveis, os segmentos são omitidos integralmente e a interface informa o motivo. Se a análise inteira já não couber sem os segmentos, a operação retorna erro antes de persistir uma análise ilegível.

O modelo configurado na conta permanece o mesmo. Para `whisper-1`, a requisição usa `verbose_json` e granularidade `segment`; para `gpt-4o-transcribe-diarize`, usa `diarized_json` e `chunking_strategy=auto`. Modelos que retornam somente texto continuam sem sincronização. A configuração explícita de `gpt-transcribe` usa o campo de idiomas documentado. Referência: [contrato oficial de criação de transcrição](https://developers.openai.com/api/reference/resources/audio/subresources/transcriptions/methods/create/), consultado em 30/11/2026. A escolha e a eventual migração de modelo permanecem decisões da conta.

## Consequências e limites

- A associação de equipes e o direito de compartilhamento requerem duas novas migrations no ambiente de destino; sua autoria não representa execução no banco. Migrations históricas permanecem intactas.
- A sincronização existe somente para a fonte que forneça tempos válidos e para o áudio correspondente. Não há reconstrução de tempos por tamanho de texto, duração estimada ou modelo de análise.
- A curva de sentimento por instante depende de uma fonte com sentimento e tempos. Os segmentos de fala não são convertidos em sentimentos inventados.
- A validação local de componentes e a inspeção em Chromium com dados sintéticos são evidências suplementares. O gate nativo preserva Rails/PostgreSQL/Redis, revalidação e Chrome do próprio ambiente.
- Os 63 caminhos reservados da continuidade de notificações permanecem preservados. A lista e seus hashes não substituem os arquivos ainda ausentes.
- Publicação, implantação, ACK de comandos PABX e aceite operacional exigem evidências próprias.

## Evidências

Ver [relatório da candidata](../jrc_contact_center/control_desk_completion_candidate_20261130.md) e [recibo estruturado](../jrc_contact_center/control_desk_completion_candidate_20261130.json). A matriz das 23 figuras recebe referências à candidata sem promover estados de aceite por contagem de testes.

## Filtro Empresa confirmado em 03/12/2026

O usuário confirmou empresa do cliente no Cadastro Mestre. Reutilizar o CompanyPicker e os escopos nativos de DirectoryPolicy, CorporateCoverage e ContactDirectory. A interface identifica o cadastro atual; a seleção restringe chamadas com contact_id explícito cujo contato pertence atualmente à empresa. O snapshot company_id da chamada permanece intacto. Empresa emissora da unidade e coincidência de telefone não constituem esse vínculo. Listagem, indicadores e CSV passam pelo mesmo RecordedCalls.filtered, sem novos grants, cadastro paralelo ou migration. A candidata exige homologação nativa antes de promover requisitos da matriz.
