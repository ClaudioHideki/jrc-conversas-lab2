# Continuidade das notificacoes nativas do Control Desk

O rascunho preservado de 63 arquivos foi conciliado com a candidata `5d82b56c` sem encontrar alteracoes concorrentes nesses caminhos. Sua origem e os tres arquivos pendentes do checkout original permanecem intactos. A implementacao e continuada em `codex/control-desk-homologacao-20261202`; a main e a branch publicada original nao sao modificadas.

As notificacoes reutilizam o feed e o destinatario nativo do registro de destino, conforme decisao aprovada. O remetente original e o destinatario sao reautorizados; nao ha concessao automatica, selecao livre de destinatarios, copia de titulos de projetos privados nem envio por email, SMS ou PABX. Cada entrega tem recibo independente e nao reexecuta a acao de negocio. A configuracao exige escolha e revisao explicitas numa nova versao; regras historicas permanecem sem ativacao retroativa.

A migration do rascunho ainda nao publicado passa de `20261128210000` para `20261202010000`, apos as migrations M25/M26 ja commitadas. Sua fonte original e preservada fora desta branch. O SQL mantem SHA-256 `59f6cdc83e2d8658456926454516ddd3c38417becc9f69d1319c3b32372c0e07`. Nenhuma migration publicada e renumerada. A main foi consultada e nao possui colisao nesse timestamp.

O gate admite somente os dois novos hashes e continua executando a cadeia M1-M26 e a protecao contra retroatividade desconhecida. A CI acrescenta instalacao, recarga do schema, upgrade populado repetido, concorrencia, recibos e consumo real por Sidekiq/Redis em recursos descartaveis. Os exemplos que exigem o banco corporativo sintetico sao executados explicitamente nele e retirados somente do comando destinado ao outro banco; nenhum exemplo e omitido da CI.

O feed, o finder, o builder e o controller de notificacoes existentes recebem regressao dirigida, alem dos novos testes. Testes estaticos nao equivalem a homologacao nativa. O aceite permanece pendente ate a CI e o Chrome do novo SHA. Operacoes externas e retencao operacional real continuam dependentes das politicas e contratos autorizados.
