# Revisar destinatários de um chamado

## Pré-requisitos

Na interface, abra **Conversas → Identidade do destinatário**, ou use a mesma seção em **Editar chamado**. Use um administrador nativo com acesso à conta, à unidade, ao chamado e à caixa de envio. Confirme o destinatário por um meio autorizado e anote a evidência na justificativa.

No contêiner Rails, use `cat /app/.git_sha` para identificar o SHA em execução. Compare a imagem de Rails e Sidekiq antes de planejar uma troca de revisão.

## Diagnosticar e simular pelo servidor

Os campos abaixo usam variáveis já preenchidas no terminal com IDs autorizados. `ACTOR_ID` é o ID do usuário administrador, e `CONVERSATION_ID` é o ID interno da conversa retornado no diagnóstico.

```sh
cd /app || exit 1
ACCOUNT_ID="$ACCOUNT_ID" TICKET_ID="$TICKET_ID" INBOX_ID="$INBOX_ID" ACTOR_ID="$ACTOR_ID" \
  OPERATION=diagnose bundle exec rake service_desk:reply_identity

ACCOUNT_ID="$ACCOUNT_ID" TICKET_ID="$TICKET_ID" INBOX_ID="$INBOX_ID" ACTOR_ID="$ACTOR_ID" \
  RECIPIENT_ID="$RECIPIENT_ID" CONVERSATION_ID="$CONVERSATION_ID" \
  REASON="$REASON" OPERATION=confirm APPLY=0 bundle exec rake service_desk:reply_identity
```

O relatório mostra os candidatos que o administrador pode consultar e as conversas elegíveis para aquela caixa. Para e-mail, `CONVERSATION_ID` pode ficar vazio se a rota individual permitir criar uma conversa. Para WhatsApp, escolha uma conversa elegível. A simulação valida sem gravar. O bloqueio continua quando a API não oferece prova atual de roteamento.

Após validar a identidade, troque `APPLY=0` por `APPLY=1` no comando de confirmação. Repetir os mesmos parâmetros conserva o vínculo e o evento originais. Para trocar o destino, revogue a confirmação com a justificativa e confirme a nova identidade.

```sh
ACCOUNT_ID="$ACCOUNT_ID" TICKET_ID="$TICKET_ID" INBOX_ID="$INBOX_ID" ACTOR_ID="$ACTOR_ID" \
  IDENTITY_ID="$IDENTITY_ID" REASON="$REASON" OPERATION=revoke APPLY=0 \
  bundle exec rake service_desk:reply_identity
```

Use `APPLY=1` para efetivar a revogação após revisar o ID mostrado pelo diagnóstico.

## Docker Compose e rollback

Depois de aprovação e publicação autorizada, use a mesma referência imutável para todos os serviços Rails e Sidekiq do Compose. Preserve volumes e variáveis existentes.

```yaml
image: ghcr.io/claudiohideki/jrc-conversas-lab2:<tag-candidata-aprovada>
```

A migration `20261208140000` cria somente a tabela de confirmações. Aplique-a com `bundle exec rails db:migrate` no procedimento de release. Registre a imagem anterior e verifique o SHA nos processos que atendem as requisições e processam a fila.

Para reverter a aplicação, restaure a mesma referência anterior em Rails e Sidekiq. Preserve a tabela em produção para manter a auditoria e permitir o retorno à versão nova. O comando `bundle exec rails db:migrate:down VERSION=20261208140000` remove as confirmações e foi reservado à validação em banco descartável.
