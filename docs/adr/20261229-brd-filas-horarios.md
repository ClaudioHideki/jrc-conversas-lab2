# Filas em lote e destinos de atendimento do PABX

Proposta implementada e validada localmente em 29/12/2026 na branch `codex/brd-integracao-completa`. Complementa a [integração por operação](20261229-brd-integracao.md). Base `dc010004e`, serviços `ccd96e1ca` e interface `5107ba912`.

## Contexto

O painel de filas pode fornecer um nome técnico curto. A consulta administrativa contém o número `qId` e a descrição comercial. Um catálogo de expedientes de ramal vazio é compatível com uma central que tem horários de atendimento e grupos personalizados cadastrados. Os três tipos podem compartilhar um mesmo ID numérico.

## Decisão

- A sessão verificada consulta `dashboard-queue` e `filas`. A lista do painel define as filas elegíveis. O cruzamento usa o ID, conserva o nome técnico e descarta o sufixo telefônico da descrição. O número serve para pesquisa e conferência. A integração continua usando `brd:queue:<id>`. Sem acesso à consulta complementar, o painel verificado continua disponível. Uma conta divergente ou IDs duplicados invalidam a leitura.
- O endpoint existente `POST pabx_catalog/queues` aceita uma operação individual ou uma unidade e um vetor `items` com 1 a 50 operações. Cada linha possui ID remoto, revisão e modo de criação ou vínculo. O vínculo exige também o ID local e a revisão da fila. IDs repetidos são recusados. A aplicação relê o PABX antes de bloquear a conta e revalida o acesso e as revisões na transação local. Um conflito desfaz o lote. A resposta de sucesso informa a quantidade, a unidade e `provider_applied: false`.
- O cartão compara vínculos pelo ID remoto. Só as pendentes do filtro entram na revisão. Um nome idêntico e único sugere uma fila de voz da mesma unidade. O operador pode ajustar a sugestão e precisa confirmar. Uma nova fila recebe o código `BRD-<id>`, a estratégia do provedor e o estado inativo. Um vínculo mantém a configuração local. Uma fila ausente da consulta conserva sua referência.
- A revisão com `include_routing=1` consulta `times` (C087) em Horários, URAs e Números. Horários e Números também consultam `grupos-customizados` (C042). A lista de `expediente` continua responsável pelos turnos dos ramais. As leituras adicionais usam paginação numérica e validam a conta. Um catálogo complementar indisponível aparece com aviso próprio.
- Os destinos consultados não viram expedientes nem ampliam permissões. A comparação de `times` e `custom_groups` considera a unidade, o recurso, o ID e o nome autorizados em `JRC_BRD_PUBLISH_SCOPE`. O editor só permite escolher opções fornecidas pelo servidor. A revisão e a conferência remota anteriores à publicação continuam obrigatórias. O caminho legado de expedientes continua identificado quando não há lista de `times` configurada.

## Verificação sintética

1. Em Filas e Equipes, comparar a lista do painel com a lista administrativa em ordem diferente. Pesquisar pelo número e pelo nome técnico. Abrir **Importar filas em lote**, escolher a unidade e conferir o resumo antes de confirmar. Repetir a seleção após alterar uma revisão ou tentar vincular outra unidade deve resultar em conflito sem gravação parcial.
2. Em Horários, usar uma resposta sem expedientes, com dois horários e dois grupos. Verificar a busca, IDs coincidentes, escopos distintos e a indicação dos pendentes.
3. No editor de URA, selecionar Regras de horário. Em Números, conferir o horário atual e selecionar um grupo personalizado. Destinos divergentes devem ficar desabilitados. Não enviar comandos para uma central.

Foram aprovados 625 exemplos Rails com PostgreSQL e Redis descartáveis e 228 testes Vue em 17 arquivos. O Chrome local executou os componentes com API simulada e rede bloqueada. O teste de dez filas na interface preservou uma vinculada, propôs um vínculo e confirmou oito criações na simulação. O spec Rails também verificou uma importação de dez filas novas e sua repetição.

A validação utilizou Ruby 3.4.4, Rails 7.1.5.2 e dependências locais de teste. A versão Ruby definida no repositório é 3.4.12. Os 31 exemplos de vínculo e concorrência de áudio institucional exigem o ambiente hospedado do GitHub Actions e permanecem pendentes. As proteções desses testes foram mantidas. A homologação completa com as dependências fixadas, a aplicação autenticada e o aceite externo continuam separados desta rodada. Não houve migração, alteração de ambiente do cliente, publicação de imagem ou implantação.
