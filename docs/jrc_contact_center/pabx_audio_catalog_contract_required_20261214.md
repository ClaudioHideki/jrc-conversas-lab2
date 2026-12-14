# Contrato ainda necessário: áudios com números e campanhas telefônicas

Os vínculos são com campanhas telefônicas do PABX, conforme decisão do usuário. Não reutilizar Campanhas de WhatsApp/e-mail nem deduzir propriedade a partir do telefone.

## Operação de leitura já encontrada

O conector nativo Pabx::Provider possui GET /api/v1/dids. O código atual não comprova parâmetros de busca/paginação por unidade nem o formato da resposta. Precisamos da documentação e de um exemplo sanitizado, sem credenciais ou dados reais de clientes.

Confirmar na resposta: identificador estável do DID, número, identidade do tenant/conta, vínculo autorizado com empresa/unidade, estado, versão da configuração e destinos de entrada (tipo e identificador). Se houver referência de áudio, informar seu identificador no provedor e sua versão. Fornecer nomes reais dos parâmetros e regras de paginação; não serão inventados.

## Campanhas telefônicas

Não foi encontrado endpoint nativo homologado de catálogo/detalhe de campanhas telefônicas. Informar método e caminho reais para listar e consultar, parâmetros permitidos e respostas sanitizadas. Precisamos de identificador estável, propriedade tenant/conta/unidade, estado, versão e referências de áudios. Informar como consultar os usos de um áudio por número/campanha, caso não venham no próprio detalhe.

Estas leituras são necessárias para validar vínculos locais sem criar um cadastro concorrente ou associar recursos de outra unidade.

## Publicação posterior, separada do vínculo local

Para aplicar a configuração no PABX serão necessários, adicionalmente: capacidades e versões suportadas; operação real de escrita; precondição de revisão; chave de idempotência; identificador de operação; estados e consulta de andamento; ACK correlacionado à versão aplicada; autenticação de eventos; regras de falha, concorrência e reversão. A aprovação interna não substitui esse contrato nem o ACK.

Não foi criado endpoint fictício, comando ou estado de sucesso. Nenhuma chamada externa é autorizada por este documento.
