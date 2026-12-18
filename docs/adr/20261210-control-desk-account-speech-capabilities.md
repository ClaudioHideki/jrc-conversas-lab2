# Capacidades de voz na biblioteca por unidade

Data: 10/12/2026. Estado: implementação preparada; aceite nativo pendente.

O usuário definiu que a geração institucional deve usar o provedor de IA da conta apenas quando ele oferecer síntese. O assistente da figura5 integra a biblioteca por unidade; configurar áudios não concede administração dos provedores da conta.

A consulta reutiliza AudioLibraryAccess, AuthorityTransaction e SpeechSynthesis::Configuration. Exige a feature da conta, a permissão nativa de configuração e a cobertura atual da unidade, novamente sob o mutex da conta. Retorna somente o descritor tipado existente. Provedor/modelo/ator de outra conta não substituem essa autoridade. Não devolve credenciais, não fica em cache e não chama o fornecedor.

A configuração global de voz continua no endpoint administrativo revisado. Esta consulta não ativa provedores, concede permissões, cria áudio, registra consumo ou publica no PABX.

Doze testes de API foram preparados: contrato literal, separação da administração, unidades/contas diferentes, revogação, feature, configuração ausente/inativa, seleção atual e ausência de efeitos. Rascunho durável, geração, prévia, salvamento e proveniência ainda exigem implementação e testes próprios. Figura5 e projeto permanecem parciais.

O contrato público foi reconferido em10/12/2026: os modelos Speech implementados encerram em06/01/2027, e a substituição exige outro fluxo de API. O bloqueio existente por data permanece; nenhum modelo é trocado automaticamente. Referências: https://developers.openai.com/api/docs/guides/text-to-speech e https://developers.openai.com/api/docs/deprecations. Essa conferência documental não é homologação externa.


Native unit-metadata QA correction (2026-12-10): run48652515629 on product978863d5 executed47 examples with46 passes and1 failed expectation. The existing RequestExceptionHandler handles ActionController::ParameterMissing with422, not400. Keep that shared contract unchanged. The corrected example requires422 plus the exact missing-unit error prefix, then422 plus the exact malformed-unit envelope and no provider POST. Artifact16457413433 (57,349B; SHA256040ccba5d2660f93143b5d9300d09ba58cb5556bce331b11a0cdd70c48d6e609) preserves the failed run; no native approval is inferred until the corrected SHA passes. Lint and schema already passed; this change affects only the spec and this note.

Run48654141771 on product113c3be0 again executed47 examples with46 passes. Its sole failure confirmed the correct422 body exactly: {"error":"param is missing or the value is empty: unit_id"}. The test incorrectly nested a matcher inside eq (plain equality). Require that exact literal hash instead; preserve every status, malformed-unit and no-provider assertion. Artifact16458848995 (57,633B; SHA256c10c2d1c770c1d72bf277398d00a4e6d65a60257f62af2df3a3b2d8e46189775) retains the failed evidence. No production behavior, native permission or gate is changed.

Native metadata acceptance recorded2026-12-11: producta2c519da2a5ceee1b1a6c2ebda3d1b8e036f3f51, infrastructure94caf9a9fc862ddcdd2a05502d2e92b1b46c2404, CI48655309555/job149541388276. Independently recovered artifact16459743776 (57853B; SHA25684e7784391bd84dd796cd1ef7a3494e00ce51f905a70a44f7e11987438fa2f29); ZIP CRC, collected/executed identities and104 source hashes verified.47/47 native examples passed (12new API +35existing regressions), zero failures/pending/outside errors, unchanged Ruby rules and valid fresh audio schema receipt. The native422 contract was preserved; failed test expectations remain recorded in runs48652515629/48654141771. This accepts only the current-unit descriptor API. It performs no generation and grants no wizard/browser/full-product/Docker/external acceptance. See docs/jrc_contact_center/unit_speech_metadata_native_verified_20261211.json.
