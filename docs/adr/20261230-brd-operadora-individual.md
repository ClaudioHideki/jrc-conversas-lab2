# Autenticação individual do JRC Operadora

Proposta implementada em branch local sobre `13788935c`. Homologação integrada e externa pendente.

## Contexto

A [delegação por usuário](20261230-brd-operadora-delegacao.md) controlava o menu e as operações locais. A chamada administrativa ainda dependia de uma conta de serviço por instalação. Para uma unidade com administradores individuais, o usuário deve autenticar o próprio cadastro no bRd e reutilizar a sessão por um período curto.

## Configuração por unidade

A chave opcional `operator_identities` em `JRC_BRD_PUBLISH_SCOPE.units` associa cada ID JRC em texto ao ID administrativo numérico do bRd. Este recorte usa dados fictícios. Integre as chaves à regra da unidade já validada. Preserve o contrato da integração, as regras e os destinos do cliente.

```json
{
  "operators": [71, 72],
  "operator_ids": [71, 72],
  "operator_identities": {"71":121,"72":122},
  "operator_delegations": {"71":["A054"],"72":["A054"]},
  "read_operations": ["A054"],
  "targets": {"A054":[720]}
}
```

Sem a nova chave, a unidade continua no modo de serviço. A presença da chave exige vínculo único, listas e delegação explícita, inclusive para SuperAdmin. Uma configuração inválida, um vínculo ausente ou uma permissão revogada impedem o uso administrativo. As operações de cliente continuam com a autenticação e as regras de cliente. Incluir alguém em `operators` também pode dar acesso às operações de cliente liberadas na unidade.

## Fluxo e limites

1. O cartão recebe apenas o identificador e nome da unidade e o indicador de modo individual. O usuário informa a senha do bRd e o TOTP de seis dígitos no formulário da operadora. O JRC usa o e-mail do usuário autenticado e recusa o login de cliente.
2. O servidor valida as permissões, a origem HTTPS e a empresa do dashboard com a identidade de cliente. Há um intervalo mínimo de dez segundos entre tentativas por conta e usuário.
3. A API administrativa recebe a senha e o código em `POST /api/v1/auth/login`. Exigimos correspondência do ID e do e-mail do usuário, token válido no formato esperado e confirmação do segundo fator pelo próprio bRd. A leitura interna `GET /api/v1/auth/2fa/status` usa esse mesmo token. O resultado não é exposto como uma operação administrativa adicional.
4. O contrato administrativo disponível descreve TOTP e o endpoint de status. O exemplo de sucesso do status falta na documentação. O JRC aceita `enabled` booleano verdadeiro conforme o teste sintético anterior do cliente bRd. Retorno desconhecido ou fator inativo impede a abertura. A entrega por e-mail do painel web não consta do contrato de login da API.
5. Após nova autorização, apenas o token cifrado fica no Redis por até 300 segundos. A validade também é verificada pelo conteúdo cifrado. A referência aleatória mantida em memória pela tela é vinculada à conta, usuário, vínculo, cliente da sessão JRC, unidade, integração e escopo. Senha e TOTP saem do formulário após o envio e os parâmetros sensíveis são filtrados. Nenhum token bRd é enviado ao navegador.
6. Cada operação continua sujeita à verificação da unidade, da empresa e das permissões. A sessão não se renova automaticamente. Uma recusa da sessão pelo provedor invalida o acesso, sem repetição automática da operação. A desconexão elimina o vínculo temporário local. O endpoint de logout do bRd revogaria tokens de outros dispositivos e não é chamado. Se o navegador fechar abruptamente, a expiração no servidor continua válida.

## Validação e reversão

Testar em homologação isolada com uma conta descartável e 2FA ativo. Confirmar a rejeição do código incorreto, a estrutura de status, duas leituras da mesma empresa com um único login, a recusa após cinco minutos, a revogação e a troca de usuário e unidade. Verificar a ausência de senha, código e tokens em logs. Fazer a validação do contrato sem enviar respostas brutas, dados pessoais ou credenciais.

A alteração não exige migration. Após autorização de instalação, conferir o ENV em uso antes de aplicar a nova chave. Para reverter, restaurar o contrato anterior e a versão anterior em conjunto. Remover apenas a chave reativa o modo de serviço se houver uma identidade compartilhada configurada.

## Evidências locais

Há cobertura em `brd_operator_sessions_spec.rb`, `brd_operator_access_spec.rb` e `OperatorDesk.spec.js`. Os testes de requisição em `brd_operations_spec.rb` exigem a suíte Rails integrada. Os testes isolados de serviços, rotas e Vue não validam o contrato efetivo de uma central externa.

A execução local isolada aprovou 429 exemplos Ruby e 337 testes Vue em 28 arquivos. O teste HTTP com Action Pack 7.1.5.2 e serviço simulado verificou abertura, consulta, desconexão, rejeição de entrada inválida e filtragem de parâmetros. O ESLint não apontou ocorrências nos cinco arquivos avaliados. O RuboCop repetiu as cinco ocorrências de tamanho de bloco do arquivo original de rotas.
