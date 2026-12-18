# Pausas e distribuição de novas chamadas

Decisão funcional aprovada pelo usuário em 07/12/2026: toda pausa impede novas chamadas. A opção do Word “Retirar da distribuição” permanece marcada e fixa, com explicação na tela. A chamada em andamento e o ACW devem concluir antes da pausa, conforme a regra já aprovada.

O backend existente já aplica a retirada em toda pausa. Este incremento não cria uma exceção, uma permissão ou um comando PABX. A interface e os testes apenas tornam a regra observável. Referência e limites: [candidata](../jrc_contact_center/pause_withdrawal_decision_20261207.json). O novo aceite depende da CI do SHA que incorpora a alteração; não equivale a aplicação externa no PABX.
