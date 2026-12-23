# Recepção de cópias do WhatsApp oficial

Uma caixa de API dedicada ao observador da Meta pode receber histórico mesmo sem uma instância de controle. Criar um vínculo de controle também alteraria a política de leitura e as opções de envio da caixa.

O serviço de importação de texto exige o token autorizado, a conta habilitada e a configuração da integração. Uma concessão adicional usa a variável `JRC_BROKER_STANDBY_TARGET` no formato `organizaçãoUUID/integraçãoUUID/conta/caixa/revisão`. O valor deve identificar a caixa exata e uma integração sem vínculo de controle. A origem permitida, o endereço de retorno correspondente e a presença de segredo na caixa são verificados a cada operação. Ausência de concessão mantém a restrição original.

A caixa recebe somente entradas entregues em conversas de observação encerradas. Um identificador estável por conversa e a chave original por mensagem preservam os recibos. A gravação evita automações e reabertura. O acesso ao histórico de mídia e aos comandos do canal continua exigindo os vínculos originais.

Para revogar, interromper primeiro a coleta no Broker e retirar a concessão da central. Confirmar que a consulta de capacidade foi recusada. Os registros aceitos anteriormente permanecem sujeitos à política da empresa.
