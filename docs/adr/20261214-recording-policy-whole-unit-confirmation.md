# Confirmação explícita de abrangência da gravação

Decisão do usuário em 14/12/2026: unidade obrigatória; E entre categorias preenchidas; OU entre valores da mesma categoria; categorias vazias não restringem; sem critérios adicionais, abrangência da unidade exige confirmação explícita do administrador.

Este incremento trata a confirmação no editor e na API nativos existentes. Preserva a leitura dos rascunhos de formato 1 e introduz o formato 2 com confirmação explícita para novas gravações de rascunho de unidade inteira. Os direitos nativos de configuração e os escopos continuam obrigatórios; a confirmação não concede acesso. A revisão da unidade permanece precondição de escrita e a auditoria nativa guarda o consentimento junto à configuração, com o aviso privado representado por hash.

A interface deve exigir nova revisão ao carregar, trocar o escopo ou terminar um salvamento. Não reusar consentimento persistido como confirmação de uma nova edição. O resumo mostra a unidade e as filas selecionadas; não afirmar que filtros de URA, ramal e equipe já foram implementados.

Persistir este rascunho não publica configuração no PABX, não inicia gravação e não aplica retenção ou exclusão. A ampliação dos demais critérios, a validação de dependências e a homologação de aplicação no fornecedor permanecem separadas. Testes e aceite desta candidata ainda pendentes.
