# Control Desk — complementos conforme os Word, 30/11/2026

## Situação desta entrega

O trabalho foi realizado em uma cópia Linux separada, na branch local
`codex/call-center-parallel-20261130`, a partir de
`c64edc26da5002a6f9afb7152fcbc33653e45050`. Esta entrega implementa nove
complementos internos e conserva a correção anterior do carregador Chrome.
Os testes locais descritos abaixo passaram. O código ainda precisa da CI nativa
e da inspeção das capturas do seu próprio SHA. A Parte 1 e as 23 figuras não
estão integralmente homologadas.

Os dois documentos originais foram recuperados e tiveram os hashes conferidos:

| Referência | SHA-256 |
| --- | --- |
| Especificação DEV com imagens | `5db370d9b7598a720d32f7f60eba4e22b4b61878327bd4459176ff729fe7a2c8` |
| Detalhamento funcional das 23 imagens | `8f9300cf1940012f71be1a97903a192f7b5a18667e6da6664b9f972866e7e88b` |

O JSON de continuidade recebido também confere com
`71bb605e116ba760d814085b9c90b0785a8c9df6931521086c8b0c025235f448`.

## Comportamentos implementados

| Área | Mudança utilizável | Correspondência e limite |
| --- | --- | --- |
| Retorno à central | O retorno pelo menu conserva a consulta da tela setorial; ao reabrir o recurso, filtros e contexto permanecem. Outros atalhos conservam seus próprios parâmetros. | Figura 2, F02-A (`D2-P0069-C01`). O cenário Chrome existente foi estendido; execução pendente. |
| Atualização do painel | Mostra a data da observação recebida pela API. Falha de atualização retira o conteúdo antigo; data inválida não vira uma atualização fictícia. | Figuras 2/4; `D2-P0067-C02`. A observação do painel permanece distinta da sincronização do PABX. |
| Lista de filas | Exibe estratégia e situação reais da fila já autorizada, com os rótulos nativos. | Figura 3, parte de `D2-P0088-C02`. Participantes e resumo operacional de equipes continuam exigindo implementação própria com escopo. |
| Revisão de permissões | Antes da confirmação, mostra separadamente concessões e negativas adicionadas/removidas, elegibilidade individual e situação da origem da equipe. | Figura 11, `D2-P0245-C04`. Mantém revisão de conflito, confirmação e autorização do servidor. |
| Recuperação da biblioteca | As listas de arquivos e pastas oferecem nova tentativa após falha transitória, preservando a consulta aplicada. Mudança de contexto ou negativa de acesso invalida as respostas antigas. | Figuras 6/16; complemento de recuperação da interface. Não concede aceite a publicação, exclusão de áudio em uso ou integração de voz. |
| Recuperação da política ACW | A leitura inicial pode ser repetida de forma explícita, sem duplo envio. Uma falha no salvamento conserva o rascunho. | Figura 9; correção de recuperação. Não altera prazos, alertas, encerramento ou pausa pendente. |
| Auditoria por empresa | Acrescenta filtro pela empresa emissora ao painel, consulta e CSV. Intersecta a cobertura atual e os escopos históricos já autorizados. | Figura 14, `D2-P0290-C01` e F14-A. Não usa o ID informado como concessão de acesso. |
| Gravações por cliente | Reutiliza o seletor nativo e filtra lista, métricas de qualidade e CSV pelo vínculo explícito da chamada. O seletor limpa nomes privados após perda de acesso. | Figuras 17–19; `D2-P0348-C01` e `D2-P0383-C01`. Não deduz identidade pela coincidência de telefone. |
| Contexto após salvar | Salvar no Relacionamento atualiza os registros já consultados, revalida a autorização e remonta a mesma aba quando ainda permitida. Atualizações pendentes são serializadas. | Figuras 21/22; `D2-P0405-C01` e `D2-P0419-C02`. Negativas 401/403/404 interrompem a atualização automática, inclusive quando a revisão mudou durante a consulta. |

Nenhum dos 554 requisitos foi promovido a aprovado por esta entrega local.
A tabela registra o trecho atendido, sem converter requisitos compostos ou
figuras inteiras em concluídos.

## Verificações e limites

- **386 testes Vue/componentes aprovados em 15 arquivos**, sem falhas ou
  pendências. São testes locais com dependências simuladas; não representam uma
  aplicação Rails/Chrome homologada.
- ESLint em **26 arquivos JavaScript/Vue**: zero erros e zero novos avisos.
  Os 54 avisos existentes foram confrontados com os arquivos anteriores.
- **22 novos exemplos Rails preparados**, envolvendo auditoria, gravações,
  qualidade e exportação. Ruby, RuboCop e Rails não foram executados neste
  ambiente; a inspeção estática não substitui esses gates.
- **304 cenários Chrome coletados**, mantendo as quatro combinações de tela e
  tema. A coleta não executa os cenários, não produz prova visual e não inicia
  o servidor sintético.
- Os contadores estritos do workflow foram atualizados para incluir os casos
  novos. A suíte Vue ampla espera **2.517**, sendo os 2.452 anteriores mais 65
  casos novos. Os testes adicionais do seletor compartilhado são executados
  no grupo direcionado e não foram somados novamente à suíte ampla.
- O YAML foi analisado; 103 blocos Bash e 70 blocos Python passaram na análise
  de sintaxe sem executar seus comandos. Ordem, condições, serviços,
  permissões, limites e gates anteriores foram preservados.
- Migrations, SQL, schema, dependências e arquivos reservados às notificações
  permaneceram fora do delta.

O manifesto `parallel_word_gaps_20261130.json` identifica os arquivos finais,
seus hashes e os relatórios. Relatórios de reprodução anteriores são preservados
como evidência histórica; seus hashes de fonte não substituem o manifesto final.

## Correções de rastreabilidade

A descrição atual da figura 10 foi conciliada com as evidências já existentes
de Projetos, CRM, Service Desk, falha parcial e repetição somente do destino
pendente. Esses fluxos não devem ser refeitos por causa de um resumo antigo.

Na figura 20 foi corrigida a afirmação de que a sincronização temporal já estava
homologada. O código nativo retorna `segments: []` e
`temporal_alignment: not_supplied_by_native_source`; o aceite anterior comprova
a indicação dessa ausência, sem comprovar timestamps que a fonte não fornece.
As descrições anteriores foram preservadas como histórico. Todos os IDs,
estados e registros de requisitos permanecem iguais aos da base.

## Trabalho ainda necessário

1. Importar os commits em ambiente com escrita no repositório, executar uma
   única CI do SHA resultante e conferir os artefatos e as capturas. A conexão
   GitHub disponível aqui recusou a gravação com **403 — Resource not accessible
   by integration**. Nenhum job novo foi criado por esta entrega.
2. Recuperar os **bytes dos 63 arquivos de notificações** preparados no Windows.
   O JSON recebido contém hashes e caminhos, mas não o conteúdo. Seus 77 exemplos
   nativos e 67 Vue preparados continuam sem execução comprovada neste ambiente.
   A implementação não foi reconstruída nem sobreposta.
3. Concluir os resumos e a composição de equipes/filas, incluindo participantes
   com autorização correta, o popup composto e as categorias de permissões ainda
   parciais. Cadastro nativo de equipe e elegibilidade operacional permanecem
   conceitos separados.
4. Validar e completar as lacunas de contexto entre módulos, incluindo isolamento
   da falha de um serviço sem ocultar os demais dados autorizados.
5. Obter os contratos e fontes reais necessários a PABX, geração de arquivo por
   Nico, vínculos externos de uso e transcrição temporizada. Os controles de
   publicação, ACK, codec, capacidade e retenção não podem ser fechados com
   suposições derivadas das imagens.
6. Concluir a revisão literal dos requisitos restantes e a homologação visual
   por fluxo. Esta lista registra as próximas frentes identificadas; a matriz
   preservada continua sendo o inventário completo de requisitos.

## Integração posterior

O pacote incremental inclui commits, bundle, patches, relatórios e hashes.
Verificar primeiro a base e os commits já incorporados; não aplicar a mesma
correção duas vezes. Importar em uma branch de revisão separada e comparar o
delta antes de juntá-lo à branch do Call Center. O workflow mantém a guarda da
branch original, portanto importar uma branch local não dispara por si só a CI.

A main e a branch remota foram consultadas sem alteração. O Windows, seu
checkout `b77ffe55`, os três arquivos originais, Docker, WSL, servidor 5379 e
produção não foram acessados nem modificados por esta cópia Linux. Seus hashes
locais não foram reconferidos daqui. Não houve merge, publicação ou deploy.
