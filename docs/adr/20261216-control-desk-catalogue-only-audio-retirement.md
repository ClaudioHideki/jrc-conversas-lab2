# Retirada de áudios somente do catálogo do Control Desk

Data: 16/12/2026. Decisão funcional aprovada pelo usuário.

## Problema e decisão

As figuras 6 e 16 preveem uma ação de exclusão, mas proíbem apagar um arquivo publicado ainda referenciado. A decisão aprovada para esta entrega é retirar o áudio do catálogo para novos usos, preservando o arquivo físico, as versões, o histórico e todos os vínculos existentes. Esta ação não é exclusão física e não é publicação no PABX.

A biblioteca, seus serviços e seu armazenamento existentes continuam sendo a única origem. Uma retirada acrescenta um registro imutável em `AudioCatalogRetirement`; não altera a estrutura histórica protegida pelo recibo de schema dos áudios. Não há restauração implícita nem reativação automática.

## Operação e autorização

- A retirada individual exige fonte e revisão atuais, confirmação explícita e permissão nativa de configuração na conta e unidade.
- A retirada dos selecionados reutiliza a mesma decisão, com no máximo 20 identidades distintas da unidade. A transação confirma todas as revisões e bloqueia as linhas em ordem estável; um conflito ou uma negação impede o lote inteiro.
- O backend revalida a autoridade e o escopo. A interface retira os dados e invalida respostas tardias quando conta, unidade ou perfil mudam.
- Novas versões, cópias e novas seleções de um áudio retirado são bloqueadas. Um vínculo existente com a mesma identidade e versão pode permanecer; desvincular continua permitido. Uma repetição de recibo já concluído preserva a sua identidade.
- Detalhes, histórico e reprodução autorizada continuam disponíveis. Nenhum direito de arquivo ou de configuração nasce da retirada.

A busca dos retirados usa uma subconsulta de identidades da conta dentro da relação autorizada da biblioteca. Ela preserva o filtro da unidade e evita que a associação incluída force uma junção com outras colunas `name`. A regressão nativa reproduz `PG::AmbiguousColumn` na implementação anterior e comprova a busca, o resultado vazio e a revogação na relação corrigida.

## Persistência e compatibilidade

A migration prospectiva `20261216121000` cria o registro com chaves de conta, unidade, áudio e ator, identidade única e proteção de imutabilidade. As migrations publicadas e os recibos históricos permanecem preservados. O schema deve ser gerado a partir do PostgreSQL sintético comprovado, sem edição manual dos recibos antigos.

A disputa comprovada na primeira leitura simultânea de `MAXIMUM_FILE_UPLOAD_SIZE` é tratada apenas em `AudioFileInput`: um savepoint desfaz a tentativa concorrente e uma leitura nova usa o valor vencedor. Se o valor não existir, o erro original continua visível. O limite configurado não é aumentado e o serviço global não é alterado.

## Evidência e limites

Os testes dirigidos estão em `audio_catalog_retirements_spec.rb`, `audio_catalog_retirement_spec.rb`, `audio_upload_concurrency_spec.rb`, `queue_audio_binding_concurrency_spec.rb` e nos componentes nativos da biblioteca. A comprovação de execução, os relatórios e as capturas permanecem no ambiente privado de QA, vinculados às fontes exatas.

Esta decisão não declara aceite integral de figura, projeto, imagem Docker ou fornecedor. A identificação de números, campanhas telefônicas e versões aplicadas do PABX continua dependendo do contrato autoritativo documentado; não é inferida de nomes, CDR ou configurações locais. Não há exclusão de blobs, publicação de configuração ou operação real de telefonia.
