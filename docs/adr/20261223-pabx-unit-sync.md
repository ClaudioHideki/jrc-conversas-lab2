# Sincronização de cadastros do PABX por unidade

## Decisão

No Control Desk, abra PABX JRC e escolha a categoria em Sincronizar cadastros. Selecione a unidade ativa, consulte o PABX, confira as diferenças e confirme a seleção. Salvos no JRC consulta a última cópia local. Filas mantém o fluxo próprio de vínculo.

O catálogo representa a configuração observada na central. Uma importação não associa ramais a pessoas, não altera credenciais, não publica rotas ou URAs e não substitui calendários. O catálogo de áudios registra identificação, nome e tipo. A biblioteca continua responsável por receber e inspecionar os arquivos.

## Garantias

A leitura continua sujeita à conta habilitada, HTTPS, confirmação da identidade na mesma sessão e autorização administrativa completa. Registros da mesma origem e categoria têm uma única unidade proprietária por conta. A referência de empresa e unidade de negócio é verificada em cada acesso. O conteúdo é criptografado e o número completo fica fora das respostas e do histórico de auditoria.

A leitura de expediente detalha até quatro grupos por página. As demais categorias exibem até cinquenta itens por página. Ao confirmar, o servidor consulta a central novamente antes de bloquear os registros, valida a versão de cada item e grava o lote e sua auditoria em uma transação. Um conflito cancela o lote. Uma ausência na consulta mantém o registro salvo.

A migração adiciona uma tabela independente. Para reverter a aplicação, use a imagem anterior e conserve a tabela para preservar o histórico. Não execute a reversão da migração com cadastros que precisem ser mantidos.
