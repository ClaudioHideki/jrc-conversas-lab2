# Capacidades de voz na biblioteca por unidade

Data: 10/12/2026. Estado: implementação preparada; aceite nativo pendente.

O usuário definiu que a geração institucional deve usar o provedor de IA da conta apenas quando ele oferecer síntese. O assistente da figura5 integra a biblioteca por unidade; configurar áudios não concede administração dos provedores da conta.

A consulta reutiliza AudioLibraryAccess, AuthorityTransaction e SpeechSynthesis::Configuration. Exige a feature da conta, a permissão nativa de configuração e a cobertura atual da unidade, novamente sob o mutex da conta. Retorna somente o descritor tipado existente. Provedor/modelo/ator de outra conta não substituem essa autoridade. Não devolve credenciais, não fica em cache e não chama o fornecedor.

A configuração global de voz continua no endpoint administrativo revisado. Esta consulta não ativa provedores, concede permissões, cria áudio, registra consumo ou publica no PABX.

Doze testes de API foram preparados: contrato literal, separação da administração, unidades/contas diferentes, revogação, feature, configuração ausente/inativa, seleção atual e ausência de efeitos. Rascunho durável, geração, prévia, salvamento e proveniência ainda exigem implementação e testes próprios. Figura5 e projeto permanecem parciais.

O contrato público foi reconferido em10/12/2026: os modelos Speech implementados encerram em06/01/2027, e a substituição exige outro fluxo de API. O bloqueio existente por data permanece; nenhum modelo é trocado automaticamente. Referências: https://developers.openai.com/api/docs/guides/text-to-speech e https://developers.openai.com/api/docs/deprecations. Essa conferência documental não é homologação externa.
