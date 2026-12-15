# Políticas de gravação: critérios e prioridade

Decisão aprovada pelo usuário em 15/12/2026: menor número de prioridade vence; empates bloqueados. Entre categorias preenchidas usa-se E; dentro de cada categoria usa-se OU. Categorias vazias não restringem. A unidade é obrigatória e a abrangência total exige confirmação explícita.

A candidata estende o mesmo armazenamento nativo por unidade com schema 3, sem migration, concessão de permissões ou comandos ao PABX. Os formatos históricos 1 e 2 continuam legíveis e graváveis enquanto a unidade não adotar explicitamente o novo conjunto. O novo conjunto exige revisão contextual e revisão nativa esperada; não é convertido silenciosamente para o legado.

Filas e equipes usam cadastros, vínculos atuais e cobertura corporativa nativos. Equipes diferentes podem compartilhar a mesma fila: os empates são validados contra esses contextos reais, não apenas por interseção de IDs de equipes. A prioridade não combina os efeitos de duas políticas. O modelo verifica integridade das referências; o controlador verifica adicionalmente o ator, suas permissões atuais e o contexto revisado sob a transação nativa.

URA, ramais e tipos de chamada dependem dos catálogos externos autorizados por unidade. Referências opacas não são inventadas nem derivadas de rascunhos locais. A API recusa esses critérios até existir contrato verificável. A prévia por fila avalia somente intenção local e sempre responde applied=false e provider_state=not_verified.

Testes preparados: parser, combinação, precedência, conflitos, compatibilidade, privacidade da auditoria, APIs autenticadas, revogação e três disputas PostgreSQL reais. Ainda não executados nesta candidata. Interface operacional e homologação Chrome permanecem pendentes. Não há aceite integral da figura ou Parte 1, publicação de imagem ou homologação externa.
