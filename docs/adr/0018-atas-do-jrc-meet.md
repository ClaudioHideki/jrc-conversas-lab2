<!-- jrc-operational-init:v1 -->
# ADR 0018 · Atas das salas criadas no JRC Meet

- **Status** Proposta implementada para homologação
- **Data** 2026-12-18

O agente precisa solicitar a ata de uma gravação na aba Vídeo Conferência. A integração existente já vincula a sala à conta e ao agente autenticado. O JRConversa apresenta a lista de gravações e a ata e usa a assinatura já existente para solicitar operações ao Meet.

O Meet guarda a fila, a transcrição e a minuta. O JRConversa não grava cópias da ata ou da transcrição. A autorização de quem criou a sala é confirmada pelo Meet a cada chamada. O moderador por convite segue com as permissões da reunião. A geração começa após o encerramento, a seleção da gravação do servidor e a confirmação na tela.

A análise de áudio e sentimento do atendimento tem outro contrato e segue o fluxo atual. O worker do Meet usa áudio da gravação e uma credencial própria para gerar a ata. O piloto depende da publicação das imagens do Meet, da configuração do worker e de um teste de gravação e ata no LAB.
