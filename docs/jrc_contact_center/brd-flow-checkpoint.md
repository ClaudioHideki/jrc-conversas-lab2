# Flow e bRd no Control Desk

Base JRConversas LAB2 b2e5e2cc9. Branch codex/brd-flow-lab. Broker permanece independente, sem alteração de imagem. Sem Sytel.

Abra uma URA salva, selecione Flow · bRd e use Verificar fluxo. A rota POST /api/v1/accounts/:account_id/jrc_contact_center/ivr_drafts/:id/brd_plan recebe revision inteira e inventory booleano opcional. Reutiliza IvrGraph e escopo da unidade. Exibe caminhos, áudio pendente, limites e destinos. Não permite publicação. A revisão do desenho e os IDs locais não representam recursos externos.

Consultar filas exige configuração, acesso integral e sem restrição de unidade, vínculo de telefonia ativo e JRC_BRD_READ_ACCOUNT_ID igual à conta selecionada no servidor. Sem variável, nenhuma chamada. O cliente usa o login existente, lê dashboard-extension e dashboard-queue e rejeita divergência entre raiz, filters e cada fila. Desabilitar retirando a variável. Não fornecer tokens ao navegador.

OpenAPI Client bRd 1.0.0, SHA256 UTF-8 base64 o/y3Bq/eeEZ4MI8KTQUuQfp1mBY6yROIQnjB9uNpaD4=. As 13 rotas anteriores existem. Confirmar no tenant autorizado o significado de filters.accountcode, forma de opcao, repetição, silêncio e opção inválida. O PUT de fila substitui agentes e o de URA substitui opções. Não publicar sem reconciliação.

Testes locais em dados sintéticos, 77 testes Vue em 7 arquivos e 14 verificações de contrato em script/brd_flow_lab.rb. Docker local Ruby 3.4.4, 10 mil iterações por cenário, p95 de 0,0054 ms na decisão DTMF e 0,0048 ms no plano de três nós, sem autenticação, Rails, banco, rede ou mídia. CI de contrato no push. RSpec Rails, imagem, deploy e telefonia física pendentes.

Próximo incremento exige comparar SHA do Grupo JRC, validar a leitura bRd, mapear IDs por unidade e versão, testar transferência e medir da tecla ao toque e ao atendimento. O editor é o nativo de URA. A incorporação integral do editor React do Broker e o transporte de voz inteligente continuam pendentes.

CI inicial 5875c8f aprovada no run 50322254790. Compose Grupo JRC aponta para 9fea333605fdf649b1452e4a3e957ef6fc2f86e96e52c7da9d86d87ffccc9f4b, revisão OCI dfef678d6cea4a5420efc3396f2d49679cbaedbb incorporada integralmente. Sem diferença em db. CI consolidada inclui requisições Rails e build oficial por SHA, sem autoimplantação.

## Unificação em Inteligência → Flows

Base em produção ab17a3240c. Editor React de BrokerJRCIA 13efbd2866483fe75009bdc42c87306557098a7b, gerado do commit limpo com 278 entradas e manifesto verificado. O menu mantém os fluxos locais. A nova área de bots usa a sessão delegada, caixas, registro e permissões existentes. O editor de URA reutiliza os rascunhos do Control Desk. Trocar de empresa ou perder permissão desmonta os editores. Nenhuma alteração de banco, DID, SIP ou rotas externas.

O administrador deve selecionar caixas autorizadas e abrir a sessão do editor. Se faltar instalação ou registro, usar o processo administrativo protegido. As credenciais de WhatsApp ou SIP não concedem acesso ao editor. Agentes mantêm a área local como entrada.

Para voz, habilitar Call Center e permissões de visualização e configuração. Cadastrar uma unidade e filas de voz ativas na mesma unidade, com agentes, ramais e horários. Em Flows → URA de voz, criar rascunho com menu, escolher áudio, configurar opções, silêncio e erro. Testar no simulador, salvar e verificar a revisão em Flow · bRd. Consulta de filas exige escopo integral, API bRd habilitada e identidade da conta validada. A simulação não envia chamadas. Publicação no PABX, mídia em tempo real e homologação de transferência continuam pendentes.

Testes locais de integração Vue, isolamento entre contas, troca de área, revogação e editor nativo do Broker. Registrar separadamente CI, digest e resultado no ambiente.

## Ensaio de fila por revisão

Base 803ca7be89, Grupo JRC. [Guia e contratos](guia-ura-brd-grupo-jrc.md). Novo vínculo opcional da fila de voz, conferência DTMF no plano e contrato isolado para encaminhamento. Sem transporte real, alteração de rotas ou migração. A interface não pode pedir despacho. Testes locais em 11 arquivos, 177 casos, mais 33 verificações Ruby 3.4 WASI. Rails e imagem devem ser verificados no SHA final.

No servidor zero, mesma imagem sha256:1c103bae2b8f3b79470d99497972dd1ebce1ea9fec3c5115aa6cf5ca132af9af. O worker esgotava as oito conexões por cinco segundos com concorrência oito. Reduzida para seis apenas no Sidekiq. Rails preservado. Amostras posteriores sem timeout de conexão, ainda sem medição de fila completa ou p95 de produção. Erro isolado de notificação ausente registrado separadamente. Cadastro nativo bRd sem origem e tenant. Broker aponta para a conta 1, mas a sessão exige registro nativo. Nenhum segredo foi coletado. Sem teste de chamada real.
