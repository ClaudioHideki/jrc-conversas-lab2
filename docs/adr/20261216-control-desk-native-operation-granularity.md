# Granularidade nativa na matriz de permissões do Control Desk

Data: 16/12/2026. Decisão funcional aprovada pelo usuário.

A figura 11 reúne operações por módulo. Alguns módulos nativos possuem somente o direito agregado Gerenciar. A matriz deve preservar esse catálogo e indicar as operações sem direito independente como indisponíveis; não deve criar permissões artificiais de criar, editar ou excluir nem converter o direito agregado em novas concessões.

A implementação existente em `NativeRolePermissions.vue` e `nativeRoleActions.js` já segue essa regra. A legenda explica o alcance nativo de Gerenciar, as células sem controle próprio mostram o marcador de indisponibilidade e cada seleção conserva a identidade original do direito. Direitos armazenados que não estejam disponíveis para uma nova seleção permanecem visíveis e preservados.

O backend continua responsável por revalidar o operador, a permissão, a feature, o escopo e a revisão atual em cada alteração. Esta decisão não altera usuários, perfis, heranças, alçadas, permissões efetivas nem regras dos módulos de origem.

Referências: dois Word complementares do Control Desk; critérios D1-P0144-C01, D2-P0244-C01 e D2-P0245-C03 da matriz única. Os testes nativos existentes de `NativeRoleEditor.spec.js` verificam a apresentação das operações sem dividir direitos agregados. A decisão resolve a interpretação de granularidade; não representa aceite integral da figura ou de comandos externos do PABX.
