# Revisão local de configurações antes da Central de Aprovações

## Requisitos e limites

D1-P0176-C01 e D2-P0313-C03 dos dois Word complementares exigem objeto, comparação antes/depois, justificativa, impacto e referências de auditoria. O incremento utiliza os modelos de unidade/fila, a auditoria sanitizada e a origem de aprovação já existentes. Não cria um segundo cadastro, uma nova alçada ou concessões automáticas.

## Implementação candidata

- A seleção de uma solicitação exibe a comparação vinculada ao digest e ao evento do snapshot. Revalida a API nativa e descarta conteúdo após mudança de conta, perfil ou origem.
- Antes de uma nova solicitação, o autor consulta a configuração atual, revisa a comparação e os contadores de referências locais, informa justificativa e confirma expressamente. O salvamento registra um evento na auditoria existente, sem alterar a configuração nem criar a aprovação automaticamente.
- O contexto assinado por hash inclui fonte, auditoria, vínculos locais e autoridade atual. A mesma chave e conteúdo geram um único recibo; alterações de conteúdo ou contexto exigem nova revisão. A escrita usa os locks nativos de autoridade e revalida permissões após eventual espera PostgreSQL.
- A Central mantém os snapshots e as solicitações anteriores. A exigência nova é prospectiva. Evidências de novas solicitações são revalidadas no voto, inclusive cobertura e permissões atuais do autor.
- O impacto informa somente referências locais configuradas. Não equivale a agentes ativos, publicação, comandos ou estado aplicado do PABX. Nenhum projeto privado é consultado ou exposto.
- O seletor nativo retira seleção e resultados antigos ao mudar página/conta/origem/autoridade, não submete o formulário ao paginar e rejeita respostas fora de contexto.

## Validação pendente

Regressões candidatas de API, privacidade, compatibilidade histórica, nonce, concorrência PostgreSQL e componentes Vue estão incluídas. Este checkpoint preserva trabalho em andamento; não constitui aprovação de lint, execução nativa, homologação Chrome, conclusão de grupo ou dos 554 requisitos. A próxima validação deve usar o SHA exato em runner privado isolado e manter os critérios existentes. Não há migration, publicação externa, alteração da main ou do checkout local.

## Primeiro resultado dirigido — 15/12/2026 UTC

A QA privada 49430266985, artefato 16828577790, digest SHA-256 af1f1425f689cad727b0bcaf8e09d1b851ca407b9cf60e566dcbdd47df498fb4, executou 160 exemplos Rails e 258 Vue. Não há aceite agregado: duas expectativas Rails e uma fixture Vue falharam, além do lint. As três provas PostgreSQL concorrentes passaram. A retirada de um vínculo configurado altera a dependência selada e é bloqueada como CONTEXT_STALE antes da elegibilidade do delegado; o cenário passa a exigir esse erro específico, preservando ausência de votos, estado pendente e rejeição por autorização quando as dependências não mudam. A fixture Vue recebe o store do autor e prova autorizada sintéticos, sem substituir o componente nem eliminar asserções. A próxima QA deve validar o código corrigido e manter os testes Chrome bloqueados até o lint e os testes nativos/Vue passarem.
