# 0007 — Histórico pessoal de chamadas no Webphone

O CDR usa o ramal do vínculo autorizado entre conta e agente. Uma credencial SIP habilitada por si só não concede acesso. O Super Admin salva a autorização em **Credenciais SIP** e o Webphone usa a capacidade devolvida pelo servidor.

O JRC registra o início do acesso na ativação ou troca de ramal. A data impede que o novo titular veja as chamadas do titular anterior. Revogação, remoção da conta e conflitos de ramal bloqueiam a próxima consulta. O mesmo escopo vale para as gravações e análises individuais.

Cada conta continua usando o provedor configurado. A integração só inclui registros com evidência da participação do ramal e serve gravações protegidas por referência temporária. O estado no cabeçalho do Webphone representa o registro SIP da sessão do próprio agente.

A validação local usa CDR e áudio simulados. O mapeamento de transferências, o fuso do CDR e a disponibilidade de gravações dependem do contrato configurado por conta.

## Supervisão no Call Center

Em **Nova ligação**, o agente com autorização tem acesso a **Meu histórico**. A permissão de supervisão do Call Center dá acesso a **Ramais da equipe** na mesma janela. Um vínculo vigente como supervisor de fila limita quais agentes aparecem e quais históricos podem ser consultados. A consulta da equipe segue a janela de titularidade e a autorização individual e é exibida sem ações de gravação.

O estado operacional vem dos eventos e chamadas do Call Center. A tela distingue esse estado da habilitação da credencial SIP. O registro remoto do aparelho exige confirmação do provedor. O áudio próprio continua disponível no Webphone por reprodução autenticada, com o controle de download oculto.
