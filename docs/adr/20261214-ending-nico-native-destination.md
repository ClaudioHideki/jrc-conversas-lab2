# Destino NICO nas automações de encerramento

## Decisão

Estender explicitamente a definição nativa para o esquema 3. Os esquemas 1 e 2, seus snapshots e arquivos históricos permanecem preservados. O novo destino aceita somente `kind: nico` e parâmetros vazios; não recebe provedor, modelo, prompt, usuário, conta, gravação ou concessões do cliente.

O executor usa o agente original, as permissões atuais de operação e de escuta e a gravação nativa inequivocamente associada à chamada. Reutiliza o processador NICO, o bloqueio PostgreSQL por conta/chamada e os clientes de IA/persistência da conta. Nenhuma permissão administrativa é inferida. A indisponibilidade do NICO afeta somente esse destino, preservando os destinos CRM, Service Desk e Projetos e a conclusão independente do ACW.

## Integridade e recuperação

Uma admissão durável precede qualquer IO externo. Uma entrega recuperada ou outra regra automática da mesma chamada consulta apenas a análise persistida. Uma nova solicitação ao provedor requer a revisão explícita da tentativa anterior pelo agente original. O recibo contém identificadores e hashes limitados, sem copiar a transcrição. Admissões, recibos, execução e resultado conservam os limites nativos de conta e a trilha imutável.

As permissões, a revisão, a origem da gravação e a desativação permanente são revalidadas antes e depois do IO. A conclusão grava recibo, execução e resultado na mesma transação curta. O link de histórico depende novamente da permissão atual de escuta. Não se inventa destinatário de notificação para uma análise sem responsável nativo inequívoco.

## Migração prospectiva e testes

A migração 20261214190000 cria somente tabelas técnicas vazias e estende condições conhecidas dos destinos. Confere hashes dos arquivos, estrutura e recibo do predecessor antes de alterar qualquer função. Estruturas parciais ou desconhecidas bloqueiam a operação. Não há grants, backfill, ativação operacional ou chamada externa. A reversão é explicitamente irreversível e exige revisão separada.

Foram preparados testes Rails, API, Vue e concorrência PostgreSQL. Precisam de execução em banco sintético isolado, incluindo instalação, atualização populada, idempotência e recarga do schema. Clientes externos substituídos nos testes não comprovam homologação do PABX, da IA ou do Supabase reais. A candidata não está aceita apenas por existir este código.
