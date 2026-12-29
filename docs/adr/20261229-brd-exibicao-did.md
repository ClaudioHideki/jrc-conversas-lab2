# Identificação do número virtual no Control Desk

Proposta implementada localmente em 29/12/2026 sobre `cd92dce78`. Altera a política de exibição descrita na [sincronização por unidade](20261223-pabx-unit-sync.md) apenas para a consulta administrativa de Números.

## Contexto

A lista de sincronização mostrava só o final do número e o código de destino do provedor. Dois números com o mesmo final eram difíceis de distinguir. A letra T identifica o tipo de roteamento, mas sozinha não permite escolher uma regra de horário.

## Decisão

- A interface administrativa solicita `display_did=1` na consulta de Números da unidade, na cópia local e nas opções do editor. Os controles de conta, perfil administrativo, origem e unidade permanecem obrigatórios. As opções de publicação continuam exigindo a permissão e o escopo correspondentes. As respostas usam `Cache-Control: no-store`.
- O servidor apresenta em `name` o DID normalizado de 5 a 20 dígitos com sinal de mais opcional, preservando zeros iniciais. Exige correspondência com o final mascarado. Sem essa confirmação ou sem o parâmetro, conserva a identificação protegida. O catálogo geral, o simulador de URA, o registro criptografado e a auditoria preservam as regras anteriores.
- A lista separa o número do ID no PABX. Exibe o tipo de destino por extenso e usa “Destino não informado” para códigos desconhecidos ou conflitantes. A revisão remota pode apresentar o nome de um horário ou grupo se houver uma referência confirmada no diretório correto da mesma leitura. O valor isolado de `via` ou de `forward_alias` não identifica o horário. A exibição não cria um vínculo nem autoriza sua publicação.
- A confirmação da importação continua enviando apenas IDs e revisões dos itens na página e unidade escolhidas. A mudança dispensa migração. Para voltar à apresentação anterior, omita o parâmetro de visualização ou utilize a versão anterior da aplicação.

## Validação local

Os testes de requisição em `pabx_catalog_sync_spec.rb` e `pabx_publications_spec.rb` conferem o acesso administrativo, a recusa para agente ou conta externa, o isolamento entre unidades, números com o mesmo final, compatibilidade com a máscara, diretórios e revisão de importação. Os testes Vue em `PabxResourceSync.spec.js` e `PabxRoutingDesk.spec.js` cobrem as legendas, os envios e a edição sem pré-seleção indevida. A prévia com dados sintéticos em Chrome cobre telas de 960 e 390 pixels. A validação autenticada da aplicação completa e o aceite em telefonia real continuam pendentes.
