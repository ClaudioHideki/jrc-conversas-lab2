# Identidade de destinatário no Service Desk

- **Status** Proposta
- **Data** 2026-12-08

## Contexto

O fallback anterior procurava candidatos por telefone ou e-mail e exigia um único resultado antes de comparar os cadastros. Um número utilizado por filiais pode produzir vários candidatos legítimos. O Cadastro Mestre mantém sua consulta de candidatos e o registro original do solicitante.

## Decisão

A confirmação explícita é feita por um administrador nativo com acesso ao chamado, à caixa e às ações de edição e vínculo. O registro pertence ao chamado, à conta, à unidade e à caixa. O sistema grava os contextos de empresa e estabelecimento, o endereço normalizado, a impressão da rota, o responsável, a origem e a justificativa. A confirmação e a revogação originam eventos de auditoria no chamado. O índice parcial limita o chamado a uma confirmação ativa por caixa. As operações usam os locks existentes da unidade e do chamado.

WhatsApp exige uma conversa individual com evidência compatível com a integração. No Broker, o recibo deve pertencer ao vínculo atual e identificar uma única conversa. Na integração direta por caixa API, o conector precisa estar verificado e o contato ou a caixa deve registrar o JID individual correspondente. Cloud e Twilio usam o identificador esperado do ContactInbox. Para e-mail, o destinatário nativo precisa ter o endereço individual confirmado, com reaproveitamento da conversa existente quando possível.

## Consequências e validação

A política verifica o vínculo no envio e revalida a rota antes da entrega nativa ou por API. A confirmação se aplica a respostas manuais naquele chamado. O Service Desk exige confirmação para adicionar uma conversa de outro contato e mantém a visibilidade de vínculos anteriores conforme as permissões nativas. As notificações continuam sujeitas à própria política de identidade, preferências e endereço compartilhado. O portal continua vinculado ao solicitante original.

Os testes de requisição usam registros sintéticos com endereço compartilhado e validam os escopos de conta, empresa e caixa. Os testes de navegador exercitam confirmação e revogação em desktop e mobile.

[Comandos de operação e rollback](../jrc_consolidation/service-desk-reply-identity-runbook.md)
