# Leitura paginada dos ramais bRd

Decisão local de 28/12/2026. Complementa o [catálogo por unidade](20261223-pabx-unit-sync.md).

## Problema

A central pode devolver uma lista em `ramais.data` e um mapa de estados por ramal em `status`. O leitor só aceitava um vetor em `ramais` e tratava o estado como um resultado global. A consulta falhava com `INVALID_RESPONSE` antes da comparação com os ramais SIP.

## Decisão

- Usar o cliente autenticado na mesma sessão do dashboard. A primeira chamada continua em `GET /api/v1/admin/ramais`. As demais usam apenas números de página no mesmo caminho. Desconsiderar URLs recebidas do provedor.
- Exigir `accountcode` em cada registro paginado e validar com o mapeamento da conta. No formato legado, validar o campo quando presente. Rejeitar erros explícitos, mudança de paginação, páginas incompletas, IDs repetidos e aliases inválidos. Retornar a lista somente após a conferência de todas as páginas.
- Selecionar campos escalares permitidos antes da projeção do catálogo e da conferência de publicação. O mapa de estados e a configuração do provedor ficam fora da projeção.
- Manter o alias numérico de três ou quatro dígitos. Para um alias descritivo paginado, recuperar o número somente quando a transformação definida no adaptador reproduzir exatamente o identificador técnico. Na ausência de uma correspondência segura, manter o alias. Nenhum vínculo de usuário é criado.
- Manter a página local de 50 itens após exclusão de registros alocados a outras unidades. A confirmação continua a exigir nova leitura e revisão. A consulta por si só não grava dados.

## Evidências e limite

Reproduzir com `bundle exec rspec spec/services/pabx/brd_catalog_spec.rb spec/requests/api/v1/accounts/jrc_contact_center/pabx_catalog_sync_spec.rb` em ambiente de teste descartável. As amostras sintéticas cobrem 40 registros, múltiplas páginas, isolamento de conta e unidade, dados privados, auditoria e sessão. No navegador, conferir a passagem de 50 para 15 itens em uma lista de 65 e a pesquisa e edição de um ramal com prefixo.

A validação local usa dados sintéticos. CI remota, imagem, publicação, implantação e aceite na central real são etapas separadas.
