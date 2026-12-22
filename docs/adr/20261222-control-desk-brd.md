# Conferência de URA e filas bRd

Decisão de 22/12/2026. A base 7dd3fe12 recebe o painel de conferência, a área de voz em Flows e os testes da revisão 7ba02ae6. A tela inicial mantém os 15 cartões e as regras de consulta e operação do Control Desk. Não há mudança de esquema.

O servidor revalida a revisão salva, a conta, a unidade e os direitos da pessoa. O ensaio segue a definição persistida e resolve o destino pela referência externa da fila de voz ativa da mesma unidade. O navegador não escolhe o destino externo e não fornece transporte. O ensaio nunca publica uma URA nem transfere uma chamada.

A consulta explícita do inventário usa o cliente PABX da conta, exige acesso integral de configuração e requer a conta autorizada em JRC_BRD_READ_ACCOUNT_ID. Sem essa configuração, o inventário permanece desligado. A conferência local continua disponível. Uma identidade divergente na resposta ou nas filas impede o uso do inventário.

Verificar a revisão, os destinos, a revogação e o isolamento com dados sintéticos. Antes de ativar o uso real, confirmar a origem HTTPS, o formato das respostas e os vínculos das filas em ambiente de homologação. A implantação e qualquer escrita na central ficam fora desta entrega.
