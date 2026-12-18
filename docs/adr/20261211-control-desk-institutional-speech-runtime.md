# Áudio institucional NICO: execução e origem nativas

Data: 2026-12-11. Estado: implementação candidata; validação nativa pendente.

Base: d534b739e618b6fc99d874fbc1db3205aeeb5b51. Este registro descreve a implementação candidata e o plano de validação; relatórios, logs e capturas permanecem no destino privado de evidências.

## Problema e comportamento

A figura5 exige gerar, ouvir e salvar áudio, preservando importação/gravação e sem publicar no PABX. A configuração/cliente TTS existentes não forneciam um resultado durável, prévia autorizada nem origem de síntese no versionamento nativo.

Uma solicitação técnica privada registra a intenção antes de qualquer HTTP. Conta, unidade, ator/vínculo original, provedor, modelo, parâmetros e conexão ficam vinculados. A mesma chave retorna o resultado existente; falha ou resultado incerto nunca dispara nova síntese automática. Trocar o padrão afeta novas solicitações, sem redirecionar as antigas.

A autoridade nativa e a cobertura corporativa são revalidadas antes/depois do I/O. A geração não ocorre sob uma transação herdada. A prévia exige bytes privados realmente recebidos, inspecionados e decodificados. Salvar reutiliza AudioUploads: CAS, idempotência, inspeção, auditoria e nova versão. O salvamento e sua origem são atômicos; cópias nativas preservam a origem exata.

Cancelar descarta texto e bytes ainda não salvos, preservando somente a identidade técnica e o resultado necessário para impedir repetição. Versões já salvas não são canceladas nem reescritas.

## Compatibilidade e segurança

- Um único catálogo de áudios; as novas tabelas são recibos técnicos e vínculos de origem.
- Upload e captura existentes mantêm seus digests e contratos.
- A origem nico_synthesis depende de vínculo imutável validado pelo PostgreSQL; não pode ser declarada em upload genérico.
- Migration prospectiva vazia20261211190000. Nenhuma migration/SQL histórico é renumerado ou reescrito. O receipt nativo é atualizado após a alteração aditiva, mantendo seus campos históricos.
- Sem configuração/grant real, chamada externa de teste, publicação PABX, main, GHCR ou deploy.
- O adaptador suporta somente a capacidade efetivamente implementada do provedor da conta. O contrato Speech legado mantém a retirada documentada de06/01/2027; Realtime não é enviado ao endpoint antigo.

## Validação e limites

Preparados50 exemplos novos:48 de geração/API/constraints/concorrência (incluindo o filtro de biblioteca) e2 adicionais do cliente sobre PostgreSQL/armazenamento exclusivos. A contagem exata será conferida na coleta nativa; não é resultado aprovado.

O gate de conclusão passa a302 casos e o inventário geral a4005 Rails, preservando Vue2899 e Chrome312 até os incrementos de interface. O Word, o assistente completo e os fornecedores não recebem aceite por essas contagens. A interface operacional, seus testes Vue/Chrome, o schema gerado a partir do banco provado e a homologação externa continuam pendentes.
