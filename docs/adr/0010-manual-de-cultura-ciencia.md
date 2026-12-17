# 0010 — Ciência por versão do Manual de Cultura

**Estado:** Aceita para implementação da candidata local (23/11/2026).

O percurso usa a conta existente do JRC e a rota independente `/portal/manual-de-cultura`. O portal de chamados compartilha somente a autenticação nativa e o padrão de transporte. A Universidade mantém seu link e seu componente.

A permissão vem do vínculo próprio do Manual e da cobertura organizacional ativa em conta, empresa e unidade. O papel nativo do JRC, por si só, não concede administração do Manual. A habilitação dos primeiros administradores é uma operação separada e auditada.

O público da versão corresponde às unidades selecionadas. A publicação associa os vínculos habilitados e uma habilitação posterior entra nas versões publicadas para aquela unidade. A confirmação atualiza a associação do próprio colaborador com timestamp do servidor. A chave única de vínculo e versão, a transação e o evento registrado uma vez protegem a repetição e a concorrência. A troca de versão preserva a anterior, inclusive os registros já feitos e os arquivos associados.

A notificação fica na seção **Confirmações recentes** do próprio painel administrativo. Ela consulta as ciências persistidas sob o mesmo escopo do relatório. O fluxo usa o padrão de fato persistente das aprovações, sem compartilhar a fila de avisos comerciais ou enviar mensagens externas.

PDF, PPTX e XLSX usam armazenamento privado e a verificação do scanner existente. Os arquivos só saem pelas rotas autorizadas do módulo. Os locators nativos do Active Storage não liberam os arquivos do Manual. A planilha é usada somente na administração e a aplicação da importação recalcula os vínculos selecionados a partir do original protegido.

## Evolução em 16/12/2026

**Manuais e cultura** apresenta os documentos vigentes em um catálogo com busca, tipos, unidades, pendências e data de revisão. Cada versão guarda os próprios dados de identificação e pode ter conteúdo em texto simples, arquivos protegidos ou ambos. Planilhas XLSX também podem compor uma publicação e passam pela mesma verificação dos outros formatos.

O administrador pode salvar rascunho ou publicar diretamente. A publicação imediata cria a versão, aplica o público autorizado e registra os eventos na mesma transação. A vigência começa na publicação. Cada colaborador habilitado no público continua responsável por confirmar recebimento e leitura da versão. Registros anteriores permanecem no histórico.

No painel do JRC, o menu abre o catálogo da conta atual dentro da navegação existente. A tela Novo documento tem rota administrativa própria e exige o vínculo de administração do módulo. A empresa exibida no catálogo vem do vínculo autorizado da leitura. O prazo, quando informado, é contado da publicação e a ciência continua disponível após seu vencimento.

A criação e o envio de documentos acontecem em Novo documento. Arquivos e materiais mantém os rascunhos, o histórico e as ações administrativas sobre as versões existentes.

O botão Adicionar novo documento agora abre o formulário em um pop-up sobre o catálogo ou a administração, preservando a tela de origem. O endereço direto continua disponível para pessoas com permissão de publicação e abre o mesmo formulário.
