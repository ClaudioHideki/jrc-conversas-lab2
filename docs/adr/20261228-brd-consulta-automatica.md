# Consulta automática dos catálogos do PABX no Control Desk

Decisão de 28/12/2026 para o JRC Conversas LAB2.

## Contexto

A lista de números salvos podia estar vazia mesmo com dados na central. A área de filas mostrava uma mensagem fixa sobre homologação, sem informar se o PABX tinha respondido. O fluxo de leitura já verificava a conta e o escopo no servidor.

## Decisão

Ao abrir Números, Ramais, Filas e Equipes, URA, Áudios ou Horários, consultar somente o catálogo autorizado daquela seção. Filas usa a consulta da conta para mostrar os vínculos por unidade. Nos demais catálogos, selecionar a única unidade disponível ou aguardar a escolha quando houver várias. No painel PABX JRC a consulta acompanha a aba ativa para administradores. O perfil delegado continua com consulta manual no painel geral.

Exibir “PABX conectado” com o horário da leitura somente após uma resposta remota válida para a conta e, quando aplicável, a unidade. Uma consulta sem registros pode ter sucesso. A lista salva, a configuração local e as permissões de publicação são independentes dessa constatação. Descartar respostas tardias ao mudar de contexto.

## Limites e validação

O servidor mantém o isolamento e a paginação do [catálogo bRd](20261228-brd-consolidado.md). A tela inicia pela primeira página. A navegação solicita os detalhes das páginas seguintes sob demanda. Não há sondagem periódica. Abertura e navegação não executam importações, vínculos ou publicações. Os cadastros usados pelo editor de URAs continuam dependendo da sincronização e dos vínculos confirmados na unidade.

Foram aprovados 206 testes Vue em 19 arquivos com dependências locais e integrações simuladas. No Chrome offline, os seis cartões e o painel central foram exercitados com dados sintéticos. O teste de navegador de uma futura imagem deve esperar a consulta inicial antes de usar “Consultar novamente” e verificar que nenhuma escrita ocorreu até a confirmação. A validação com o fornecedor real permanece pendente.

## Ajuste de lint

A [primeira execução da CI](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/52399124514) identificou três novas ocorrências de ESLint. A consulta de filas passa a ser declarada antes dos observadores. A escolha automática da unidade aguarda a primeira página e encerra a leitura inicial sem devolver um valor. As verificações de conta, unidade e respostas atrasadas permanecem ativas.
