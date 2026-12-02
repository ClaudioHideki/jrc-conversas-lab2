# Continuidade das notificacoes nativas do Control Desk

O rascunho preservado de 63 arquivos foi conciliado com a candidata `5d82b56c` sem encontrar alteracoes concorrentes nesses caminhos. Sua origem e os tres arquivos pendentes do checkout original permanecem intactos. A implementacao e continuada em `codex/control-desk-homologacao-20261202`; a main e a branch publicada original nao sao modificadas.

As notificacoes reutilizam o feed e o destinatario nativo do registro de destino, conforme decisao aprovada. O remetente original e o destinatario sao reautorizados; nao ha concessao automatica, selecao livre de destinatarios, copia de titulos de projetos privados nem envio por email, SMS ou PABX. Cada entrega tem recibo independente e nao reexecuta a acao de negocio. A configuracao exige escolha e revisao explicitas numa nova versao; regras historicas permanecem sem ativacao retroativa.

A migration do rascunho ainda nao publicado passa de `20261128210000` para `20261202010000`, apos as migrations M25/M26 ja commitadas. Sua fonte original e preservada fora desta branch. O SQL mantem SHA-256 `59f6cdc83e2d8658456926454516ddd3c38417becc9f69d1319c3b32372c0e07`. Nenhuma migration publicada e renumerada. A main foi consultada e nao possui colisao nesse timestamp.

O gate admite somente os dois novos hashes e continua executando a cadeia M1-M26 e a protecao contra retroatividade desconhecida. A CI acrescenta instalacao, recarga do schema, upgrade populado repetido, concorrencia, recibos e consumo real por Sidekiq/Redis em recursos descartaveis. Os exemplos que exigem o banco corporativo sintetico sao executados explicitamente nele e retirados somente do comando destinado ao outro banco; nenhum exemplo e omitido da CI.

O feed, o finder, o builder e o controller de notificacoes existentes recebem regressao dirigida, alem dos novos testes. Testes estaticos nao equivalem a homologacao nativa. O aceite permanece pendente ate a CI e o Chrome do novo SHA. Operacoes externas e retencao operacional real continuam dependentes das politicas e contratos autorizados.

## Recarga do schema e projecao de leitura

No run `46905046045`, os 80 exemplos nativos de notificacoes passaram. A comparacao exata do upgrade bloqueou a candidata porque PostgreSQL reescreveu casts de arrays varchar para text em tres CHECK constraints ao recarregar o schema. Colunas, indices, trigger e corpo da funcao coincidiram; as tres representacoes originais estao preservadas no artefato `15623037204`.

A fonte da migration prospectiva M27 passa a usar arrays explicitamente text nos mesmos tres predicados. Nenhum estado permitido, regra de NULL, vinculo ou corpo da funcao e alterado. SQL e Ruby recebem novos hashes admitidos explicitamente; M1-M26 permanecem intactas. O gate continua exigindo hashes brutos identicos entre instalacao, recarga e upgrade, e duas execucoes completas da atualizacao. Nenhum normalizador ou exclusao de constraints e introduzido. A nova fonte precisa novamente de validacao nativa.

A linha do tempo da gravacao reaproveita a projecao autorizada das automacoes para exibir estado e horario reais da notificacao. E somente leitura: revalida o destino atual, remove os dados se o acesso foi retirado e nao transmite identidade do destinatario nem autoridade de nova tentativa. Novos testes de projecao PostgreSQL e Vue ficam separados do aceite completo de navegador. O lint focado desses arquivos antecede o lint integral para reduzir ciclos de diagnostico, sem substituir nenhum gate existente.

O requisito D2-P0417-C01 pede eventos cronologicos. A nova fonte de notificacoes le os mesmos registros Audited gerados pelos servicos de entrega e revisao, mantendo o estado e o horario de cada transicao. A contagem e a pagina sao filtradas pela autorizacao atual de origem e destino; a serializacao revalida o destino. Nao copia metadados privados nem acrescenta comandos de repeticao na gravacao. Cinco cenarios nativos preparados cobrem transicoes reais, mais de vinte eventos, retirada de acesso e conta estrangeira; nao substituem a homologacao HTTP e visual completa.
