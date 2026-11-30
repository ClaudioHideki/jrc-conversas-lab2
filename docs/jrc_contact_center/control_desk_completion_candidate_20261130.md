# Control Desk — continuação da Parte 1 em 30/11/2026

## Resultado desta candidata

O pacote recebido foi recuperado no repositório real, preservando os seis commits anteriores. Esta continuação implementa vínculos explícitos entre equipes e filas, composição do popup da equipe, matriz dos direitos nativos por ação, compartilhamento interno auditado de gravações, histórico consolidado de eventos e suporte a transcrição sincronizada quando a fonte fornece marcações de tempo reais.

O resultado é uma **candidata de implementação**, acompanhada de testes locais e de evidências reproduzíveis. A Parte 1 inteira ainda não tem aceite: execução nativa, integrações externas e implantação são etapas distintas.

## Fontes e continuidade

| Fonte | Identidade verificada |
| --- | --- |
| Especificação DEV com imagens, Parte 1 | SHA-256 `5db370d9b7598a720d32f7f60eba4e22b4b61878327bd4459176ff729fe7a2c8` |
| Detalhamento funcional das 23 imagens, Parte 1 | SHA-256 `8f9300cf1940012f71be1a97903a192f7b5a18667e6da6664b9f972866e7e88b` |
| Base remota recuperada | `c64edc26da5002a6f9afb7152fcbc33653e45050` |
| Último commit do pacote recebido | `56ec632392749afb6602d0e522b5451a4e149476` |
| Trabalho isolado | branch `codex/control-desk-completion-20261130` |

O bundle recebido e os patches anteriores são representações alternativas dos mesmos commits. Não devem ser aplicados cumulativamente. A Parte 2 não foi incorporada por inferência.

## O que muda no uso

### Equipe, filas e permissões

O gestor pode editar a equipe em um popup com os grupos de controles pedidos, conservando os formulários e salvamentos nativos. A relação da equipe com suas filas passa a ter registro explícito, com pesquisa/paginação e edição protegida por revisão. Um vínculo administrativo não inscreve agentes na distribuição nem concede permissões de telefonia.

A revisão considera também o catálogo autorizado usado para selecionar novas filas. Alterações de contexto durante a edição precisam ser relidas antes da confirmação. Conta, cobertura corporativa e estado atual são verificados no servidor.

As permissões aparecem em uma matriz por módulo e ação. Cada direito nativo permanece único. Permissões agregadas não são fragmentadas em capacidades que o backend não oferece. Os rascunhos, revisões e direitos de outros módulos continuam preservados.

### Compartilhamento interno da gravação

O botão Compartilhar prepara um link para a gravação na área autenticada. Essa ação tem direito próprio, separado de consultar, ouvir e baixar, e registra auditoria. A repetição da mesma solicitação reutiliza seu recibo; usar o identificador da solicitação para outra gravação ou chamada retorna conflito.

O link mantém a identidade da gravação e da chamada. Quem o recebe abre a tela com as permissões da própria conta, inclusive quando a gravação está fora da página atual da consulta. O link não concede acesso à mídia nem altera permissões. A tela permite copiar o endereço ou selecioná-lo manualmente e informa o resultado observado.

A nova migration amplia a lista de direitos admitidos preservando concessões e negações existentes. Nenhum usuário recebe automaticamente a nova permissão. O código não envia o endereço a terceiros.

### Ações e histórico da gravação

A aba de ações ganha uma linha cronológica de leitura com seis fontes nativas: análise disponível, revisões humanas, tarefas, chamados, Relacionamento e tentativas de automação. Os links levam aos destinos existentes, sujeitos às suas próprias permissões.

A tela mostra responsável, prazo e situação atuais quando esses dados estão autorizados. Cada fonte mantém paginação e tratamento de falhas independentes. Falha de uma fonte não transforma o restante em um histórico completo, e a consulta não executa ações nem cria registros de negócio paralelos.

### Transcrição sincronizada

As novas transcrições feitas com um modelo configurado que forneça tempos podem conservar seus segmentos. O usuário carrega a gravação, seleciona um trecho e posiciona o player no tempo fornecido pela fonte. A posição real do áudio destaca o trecho correspondente.

O salto só é habilitado quando os bytes do áudio correspondem à transcrição. Ele não começa a reprodução automaticamente. A autorização e a auditoria do player continuam obrigatórias.

O texto original completo permanece disponível, inclusive quando a fonte apresenta rótulos de falante no texto global. Busca por trecho, estados de carregamento, falta de áudio, divergência de áudio e negação de acesso permanecem explícitos. Análises antigas sem segmentos continuam legíveis. A configuração de modelo da conta não é alterada.

O envelope completo respeita o limite do leitor. Segmentos que fariam a análise ultrapassar esse limite são omitidos integralmente com indicação do motivo; o texto e a análise não são truncados.

## Validação e interpretação das evidências

O recibo JSON vinculado abaixo registra os resultados, contagens, arquivos e hashes desta candidata. Relatórios repetidos de testes direcionados e de regressão não devem ser somados como se fossem casos distintos.

| Verificação local | Resultado observado |
| --- | --- |
| Regressão ampla Vue | **2.690 testes em 208 arquivos**, zero falhas e zero pendências. Os 6.574 arquivos de frontend e configuração registrados não mudaram durante a execução. |
| Dois alvos antigos fora do comando amplo | **38 testes em 2 arquivos**, todos aprovados. Com os resultados da ampla, conferem o inventário existente de 518 testes de gravações em 34 arquivos. |
| Novo grupo dirigido de componentes | **94 testes em 8 arquivos**, aprovados; sobrepostos à ampla. |
| Navegador suplementar | **381 verificações aprovadas** em quatro relatórios, com desktop/celular e temas claro/escuro. APIs e áudio são sintéticos; DOM, elemento de áudio e área de transferência isolada são reais. |
| ESLint dos arquivos alterados | **40 arquivos, zero erros e zero avisos novos**. Os 35 avisos existentes foram comparados com a base. |
| Admissão estática de migrations | **964 testes aprovados**; os 362 timestamps existentes não colidem. Essa verificação não executa SQL. |
| Validador do workflow | **20 testes aprovados** e **76 blocos Python compilados**. Compilar os blocos não executa seus comandos Rails. |
| Sintaxe Ruby | **44 arquivos, zero erros e zero avisos** pelo Prism 2.1.0, gramática Ruby 3.4.0. |
| Proteção da continuidade | Os **63 caminhos reservados** continuam iguais à origem: 24 arquivos existentes preservados e 39 caminhos cujos arquivos continuam ausentes. |

Depois da regressão ampla, a revisão encontrou somente um rótulo ausente na apresentação da auditoria. Foram acrescentadas três linhas usando a tradução já existente da permissão de compartilhamento. Os nove testes existentes desse componente passaram novamente, e seu lint e a compilação de fonte foram verificados. O recibo distingue esse ajuste de apresentação do snapshot da ampla; esses nove testes não são somados novamente.

Os testes Vue executam os componentes e contratos com fontes sintéticas. A inspeção em Chromium usa componentes e tema reais, com APIs e áudio sintéticos identificados. Essa inspeção ajuda a encontrar falhas visuais e de interação; não comprova a execução Rails/PostgreSQL nem o contrato de um fornecedor.

O runtime disponível não contém o conjunto Ruby/Bundler/PostgreSQL/Redis necessário para os testes nativos. Os novos casos Rails foram preparados e seus arquivos passaram pela análise sintática Prism para Ruby 3.4. Análise sintática não executa modelos, políticas, SQL, migrations ou RuboCop.

O novo grupo de backend reúne 88 exemplos em 11 arquivos. Sua execução e os probes de schema fresco/recarregado permanecem pendentes. As duas novas migrations ainda não foram aplicadas a um banco.

Os gates anteriores de CI permanecem obrigatórios. A atualização do workflow inclui os casos novos e ajusta contagens somente à composição real dos testes. Os caminhos protegidos da continuidade de notificações são comparados com o pacote de origem antes de empacotar.

## O que ainda impede declarar “tudo concluído”

| Pendência | O que falta para fechá-la |
| --- | --- |
| Validação nativa desta versão | Executar CI no SHA final, com Rails, PostgreSQL, Redis, lint Ruby, migrations e os casos Chrome do ambiente nativo. |
| Código anterior de notificações | Recuperar os arquivos originais ainda ausentes. A lista de 63 caminhos e hashes foi localizada, mas não contém os bytes das alterações. |
| Granularidade literal de todos os módulos | A matriz expõe os direitos nativos existentes. Módulos com direitos agregados de administrar/configurar ainda precisam de políticas próprias para separar cada ação; um checkbox sem política não fecha esse requisito. |
| Participação individual na fila | O vínculo equipe–fila é explícito; Participa/Supervisiona continua no editor nativo individual. O vínculo coletivo não inscreve todos os membros da equipe nem satisfaz sozinho o requisito composto. |
| Operações do PABX | Validar capacidades, respostas/ACK, aplicação, sincronização e reversão com o fornecedor e o ambiente autorizados. Rascunho local não é roteamento aplicado. |
| Voz Nico e armazenamento | Confirmar serviço habilitado, contrato/provedor, vozes, uso real, cota e política de retenção aplicada. A dependência condicional do Word permanece explícita. |
| Sentimento ao longo do áudio | Obter uma fonte que associe sentimento a tempos reais. O suporte novo sincroniza segmentos de fala; não inventa uma curva temporal de sentimento. |
| Publicação e implantação | A revisão automática registrada no pacote anterior exigiu autorização específica para publicar código no repositório público `ClaudioHideki/jrc-conversas-lab2`. A candidata está preparada para essa revisão. Push/CI, imagem, migração aplicada, implantação e verificação operacional continuam exigindo evidências próprias. |

A matriz conserva os estados históricos de aceite. Suas 554 identidades textuais incluem requisitos gerais, referências repetidas e dependências; esse total não é uma contagem de funcionalidades faltantes nem um percentual de desenvolvimento.

## Como continuar sem perder trabalho

Usar o bundle ou os patches da entrega, verificando a base indicada no manifesto. Preservar os commits já incluídos e os caminhos reservados. Executar o workflow obrigatório no commit final depois da publicação autorizada da candidata. Tratar falhas concretas do gate antes de promover qualquer linha da matriz a aceita.

Depois da validação técnica, conferir as integrações externas usando contas e registros próprios de homologação. O aceite das figuras deve apontar para evidência observável no ambiente correspondente, sem substituir o contrato PABX por respostas simuladas.

## Referências desta continuação

- [Decisão técnica](../adr/20261130-call-center-local-completion.md).
- [Recibo estruturado](control_desk_completion_candidate_20261130.json).
- [Matriz das 23 figuras](word_traceability/index.json).
