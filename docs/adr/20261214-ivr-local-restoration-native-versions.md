# Preparação local de restauração de URA

## Escopo

Os requisitos D1-P0079-C01, D1-P0178-C01, D1-P0183-C01 e D2-P0315-C04 pertencem ao mesmo Control Desk. O editor já permite carregar e exportar versões históricas; essa implementação é preservada. O complemento prepara uma nova versão local com justificativa e recibo auditado, reutilizando a versão completa de IvrDraftVersion e IvrDraftWrite. Não cria outro cadastro nem tenta reconstruir uma configuração a partir do log sanitizado.

## Limites de autorização

A preparação exige os direitos nativos atuais de configurar a URA e a interseção da cobertura presente/histórica da unidade. Não concede permissões nem usa o ator original da versão como autoridade. As referências de fila, áudio e calendário são revalidadas pelo escritor existente. A decisão final sobre comandos, publicação e reversão de uma versão efetivamente aplicada no PABX continua bloqueada pelo contrato e pela leitura de estado externo ausentes.

## Integridade

A entrada é JSON limitado, com origem histórica, checksum, revisão atual explícita, UUID e justificativa. O servidor escolhe a versão dentro do rascunho e da conta autorizados, cria outra revisão sem alterar as anteriores e registra sua origem na auditoria nativa na mesma transação. A mesma identidade só reconhece o recibo do mesmo ator e conteúdo; colisões com gravações normais ou outra justificativa são rejeitadas. Falha da auditoria deve reverter a criação da versão. Não existe comando ou estado de aplicação no PABX nesse fluxo.

## Interface

O histórico recebe uma ação própria de preparação, dentro do popup existente. O carregamento/exportação históricos e a edição corrente permanecem disponíveis. A preparação não substitui um rascunho com alterações pendentes. Exige comparação, justificativa e confirmação; resposta incerta conserva o corpo/nonce e requer consulta explícita do mesmo recibo. Mudança de conta/perfil ou resposta negada retira os dados anteriores. A origem e o motivo aparecem no detalhe de auditoria autorizado; definições completas e nomes não são copiados para o log.

## Estado do checkpoint

Implementação candidata ainda não testada. Foram preparados 15 casos de API/PostgreSQL, incluindo três corridas em conexões distintas sem transação externa de fixture; sete casos Vue; e uma regressão do detalhe de auditoria. Precisam de lint, execução nativa, integração no popup e Chrome real em quatro modos. Este documento não promove requisitos, não atesta reversão externa e não libera imagem ou implantação.
