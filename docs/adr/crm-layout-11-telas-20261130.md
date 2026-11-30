# CRM somente layout — 11 telas

Base `eef23c3f86e81a10aebba6fd2121adb3e62d46ec`, publicada no GHCR pelo [build 46208107059](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/46208107059). Digest `sha256:cda8c14210a8b37687980447caf6ec1955a17dede99414869fbd52ce2c7341fc`. A revisão implantada não foi identificada. As 11 imagens do ZIP de layout foram usadas como referência de composição, sem importar exemplos.

| Tela | Controles e fonte nativos | Diferenças da referência |
| --- | --- | --- |
| Visão da organização | Resumo baseado no snapshot retornado por `GET crm/organization_structure`, navegação entre seções, edição de organização e visibilidade via `PATCH .../settings`. | Totais representam os registros retornados, não indicadores globais presumidos. |
| Empresas | Pesquisa e filtro local sobre o snapshot, painel de detalhe, edição e cadastro via `.../companies`, revisão do Cadastro Mestre e integração com o cadastro fiscal existente. | Sem métricas ou dados fiscais que o snapshot não oferece. |
| Unidades de negócio | Pesquisa, empresa, status, edição/cadastro, desativação e vínculo com a unidade Service Desk usando `.../business_units`. | Sem responsável da unidade no contrato. |
| Equipes e membros | Lista, contagens, pesquisa, criação de equipe pelo recurso `teams` e edição de integrantes por `teams/:id/team_members`. | A alteração de membros é imediata. A API não fornece responsável/status da equipe nem função/status individual dentro dela. |
| Abrangência de atuação | Seleção de equipe ou pessoa, tipo de escopo e criação/edição/remoção via `.../team_scopes` e `.../user_scopes`. | Cada vínculo persiste uma empresa/unidade, conforme o tipo. Sem edição em lote. A autorização de escopo continua no servidor. |
| Pipelines e etapas | Seleção, CRUD nativo, posição, ativo, probabilidade, resultados e ordenação por `POST crm/stages/reorder`. | Sem duplicação nativa de pipeline, prazos, exigências por etapa ou responsável do pipeline. |
| Campos adicionais | Acesso às definições nativas de conversa e contato via `attributes_list`, para administradores com o recurso habilitado. Os formulários nativos mantêm as ações, tipos e opções existentes. | O controller CRM de definições não está montado como rota na base. Sem cadastro novo para lead/negócio/produto, condições ou mapeamento de conversão. |
| Origens dos leads | Pesquisa e contagem dos valores existentes em `source` de `GET crm/leads`, filtrado pelo escopo do backend. | Sem cadastro separado, canal, status ou roteamento inicial de origem. Os valores são mantidos como registrados. |
| Motivos de perda | Busca, detalhe no formulário de edição, criação, atualização e exclusão nativas via `crm/lost_reasons`; o servidor recusa apagar motivos em uso. | O endpoint aceita somente o nome. Sem inativação, restrição por pipeline ou formulário de justificativa configurável. |
| Regras de aprovação | Acesso à Central de Aprovações quando disponível na conta. A Central aplica permissões e mantém as operações de editar, validar, publicar, histórico e delegações. | O editor continua na Central nativa. Nenhuma regra é editada ou publicada pela tela CRM. |
| Preferências gerais | Nome, idioma e fuso vindos da conta e acesso administrativo à tela geral. | Sem preferências persistentes de CRM para moeda, grade, inatividade, nomenclatura ou validade de propostas. |

A candidata altera componentes Vue, traduções e o cliente de etapas para chamar uma rota existente. Banco, backend e catálogo permanecem na revisão base. O checkpoint funcional está na branch separada `codex/crm-recuperacao-20261130`, commit `22c4203c3357f49cf93e5f62de464f77cb4da118`, com evidência independente em `refs/notes/crm-recuperacao`.

## Validação local

- 605 testes Vitest aprovados em 76 arquivos de CRM, Aprovações, API de frontend e Configurações de campos.
- ESLint dos arquivos de interface alterados com zero erros e 47 avisos.
- Chrome local com transporte sintético: 44 verificações nas onze telas em 1440 e 393 px, claro e escuro. Pesquisa, ordenação, edição e cancelamento de motivo, navegação para cadastros, estado vazio, falha, troca de conta e bloqueio visual de perfil foram conferidos. A comparação foi feita com as imagens do ZIP.
- Rails com o schema da base em PostgreSQL descartável: 24 exemplos de Cadastro Mestre, escopo e atributos. Mais três testes de persistência na API nativa confirmaram edição e recarga do motivo, reordenação de etapas e rejeição para agente.
- A homologação ponta a ponta no aplicativo autenticado, CI remoto, imagem Docker e implantação ficam pendentes.
