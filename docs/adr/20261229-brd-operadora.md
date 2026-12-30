# JRC Operadora dentro do Control Desk

Base `dbc3a2b62`. Implementação local para homologação sintética.

## Acesso

Em **Call Center → Configurações → JRC Operadora**, a rota `control-desk/operator` usa a sessão atual. Há atalhos em Números e PABX JRC. O card depende de autorização explícita do servidor e fica fora da navegação de consulta ampliada. O cliente continua usando os cadastros e as operações compartilhadas nas telas existentes.

O servidor exige SuperAdmin do JRC, perfil administrador da conta, usuário ativo, acesso administrativo e de configuração, escopo abrangente e módulos liberados. Apenas um administrador elegível pode ver o diagnóstico de configuração. A seleção da unidade consulta o catálogo de permissões no próprio JRC. Ações administrativas usam uma sessão da operadora separada da sessão que valida o dashboard do cliente.

- Mantenha a integração HTTPS do cliente e o `JRC_BRD_READ_ACCOUNT_ID` correspondente à conta. A conta de serviço usa `JRC_BRD_OPERATOR_URL` na mesma origem, `JRC_BRD_OPERATOR_ID`, `JRC_BRD_OPERATOR_EMAIL` diferente do cliente e `JRC_BRD_OPERATOR_PASSWORD`. Configure os valores apenas no servidor. A configuração local não comprova autenticação no provedor.
- Preserve os campos existentes de `JRC_BRD_PUBLISH_SCOPE`. A unidade ativa precisa corresponder à empresa e à unidade de negócio. Inclua `operations` em `resources` e o ID numérico do responsável no JRC em `operators` e `operator_ids`. O ID da conta de serviço no provedor tem outra finalidade.
- Conceda somente as consultas em `read_operations` e as mudanças em `write_operations` aprovadas para a unidade. Defina os alvos em `targets`, referências e pares quando exigidos. A escrita exige publicação, autorização para a ação, revisão e confirmação. Não houve concessão de permissões neste trabalho.

O [catálogo](../../config/brd/operations.json) tem 107 operações exclusivas da operadora. As 41 consultas e 57 escritas com revisão são filtradas por permissão. Nove operações envolvendo segundo fator, tokens e representação continuam bloqueadas. As 17 compartilhadas seguem o fluxo do cliente. A busca permite filtrar por área, código, consulta e alteração. O histórico mostra os recibos recentes do próprio responsável na unidade. A troca de conta ou unidade descarta os dados em tela e invalida consultas antigas. Sair da tela após confirmar não cancela um envio já recebido pela central.

## Correções

**DIDs administrativos.** Na simulação, a edição e a remoção do DID `3911` da empresa `720` consultavam o cliente `3911`. A054 recebe o código da empresa validado por `ScopeMapping`. A056 e A057 localizam o DID dentro dessa lista. A leitura exige `A054` em `read_operations` e o código da empresa em `targets.A054`. A edição e a remoção também exigem os IDs individuais em `targets.A056` e `targets.A057`. Um DID importado ou em uso continua sujeito às proteções de remoção. Alterações no catálogo de atendimento continuam sujeitas à sincronização própria.

**Criação.** A055 cadastra um número já disponibilizado pela operadora. A contratação de uma linha é externa. O formulário fixa a empresa e o servidor valida o vínculo. A revisão verifica duplicidade. Após a confirmação, a releitura da operadora precisa identificar o novo cadastro pelo ID retornado, número e descrição. Somente com `numbers` no escopo ocorre a segunda leitura pelo cliente. O JRC confere o ID e o número, revalida a autorização sob bloqueio e usa a projeção permitida do catálogo no cadastro criptografado. Não substitui uma entrada existente em outra unidade. Se a criação for confirmada e a importação falhar, confira **Números** e importe o cadastro correspondente. Evite reenviar a criação. Um aceite sem evidência suficiente ou resultado incerto exige conferência.

**Contextos.** A documentação tem resumos divergentes. A048 a A051 seguem os métodos e caminhos de cadastro, atualização, ativação e inativação do contrato. Exigem consulta A047, alvos e referências aplicáveis, incluindo `references.context` para o contexto informado. A verificação compara a lista antes e depois da solicitação. Mantenha essas escritas fora das permissões reais até validar o comportamento com a operadora em ambiente próprio.

## Evidência e limites

- `brd_operator_probe_spec.rb` reproduz a distinção entre empresa e DID, páginas incompletas, escopo divergente, duplicidade, confirmação de criação, edição, remoção e estados dos contextos. `brd_operator_access_spec.rb` cobre as permissões, a revisão sem envio, conflitos locais e a perda da sessão do cliente após a confirmação.
- 335 exemplos Ruby passaram em Ruby 3.4.12 com serviços do produto, WebMock e dependências de aplicação e persistência simuladas. 329 testes Vue passaram em 28 arquivos com APIs simuladas. `OperatorDesk.spec.js` e `ControlDeskPage.spec.js` cobrem acesso, busca, revisão, cancelamento, autorização revogada e respostas atrasadas.
- Chrome sem rede em larguras de 1190 e 390 pixels com componentes Vue reais, moldura de teste, mensagens em português e API sintética. Busca, revisão e confirmação simuladas passaram.
- Nos arquivos alterados, a comparação com a base encontrou as mesmas quatro ocorrências de complexidade do RuboCop e os mesmos 50 avisos de ESLint. Sem novas ocorrências.
- Pendentes a CI completa com Rails, PostgreSQL, Redis e autenticação integrada, seguida da homologação em central de testes com autorização. Não houve alteração de infraestrutura, implantação, publicação de imagem ou operação na central real.
