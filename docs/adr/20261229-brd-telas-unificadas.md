# Cadastro unificado por recurso do PABX no Control Desk

Proposta implementada localmente em 29/12/2026 sobre `6e122657c`.

## Problema observado

Ao abrir Ramais, a mesma tela mostrava os ramais da central e os acessos SIP do JRC. Os totais podiam divergir porque as listas representam cadastros diferentes. Números e URAs também exibiam a consulta e a cópia local simultaneamente. Em Filas, vincular um cadastro não abria a edição na central.

## Decisão

As quatro telas apresentam a consulta do PABX como lista principal para os perfis autorizados. As operações avançadas continuam disponíveis em PABX JRC. A tela local continua acessível por botão. Nenhuma leitura dispara uma escrita.

- **Números** mostra o DID que a API autoriza exibir, o destino por extenso e a observação quando confirmada no vínculo. Adicionar importa números novos da central para a unidade. A contratação do número permanece com a operadora.
- **Ramais** usa o número interno e a identificação do catálogo. Tronco autorizado e gravação vêm das opções da mesma unidade, para uma correspondência única e em dia. Os acessos SIP ficam separados.
- **Filas e Equipes** mantém a importação em lote. Se o perfil puder monitorar, a lista confronta o ID, o número e o nome técnico com o monitor. A estratégia e a quantidade de ramais servem para consulta. Os participantes do monitor não identificam automaticamente as opções autorizadas para a publicação. Ao editar, confira a lista final e a ordem dos participantes. O servidor conserva as validações de integridade. Uma nova fila exige uma fila de voz local sem vínculo. É possível cadastrá-la e voltar ao fluxo de revisão.
- **URAs** exibe saudação, repetições, DDR e teclas. A edição usa o formulário e o mapa de destinos já existentes.

Quando o registro é novo ou diverge da cópia local, o operador deve confirmar a importação ou o vínculo. O editor só abre depois de validar a resposta e consultar novamente o catálogo. Um vínculo ambíguo, uma resposta de outra conta ou uma mudança de unidade bloqueiam o reaproveitamento da seleção. A publicação continua sujeita às permissões, à revisão assinada e à confirmação explícita. O traço na tabela indica informação não confirmada.

## Verificação

1. Simular registros novos, em dia e divergentes. Abrir cada cartão e conferir a lista única, o filtro, as ações por perfil e a alternância com os cadastros do JRC.
2. Confirmar a importação de um registro e devolver um recibo de outra unidade ou uma nova divergência. Conferir que o editor permanece fechado e que não ocorre envio.
3. Testar o vínculo de fila, a criação local e a edição do registro correspondente. Verificar que um monitor indisponível ou divergente não substitui a resposta do catálogo.
4. Preparar uma revisão e conferir que a ação de publicação exige consentimento separado.

Regressão sintética local com Vitest em 27 arquivos de teste, incluindo `AdministrationSection.spec.js` e `PabxRoutingDesk.spec.js`. Passaram 323 exemplos. A configuração isolada substitui módulos externos ao fluxo. O ESLint nos componentes e testes alterados registrou zero erros e 156 avisos, ante 157 avisos na base. Nenhum aviso novo por arquivo, regra e mensagem.

O Chrome exibiu lista, vínculo, inclusão e edição dos quatro recursos em 1120 e 390 px. Foram geradas 32 capturas locais dos componentes com dados sintéticos e rede bloqueada. Ficam pendentes a CI integral e a homologação da aplicação autenticada. Não houve publicação, implantação, alteração de banco ou operação na central real.
