# Control Desk — equipes, permissões e contexto do cliente

## Resultado e base

Este incremento dá continuidade ao pacote local `7bc4d08d`, na branch separada
`codex/call-center-parallel-20261130`, derivada do checkpoint remoto
`c64edc26da5002a6f9afb7152fcbc33653e45050`. Ele acrescenta três conjuntos de
comportamentos definidos nos Word. Sua implementação e os testes de componentes
estão concluídos; a execução Rails/PostgreSQL, RuboCop e a homologação visual do
novo código continuam pendentes. Nenhuma figura inteira ou requisito composto
recebe aceite por esta rodada.

## O que foi implementado

| Frente | Comportamento | Correspondência com os Word e limite |
| --- | --- | --- |
| Equipes e filas | A listagem apresenta as contagens autorizadas do cadastro nativo, o supervisor principal e os supervisores adicionais. A supervisão pode ser aberta pelo popup existente diretamente na equipe. As filas mostram participações e supervisões locais vigentes, separadamente. | Figuras 3/12, incluindo `D2-P0088-C01` e `D2-P0088-C02`. Membros de equipe não são apresentados como agentes elegíveis. Não foi criada uma relação equipe–fila a partir de pessoas em comum. |
| Categorias de permissões | O editor nativo do Call Center passa a ter as categorias Permissões por módulo, Acesso especial, PABX JRC e Configurações adicionais. Trocar de categoria conserva o rascunho; salvar mantém a revisão explícita e o controle de versão existentes. | Figura 11, `D2-P0245-C02` e preservação de `D2-P0245-C04`. A organização usa somente direitos existentes; não cria uma matriz de poderes que os outros módulos não implementam. |
| Contexto do cliente | A abertura das abas consulta apenas as capacidades nativas necessárias. Falha em Chamados permanece nessa leitura, permitindo abrir CRM e histórico. A fonte consultada fica identificada. | Figura 21, `D2-P0408-C02`. Os leitores de registros continuam independentes e autenticados. O agregado nativo usado pelos outros consumidores permanece inalterado. |

### Equipes e filas

O servidor acrescenta a contagem do quadro nativo somente a quem já pode
gerenciá-lo. O resumo de supervisão passa pela autorização independente de
`TeamSupervisions`, sem concessão administrativa implícita. Para filas, exige
configuração e intersecta novamente o `AccessScope` da conta. As contagens
observam os vínculos ativos e suas datas de início e fim.

Um dado omitido por falta de acesso não vira zero. Zero é mostrado somente
quando confirmado na resposta autorizada. Trocas de perfil invalidam leituras
anteriores; a negativa comunicada pelo popup limpa os dados privados da lista.
Busca e página próprias de equipes e filas já existiam e tiveram a preservação
comprovada nos testes de componentes.

Essas contagens não representam presença, elegibilidade individual, capacidade
operacional ou distribuição aplicada no PABX. O incremento também não cria
agentes em filas quando se escolhe um supervisor.

### Permissões

`CustomRoleModal` continua responsável pelo formulário, seleção, validação,
revisão e envio nativos. Um slot opcional permite organizar o catálogo no Call
Center; os consumidores que não usam o slot conservam a apresentação anterior.
As seleções antigas fora do catálogo disponível permanecem visíveis somente
para leitura e são preservadas no rascunho. O servidor continua sendo a
autoridade no salvamento.

As abas possuem navegação por teclado, identificação dos painéis e tradução
nativa por direito. Os testes incluem a resolução dos rótulos em português,
cancelamento, conflito, negativa, preservação do rascunho e compatibilidade da
Central de Aprovações. A correspondência visual com os quatro perfis Chrome
ainda precisa ser conferida nas capturas reais.

### Contexto do cliente

`view=capabilities` é uma representação estreita do endpoint autenticado de
contatos. Autenticação, associação à conta, permissão do diretório e busca do
contato autorizado acontecem antes da projeção. A resposta contém somente os
quatro booleans nativos e usa `Cache-Control: no-store`.

O Call Center não apresenta os contadores do resumo completo; por isso, deixa
de consultá-los apenas para descobrir quais abas pode abrir. As consultas de
CRM, Chamados, Projetos e histórico continuam nos seus leitores nativos. Não há
captura genérica de exceções, resultado vazio de sucesso para uma negativa ou
autorização derivada dos parâmetros enviados pelo cliente.

## Verificação desta rodada

- **126 testes locais de componentes aprovados**, em oito arquivos distintos:
  equipes/filas/supervisão (71), categorias/revisões de perfil (20), contexto do
  cliente (33) e compatibilidade do editor da Central de Aprovações (2).
- Lint dos arquivos JavaScript/Vue revisados: zero erros e zero avisos novos.
  Os 36 avisos históricos dos dois componentes compartilhados foram comparados
  com a base. Isso não substitui o RuboCop.
- **21 novos exemplos Rails preparados**, sendo 12 para os resumos e nove para
  capacidades de contato. Uma revisão adicional corrigiu a fixture de cobertura
  corporativa e acrescentou o controle positivo do contato permitido antes da
  negativa do contato fora do escopo.
- O workflow exige os testes novos sem remover os gates anteriores. A suíte
  Vue ampla passa a esperar 2.552 casos; as contagens direcionadas incluem as
  novas verificações. Coleta e execução são registradas separadamente.
- Permanecem **304 cenários Chrome**. Os cenários existentes foram estendidos
  para navegar pelas categorias sem perder o rascunho e comparar o resumo de
  equipes com a API autenticada. O aceite exige 20 capturas adicionais: quatro
  categorias e a listagem de equipes em cada tamanho/tema.
- Migrations, SQL, schema, dependências e os 63 caminhos reservados às
  notificações ficaram fora das alterações.

Os relatórios e hashes exatos estão no manifesto
`parallel_internal_followup_20261130.json`. Não se somam testes repetidos entre
grupos como cobertura nova. Resultados do checkpoint anterior continuam sendo
evidência daquele código, sem aprovar automaticamente este incremento.

## Limitações observadas no ambiente

A gravação de código no GitHub foi bloqueada pela revisão automática de
aprovação: ela exigiu autorização específica para publicar conteúdo-fonte no
repositório público `ClaudioHideki/jrc-conversas-lab2`. A tentativa foi recusada
antes de criar o blob. Não foi usado outro mecanismo para contornar a recusa.
Nenhuma CI nova foi criada aqui.

Ruby, Rails e PostgreSQL não estão instalados nesta cópia. O lançador local do
Chromium existe, mas o executável que ele chama não existe. A tentativa de abrir
a prévia sintética no navegador remoto não conseguiu acessar o servidor local;
o navegador também recusou a observação da página de erro por sua política de
URLs. Não foi produzida nem declarada uma captura visual aprovada. O servidor
temporário desta prévia foi encerrado.

## O que impede concluir o projeto inteiro

1. Publicar os commits revisados com autorização para esse destino público e
   concluir uma única CI do SHA integrado, seguida de leitura independente dos
   relatórios e das capturas.
2. Receber os bytes dos 63 arquivos de notificações preparados no Windows.
   Seus hashes e caminhos estão disponíveis, mas não o código. Este incremento
   não os reconstrói nem sobrepõe.
3. Concluir os critérios compostos ainda parciais, incluindo a relação explícita
   equipe–fila e a matriz visual granular quando não houver ação equivalente no
   catálogo nativo. Os trechos implementados acima não encerram essas figuras.
4. Obter os contratos e as fontes reais de PABX, geração de arquivo pelo Nico,
   vínculos externos de uso e transcrição com timestamps. Essas operações não
   recebem dados ou confirmações simulados.
5. Reconciliar e homologar os critérios restantes dos 554 IDs com evidência
   funcional e visual. Os estados anteriores permanecem preservados.

## Integração e preservação

O pacote inclui a cadeia local anterior e este incremento, com bundle, patches,
manifestos e relatórios. A importação deve partir do checkpoint esperado em uma
branch de revisão; se parte da cadeia já foi incorporada, não reaplicá-la. A
branch original conserva sua guarda de workflow e não foi atualizada por esta
entrega. Nenhum resultado de CI antigo deve ser tratado como aceite do novo SHA.

Main, produção e os ambientes Windows não foram acessados para alteração.
O checkout original `b77ffe55`, seus três arquivos pendentes, Docker, WSL e
servidor 5379 permanecem fora desta cópia. Seus hashes locais não foram
reconferidos daqui. Não houve merge, publicação ou deploy.
