# Consulta do catálogo do PABX no Control Desk

O cartão PABX JRC reúne consultas explícitas de filas, ramais, números mascarados, URAs, áudios e horários. Usa a integração HTTPS existente da conta e a autorização JRC_BRD_READ_ACCOUNT_ID. O painel não se conecta ao abrir e não modifica a central. A consulta de cadastros fica separada da importação do histórico de chamadas.

O servidor valida a identidade da empresa no dashboard e a estabilidade da sessão. Rejeita códigos conflitantes e a troca de credencial no meio da consulta. A leitura exige acesso integral de configuração e escopo corporativo sem restrição. O acesso às filas respeita a permissão de consulta do cartão e o escopo do inventário da URA. Os demais cadastros exigem administração. As permissões de operação são reavaliadas após a consulta e durante a gravação local.

Uma confirmação por fila associa a referência a uma fila de voz local da unidade escolhida ou cria uma fila inativa. A gravação reutiliza a revisão, o bloqueio e a auditoria nativos. O servidor relê o inventário e verifica a revisão da origem e do destino. Nenhuma ausência no provedor causa exclusão ou desvinculação automática.

Na homologação usar dados sintéticos e conferir a recusa de outro escopo, divergência de empresa, duplicação e resposta atrasada. Ainda é preciso validar o formato das respostas na central de testes. O envio de rotas, publicação de URA e criação de credenciais SIP estão fora deste incremento.
