# Inicialização do JRC Conversas no Dokploy

## Histórico e limites das evidências

O Compose informado usa `docker/entrypoints/rails.sh` com `bundle exec rails db:chatwoot_prepare`. Rails e Sidekiq esperam `service_completed_successfully`. O resumo mostra saída 1 do init, sem exceção da aplicação. O aviso de swap não identifica um encerramento por memória.

A correção `81ed04e87` chama o helper do PostgreSQL por Ruby mesmo sem bit de execução. O teste `b6d31cdc8` exercita a tarefa pelo Bundler. Ambos continuam presentes. O [ensaio anterior](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/52522399304) verificou uma base já carregada no ciclo dc010004e → cd92dce78. O [ensaio de 2d9016d96](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/52590481915) repetiu o init sobre uma cópia do próprio esquema.

Na [reprodução por digest](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/52596005765), as instalações limpas de 6e122657c e 2d9016d96 e a atualização entre elas passaram, inclusive na repetição. Foram 394 migrations e 103 configurações. O teste de atualização inicial carregou o esquema da versão anterior antes de executar o init anterior. O teste permanente abaixo prepara a antecessora diretamente do banco vazio. A versão anterior foi escolhida pelo histórico de publicação. O digest realmente usado no rollback requer confirmação do ambiente.

Gemfile, lock, entrypoint, tarefa Rails e esquema têm hashes iguais nas duas imagens. A migration 20261228151000 existe nas duas. A diferença de código envolve a interface do PABX, testes e documentação. Não foi possível demonstrar a causa do exit 1 no ambiente recuperado.

## Decisão

Antes de arquivar ou publicar a aplicação nos workflows de imagem, executar em runner Linux x64 hospedado do LAB2, com a candidata já carregada e a revisão completa.

```bash
bash .github/scripts/dokploy_init.sh "$IMAGE" "$SOURCE_SHA" clean
bash .github/scripts/dokploy_init.sh "$IMAGE" "$SOURCE_SHA" upgrade
```

Cada cenário cria rede interna própria, PostgreSQL com pgvector e Redis descartáveis. Verifica plataforma, revisão OCI e interna, permissões, dependências e prontidão. O cenário de atualização inicia o digest anterior, grava uma conta e uma chamada sintéticas e executa o init da candidata duas vezes sobre o mesmo banco. O cenário limpo parte de zero tabelas. Nenhum deles carrega o esquema da candidata por fora da tarefa de inicialização. O teste confere status Docker, saída, OOM, colunas de relatório, índices, configurações, histórico de migrations, dados preservados e ausência de migrations pendentes. A perda da referência de rollback bloqueia o teste.

O resumo da execução identifica a imagem e o resultado de cada fase. Os logs completos permanecem no runner descartável. A divergência de estado ou falha do comando interrompe a etapa. Revisar o digest e SHA de referência só depois do aceite da próxima versão. Novos fluxos de entrega precisam executar as duas verificações no mesmo artefato. A proteção passa a valer nas branches que incorporarem esta revisão.

## Em caso de nova falha

Guardar a primeira exceção, a cadeia de causas, o horário, o digest do init, o código e OOMKilled antes da substituição do container, se isso não atrasar a recuperação. Usar Logs do serviço init no Dokploy. Não copiar o ambiente, credenciais ou dados de clientes. Não executar tarefas de escrita para diagnóstico em produção.
