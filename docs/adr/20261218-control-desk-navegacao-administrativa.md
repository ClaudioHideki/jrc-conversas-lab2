# Navegação dos administradores no Control Desk

Decisão de 18/12/2026. Na conta 1, o papel de administrador ativo permite abrir as 15 seções do catálogo existente. A habilitação da conta e do módulo, a validade do vínculo e os bloqueios explícitos de acesso continuam obrigatórios.

O servidor avalia essa regra a cada consulta. Sem acesso operacional, entrega somente as chaves das seções e capacidades vazias. O marcador de rota é derivado do vínculo e fica fora do catálogo de permissões delegáveis. A interface usa as chaves para abrir o resumo de cada seção. Somente os cartões autorizados na resposta normal carregam dados, controles e editores. O acesso direto a recursos segue as políticas anteriores.

Nenhuma concessão é persistida. A mudança de papel ou de conta invalida o contexto. A reversão usa a imagem anterior sem migrações. Cobertura em ControlDeskPage.spec.js, layout.spec.js e navigationPermissions.spec.js.
