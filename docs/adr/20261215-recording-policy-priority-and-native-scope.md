# Políticas de gravação: critérios e prioridade

Decisão aprovada pelo usuário em 15/12/2026: menor número de prioridade vence; empates bloqueados. Entre categorias preenchidas usa-se E; dentro de cada categoria usa-se OU. Categorias vazias não restringem. A unidade é obrigatória e a abrangência total exige confirmação explícita.

A candidata estende o mesmo armazenamento nativo por unidade com schema 3, sem migration, concessão de permissões ou comandos ao PABX. Os formatos históricos 1 e 2 continuam legíveis e graváveis enquanto a unidade não adotar explicitamente o novo conjunto. O novo conjunto exige revisão contextual e revisão nativa esperada; não é convertido silenciosamente para o legado.

Filas e equipes usam cadastros, vínculos atuais e cobertura corporativa nativos. Equipes diferentes podem compartilhar a mesma fila: os empates são validados contra esses contextos reais, não apenas por interseção de IDs de equipes. A prioridade não combina os efeitos de duas políticas. O modelo verifica integridade das referências; o controlador verifica adicionalmente o ator, suas permissões atuais e o contexto revisado sob a transação nativa.

URA, ramais e tipos de chamada dependem dos catálogos externos autorizados por unidade. Referências opacas não são inventadas nem derivadas de rascunhos locais. A API recusa esses critérios até existir contrato verificável. A prévia por fila avalia somente intenção local e sempre responde applied=false e provider_state=not_verified.

Testes preparados: parser, combinação, precedência, conflitos, compatibilidade, privacidade da auditoria, APIs autenticadas, revogação e três disputas PostgreSQL reais. Ainda não executados nesta candidata. Interface operacional e homologação Chrome permanecem pendentes. Não há aceite integral da figura ou Parte 1, publicação de imagem ou homologação externa.

## Empresa cliente: decisão explícita e formato 4

Em 15/12/2026 o usuário confirmou que “Empresa” representa empresas clientes do Cadastro Mestre, e não a emissora da unidade. O formato 4 adiciona company_ids como sexta categoria; a escolha é explícita no editor. Formatos 1, 2 e 3 mantêm suas representações, snapshots e histórico. Uma unidade que adote o formato 4 não pode retornar a formatos anteriores pela API.

O catálogo usa ContactDirectory, DirectoryPolicy, DirectoryQuery e CorporateCoverage existentes, sem outro cadastro, nova permissão ou concessão automática. Emissoras internas e empresas de outra conta não são critérios válidos. A unidade permanece o limite obrigatório da política; a cobertura de empresas segue as regras nativas do Cadastro Mestre, sem presumir uma propriedade por unidade que esse cadastro não possui.

A prévia combina uma fila autorizada opcional com uma empresa cliente autorizada opcional, representando uma hipótese local explícita. Não infere empresa por telefone, emissora ou nome. Uma chamada tem no máximo uma empresa cliente no contexto. E entre categorias, OU entre empresas e prioridade numérica continuam inalterados. Empates entre empresas disjuntas não conflitam; interseções no mesmo contexto são bloqueadas.

O acesso ao documento já salvo também é revalidado antes de revisar ou substituir seu conteúdo. Revogação do Cadastro Mestre não permite apagar ou sobrescrever critérios antes protegidos. Revisão e gravação continuam vinculadas ao ator, à revisão da unidade e às referências atuais. A auditoria nativa preserva os IDs e hashes sem incluir o texto do aviso.

Evidência anterior preservada: produto 886dcc3c, CI privada 49547065904, 206 testes Rails aprovados e evidência Vue de 56 casos em fonte compatível. Essa evidência não aprova automaticamente o formato 4. A nova implementação, seus testes e a correção do rodapé avançado aguardam execução direcionada e Chrome desktop/celular nos dois temas. As categorias externas, aplicação no PABX, retenção efetiva e aceite integral permanecem separados.

A projeção nativa de auditoria também revalida o acesso ao Cadastro Mestre para critérios de empresa do formato 4. Listagem, detalhe e CSV omitem o documento protegido após revogação, mantendo metadados, digest e dados históricos imutáveis no banco. Isso não cria outra consulta de auditoria nem amplia seu SQL; a filtragem ocorre somente na projeção autorizada de cada página.
