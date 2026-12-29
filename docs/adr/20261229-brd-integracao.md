# Integração bRd no Control Desk

## Decisão e alcance

Base `8efbec465`. Incremento local em validação sintética. Os contratos OpenAPI 3.0.3 de cliente e administrador da bRd (versão 1.0.0) descrevem 129 e 124 operações. Há 17 pares com o mesmo método e caminho. O [catálogo](../../config/brd/operations.json) registra cada operação distinta uma vez. Os identificadores C e A seguem a ordem da auditoria do LAB2. A regra de uma operação compartilhada segue o caminho de cliente.

| Acesso | Leitura por formulário | Escrita com revisão | Fluxo próprio | Bloqueada | Total |
| --- | ---: | ---: | ---: | ---: | ---: |
| Cliente e compartilhadas | 67 | 42 | 18 | 2 | 129 |
| Exclusivas da operadora | 41 | 57 | 0 | 9 | 107 |
| Total | 108 | 99 | 18 | 11 | 236 |

Essas contagens medem caminhos do código. O teste de matriz garante o transporte com entrada sintética ou a recusa do transporte genérico. A existência de formulário não garante que a central aceite a solicitação, retorne os campos esperados ou autorize o usuário. As telas existentes continuam responsáveis por importar, vincular e publicar os recursos nativos.

## Cinco etapas

1. **P0 · Preservação e identidade.** A edição de um ramal podia omitir campos que não apareciam no formulário. `BrdExtensionGuard` conserva os campos reconhecidos e valida o desvio lido antes de enviar. Sem informação confiável sobre o desvio, bloqueia a edição. A ordem dos membros da fila é preservada e uma atualização ambígua é recusada. `ScopeMapping` confere a empresa e a associação reversível do número técnico. Os testes de regressão incluem `brd_extension_guard_spec.rb`, `brd_forwarding_spec.rb` e `brd_retention_spec.rb`.
2. **P1 · Atendimento.** O destino T pode usar o catálogo de horários de roteamento. O destino P usa grupos personalizados. O código consulta o identificador e o nome antes da publicação. Uma edição de expediente continua usando a entrada local, mesmo quando o ID coincide com um horário de roteamento. O painel permite revisar Web e WebRTC. A atualização de uma música de espera conserva a categoria informada pela central. O monitor diferencia chamadas em espera, participantes e agentes distintos quando a resposta os informa. Uma coleta pode ser servida do cache por dez segundos.
3. **P2 · Gestão.** Pesquisa, paginação e exportação dos campos permitidos, relatórios por fila, número e chamadas, reprodução WAV e MP3, pesquisas, PINs, bloqueios e síntese. A síntese usa uma referência assinada por dez minutos para registrar o arquivo, sem seguir o endereço devolvido pelo fornecedor. A criação em lote exige tronco permitido, verifica conflitos com a faixa inteira e relê os ramais. Resultado parcial ou duplicado fica incerto. A existência de todos os números, sozinha, não comprova todos os atributos.
4. **P3 · Opcionais.** SMS, ajuda, chave pública, vínculos com Pipedrive e consultas de integração usam operações específicas. C011 aceita o desafio de segundo fator e valida o dashboard antes de guardar a sessão protegida. C012 encerra todas as sessões de API do usuário da integração. C082 exige o próprio dispositivo, domínio, registro importado, número técnico e vínculo único. Reconfere o vínculo antes de atualizar a credencial protegida. A senha não é devolvida ao navegador nem distribuída por mensagem. Outros aparelhos podem perder a conexão.
5. **ADM · Operadora.** Área separada dentro de PABX JRC para operações administrativas, com identidade HTTPS própria, seleção explícita de usuários, operações e alvos. A005 confirma uma inscrição de segundo fator já iniciada. A008 permite apenas ativar a política. Operações globais podem afetar mais de um cliente. O isolamento aqui é por cliente HTTP, credencial e autorização dentro da aplicação Rails. Não há um serviço administrativo implantado à parte.

## Como testar sem atingir uma central

Usar um ambiente descartável, conta sintética, duas unidades e API simulada. O [spec de requisição](../../spec/requests/api/v1/accounts/jrc_contact_center/brd_operations_spec.rb) mostra a montagem de uma regra de teste. Para uma simulação de leitura, manter a estrutura da regra já existente em `JRC_BRD_PUBLISH_SCOPE` e incluir o recurso `operations` na unidade de teste. A origem HTTPS, `account_id`, `integration_id`, `accountcode` e o escopo da unidade precisam coincidir com a integração. `JRC_BRD_READ_ACCOUNT_ID` deve apontar para a mesma conta.

Fragmento ilustrativo de uma unidade sintética, sem permissões de escrita

```json
{
  "issuer_company_id": null,
  "business_unit_id": null,
  "resources": ["operations"],
  "operators": [71],
  "read_operations": ["C013", "C109"],
  "write_operations": [],
  "targets": {}
}
```

Em **Control Desk → PABX JRC → Mais operações do PABX**, escolher a unidade, o recurso e a operação. Os seis cartões de catálogo filtram as operações do cliente pela área. O simples acesso à seção consulta o escopo. A leitura da central é acionada pelo formulário. A consulta automática dos cartões existentes continua independente. Uma consulta ou uma prévia não cria usuários, agentes, credenciais ou vínculos.

- O usuário precisa ter acesso completo à conta, administração e configuração. As consultas de catálogo e os relatórios podem abranger a conta inteira. Uma unidade não equivale a um tenant bRd. Uma escrita também exige permissão de publicação e autorização por módulo.
- `operators` e `operator_ids` usam IDs de usuários do JRC. Para um caminho parametrizado, `targets` usa o ID da operação como chave e a lista de identificadores autorizados na central como valor. Para mais de um parâmetro administrativo, `pairs` limita combinações na ordem do caminho, separadas por barra. `references` restringe campos de destino, permissões e referências de infraestrutura. `queues`, `trunks` e `audio_categories` são listas de IDs. `times` e `custom_groups` são listas com `id` numérico e `name`. `forward_numbers` lista destinos externos permitidos. `self_service_sip_domain` delimita a rotação individual.
- C108, C110, C111, C114 e C115 usam o ID local da chamada autorizada. C105 e C106 exigem também `recording_export_operators`. O lote cobre a conta inteira, no máximo 90 dias inclusive. A solicitação de processamento e a consulta da lista não disponibilizam um arquivo ZIP no JRC.
- Administração exige `SuperAdmin`, inclusão nas duas listas de usuários, conta de serviço distinta e configuração de `JRC_BRD_OPERATOR_URL`, `JRC_BRD_OPERATOR_ID`, `JRC_BRD_OPERATOR_EMAIL` e `JRC_BRD_OPERATOR_PASSWORD`. A origem deve ser a mesma da integração. O cliente administrativo verifica o ID e o e-mail retornados e não compartilha seu token com o cliente comum. Manter as operações globais desabilitadas durante a avaliação de uma conta de atendimento.

## Revisão, conferência e interrupção

A revisão dura cinco minutos e vincula campos, operador, conta, origem, unidade, regra e recibo anterior. Quando há leitura prévia compatível, inclui também o estado observado. O envio usa reserva no histórico existente. A operação só é confirmada quando uma leitura oferece evidência compatível. Uma resposta recebida pode permanecer aceita, sem confirmação. Perda de resposta ou falha de conferência pode deixar o destino bloqueado. Não repetir o envio para tentar resolver esse estado.

Em **Meus envios recentes desta operação**, o operador pode consultar recibos entre seus dez últimos envios da unidade. **Conferir sem reenviar** usa somente leitura remota para C023, C046 e C084 sem troca de senha. Exige o último recibo do destino e verifica novamente as permissões. O banco armazena a impressão autenticada do resultado esperado e o ID nesses casos. Outras operações mantêm apenas o identificador da operação no plano novo. Os registros nativos de publicação seguem o fluxo anterior. Uma conferência posterior atesta o estado observado, sem atribuir autoria de mudanças concorrentes.

A exclusão verifica vínculos locais conhecidos de fila, saudação, URA, número e horários. A central pode ter dependências que a API não expõe. Para interromper a disponibilização do recurso, retirar `operations` das unidades simuladas e preservar os demais recursos. Não há nova migration. Remover permissões não reverte comandos já aceitos. Este incremento não aplicou comandos na central.

## Limites e próximos aceites

- **11 operações bloqueadas** no transporte genérico. C056 depende de retorno OAuth que vincule a instalação do Pipedrive à sessão correta. C085, A006, A016, A108 e A117 desativam segundo fator. A004 gera nova chave e códigos de recuperação. A034 e A035 geram tokens. A069 e A070 precisam manter uma sessão HTTP de representação e devolver a identidade original. Não há tela para trocar esses segredos, assumir identidades ou remover proteções.
- Caixa postal com senha e telefonia internacional continuam fora da edição de ramal. Um desvio de caixa postal que não pode ser preservado bloqueia a alteração. As respostas não documentadas, arquivos em outros formatos e campos não permitidos precisam de amostras sanitizadas. A projeção pode omitir dados. As integrações de terceiros exigem permissões próprias.
- Foram executados 318 exemplos Ruby em um ambiente de serviços com modelos e credenciais sintéticos, inclusive as 236 verificações da matriz. Foram executados 222 testes Vue com dependências isoladas e um fluxo do componente no Chrome sem rede. Nenhuma falha na rodada final. Os testes de serviço simulam persistência, usuários e escopos. Não substituem o Rails com PostgreSQL e Redis.
- Ainda executar o spec de requisição com as dependências do LAB2, testes integrados de publicação e concorrência, lint, navegação autenticada da aplicação completa e simulação do percurso DID → horário → URA → fila → agente. Validar respostas e permissões externas somente em homologação autorizada. Sem CI remota, imagem, implantação ou aceite de telefonia nesta etapa.
