# Consulta administrativa do Control Desk

Decisão de 19/12/2026. Complementa a [navegação administrativa](20261218-control-desk-navegacao-administrativa.md). Na versão 5dea05d1 os administradores sem alçada individual conseguiam abrir os cartões, mas viam apenas uma descrição. A causa era a separação entre a lista de rotas e os recursos autorizados.

Para os administradores ativos da conta 1, inclusive novos vínculos, o servidor fornece consultas locais de leitura para os cartões sem editor autorizado. As recusas explícitas e a desativação do vínculo ou do módulo prevalecem. A consulta não cria concessões, não amplia a política operacional, não altera migrations e não executa comandos externos.

A matriz existente distingue os direitos do perfil, os direitos efetivos do usuário no Call Center e as origens por equipe. O diretório é da conta quando o escopo é geral. Na cobertura restrita, a consulta de permissões fica limitada ao próprio vínculo. Exibição e autorização de escrita continuam independentes. Para alterações, permanecem as alçadas, a revisão, os controles de concorrência e a auditoria originais.

Os números públicos dependem do contrato do provedor. A consulta local mostra filas para vínculo. A área de gravações apresenta a existência de políticas por unidade e exige permissões específicas para o histórico e as mídias. A Central de Aprovações exige o recurso ativo e escopo nativo. Nenhum destes acessos cria uma chave universal de liberação dos demais módulos.

Validação local isolada com dados sintéticos nos testes de ControlDeskPage, AdministrationSection e AuthorityAssignments e nas verificações da política Ruby. Pendem os testes Rails com PostgreSQL e Redis descartáveis, incluindo desk_read_spec.rb, e a validação integrada do navegador. Sem publicação ou implantação.
