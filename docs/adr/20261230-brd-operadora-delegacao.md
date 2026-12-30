# Delegação individual do JRC Operadora

Proposta implementada em ambiente local sobre `d1872d767`. Aguardando homologação integrada.

## Contexto

Na [primeira versão](20261229-brd-operadora.md), o cartão dependia do link de configuração global do PABX e o servidor exigia SuperAdmin para as operações. Um administrador da conta podia publicar alterações do cliente e ainda assim ficar sem acesso ao JRC Operadora. A delegação a seguir altera somente esse requisito de SuperAdmin para o módulo da operadora. O acesso às configurações globais permanece separado.

## Decisão

O servidor lê a chave `operator_delegations` de cada unidade no contrato `JRC_BRD_PUBLISH_SCOPE`. Cada chave é o ID de usuário do JRC em texto. O valor deve ser uma lista de códigos administrativos diretos do catálogo. Uma lista vazia, um curinga, códigos desconhecidos, bloqueados ou de cliente invalidam a delegação daquele usuário. Não há permissão automática por ID, papel ou parâmetro enviado pelo navegador.

O administrador precisa estar ativo, ter os acessos de administração e configuração do Contact Center, cobertura integral, módulos liberados e uma unidade ativa autorizada. O servidor valida conta, integração HTTPS, código da empresa na central e cobertura da unidade. As listas `operators` e `operator_ids` devem conter o ID numérico do usuário. O acesso anterior de SuperAdmin permanece sujeito ao contrato da unidade e dispensa a nova chave.

Os comandos disponíveis são a interseção da delegação e das listas `read_operations` e `write_operations` da unidade. Aplicam-se as verificações de alvos, referências, pares, leitura prévia e identidade de serviço. Alterações dependem ainda de autorização de publicação, da ação permitida, de revisão e de confirmação válida. A autorização é verificada novamente antes da reserva da escrita. O cartão pode indicar configuração pendente quando faltam credenciais de serviço.

## Como preparar o acesso

Exemplo para um usuário sintético de ID 4. Preserve uma cópia protegida do contrato vigente. Faça a composição das listas no servidor, preservando os demais usuários, códigos, alvos e unidades. Os passos abaixo pressupõem uma versão que inclua esta mudança.

1. Confira a conta, a unidade, a integração e o código da empresa autorizada. Preserve `JRC_BRD_READ_ACCOUNT_ID`. Em `units["1"]`, inclua `operations` em `resources` e o inteiro `4` em `operators` e `operator_ids`.
2. Para iniciar apenas com consulta de números virtuais, adicione a entrada `"4":["A054"]` dentro de `operator_delegations`. Inclua `A054` em `read_operations` e o código de empresa validado por `ScopeMapping` em `targets.A054`. Por exemplo, use `[8]` para a empresa 8. Esse alvo identifica a empresa, não um DID.
3. Somente para criação autorizada, acrescente `A055` à lista do usuário e a `write_operations`. A entrada individual fica `"4":["A054","A055"]`. Mantenha `numbers` em `resources` para a importação local após a confirmação. A edição e a exclusão exigem códigos e alvos separados. Antes de ampliar as listas compartilhadas, confira os direitos dos demais usuários, inclusive SuperAdmins.
4. Verifique no servidor a identidade de serviço da operadora. `JRC_BRD_OPERATOR_URL` deve corresponder à origem HTTPS da integração. `JRC_BRD_OPERATOR_ID` identifica a conta no provedor. `JRC_BRD_OPERATOR_EMAIL` deve ser diferente do login do cliente. Mantenha `JRC_BRD_OPERATOR_PASSWORD` no servidor. Nenhuma credencial deve ir na delegação.
5. Na homologação, entre em **Call Center → Configurações → JRC Operadora**. Confira o cartão, as unidades e os códigos esperados. Valide outro administrador sem delegação e a ausência do acesso às configurações globais. A exibição do cartão, por si só, não comprova autenticação externa.

Para revogar, remova a entrada do usuário em `operator_delegations` e reaplique a configuração aos processos que a consomem. Preserve os direitos do cliente em `operators`. Confira a ausência do cartão após atualizar a sessão e a recusa de confirmações antigas. A revogação não desfaz comandos já recebidos pela central.

## Evidência e limites

- `BrdOperatorGrant`, `BrdOperatorAccess`, `BrdSuite` e `Administration` controlam o cartão, as operações e os destinos. Não há migrations ou concessão persistida.
- Execução local com dados sintéticos e HTTP bloqueado por WebMock. Os 383 exemplos Ruby de serviços passaram em ambiente isolado com modelos simulados. A suíte Vue passou em 330 testes de 28 arquivos. ESLint passou no arquivo alterado. RuboCop apontou as quatro ocorrências de complexidade já existentes em `administration.rb`.
- O cenário delegado de criação executou apenas a leitura simulada da empresa para preparar a revisão. Os testes cobrem também revogação, usuário incorreto, troca de escopo e ausência de credenciais.
- Faltam os três novos exemplos HTTP de `spec/requests/api/v1/accounts/jrc_contact_center/brd_operations_spec.rb` em Rails completo e a homologação autenticada. Nenhuma alteração na central ou em produção.
