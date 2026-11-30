# Control Desk — continuidade em ambiente separado, 30/11/2026

## Entrega e limite

O usuário autorizou continuar em outro ambiente para incorporar as mudanças depois. Foi criado um worktree Linux e a branch **local** `codex/call-center-parallel-20261130`, a partir de `c64edc26da5002a6f9afb7152fcbc33653e45050`. A correção funcional deste pacote está no commit `678ba196a1dcd615f716793abb5d4ce24e5e465a`.

A tentativa de criar a árvore no GitHub foi recusada com `403 Resource not accessible by integration`. Nenhum commit ou branch remota foi publicado por esta retomada; nenhuma CI foi disparada. O bundle incremental e os patches entregues permitem transportar os commits locais para revisão posterior.

## Evidência da candidata anterior

A [CI 46179972692](https://github.com/ClaudioHideki/jrc-conversas-lab2/actions/runs/46179972692), correspondente à base `c64edc26`, terminou em **failure**, em 28/11/2026 às 20:14:53 UTC. O checkpoint de pausa registrava corretamente o estado anterior, ainda em execução.

O job `141087083236` falhou ao carregar os módulos dos testes Chrome, antes de executar os cenários:

```text
ReferenceError: exports is not defined in ES module scope
at call-center-native-child-failure.mjs:3:23
at call-center-recording-relationship-native.mjs:1:1
at call-center-recordings-native.spec.ts:2:1
```

O artefato `15279800320` possui 1.152.775 bytes e SHA-256 `8ae7b083dee96080cb8dc0ca64d68f693a48f5e518781f53e2d8aa5b34e07a19`; tamanho, hash e integridade ZIP foram conferidos. O relatório Chrome contém zero suítes e o erro de carregamento. Zero casos reprovados nesse relatório não representa aprovação.

O relatório Rails principal da base contém 3.646 exemplos aprovados; o relatório Vue contém 2.452 aprovados. Essas contagens descrevem esses relatórios da base, não um total Rails consolidado nem a aprovação deste novo commit.

## Correção isolada

Arquivo: `tests/playwright/tests/e2e/ui/call-center-native-child-failure.mjs`.

O helper passa a criar seu resolvedor com `createRequire(path.resolve('package.json'))`. Isso evita `import.meta.url` no caminho que o carregador Playwright transforma ao importar o helper a partir de um spec TypeScript. O resolvedor continua procurando `source-map-js` pela dependência PostCSS existente. O projeto já usa a resolução a partir da raiz em `script/jrc_vite_build.mjs`; a execução nativa desta suíte usa essa raiz.

Foram alteradas somente duas linhas e removidas quatro. A coleta de erros, o mapeamento de fontes, a filtragem dos valores privados e o tratamento de falhas dos diagnósticos foram preservados. Workflows, migrations, SQLs, manifests de dependências, locks e cenários funcionais não foram alterados.

| Verificação direcionada | Resultado | Limite |
| --- | --- | --- |
| Importação antes da correção | Reproduziu `exports is not defined in ES module scope` | Mesma falha de carregamento da CI |
| Importação depois da correção | 1 caso aprovado | Verifica importação das duas funções; não inicia navegador |
| Coleta da configuração nativa completa | 304 casos descobertos, zero erros; 76 por projeto | `--list`: os casos não foram executados |
| Diagnóstico com página simulada | Mapeamento correto, ausência de mapa tratada, segredo ocultado e query removida | Sem captura real ou aceite visual |
| Integridade da matriz | Os 25 arquivos coincidem com o checkpoint fornecido | Nenhum dos 554 IDs foi promovido |

Versões usadas na verificação final: Node 24.22.3, Playwright 1.59.1, PostCSS 8.5.23 e `source-map-js` 1.2.1. As dependências do probe foram instaladas em pasta temporária ignorada; os arquivos de dependências do produto permaneceram iguais.

O diagnóstico simulado preserva explicitamente `synthetic: true` e `accepted: false`. Ele verifica a posição original no mapa de fontes, a marcação de mapa ausente, a exclusão de origem externa e a ausência de conteúdo de corpo, headers e query nos registros. Não foi produzido aceite de screenshot.

### Hashes da verificação

| Objeto | SHA-256 |
| --- | --- |
| Helper original | `261af74c10cd30b7b17bd1bc3520809ec5b673e95f349fa1012cc6dae63bb4d1` |
| Helper corrigido | `0cc2bccc970ffff2202f22276de26cebb4025fc92ccae87d3d316e8eba29d715` |
| Relatório do probe final | `a6730ea2f4835b90d1da9d0fe6b1e21e2d9bbc206b3a1864f2594d610d30424d` |
| Relatório da coleta final | `7db1361137d61d042f6161732ca9a05cfa4d28536b4b1fbbbfd1ca26250cc7e3` |
| Diagnóstico simulado final | `43248d697cd659b8d919b556acca6a517522e7ca8694de6a68e36356681b8265` |

## Trabalho reservado ao ambiente original

O arquivo de continuidade fornecido tem SHA-256 `71bb605e116ba760d814085b9c90b0785a8c9df6931521086c8b0c025235f448`. Os 63 arquivos de preparação de notificações ficam em `native-permissions/ending-native-owner-notifications-next` no diretório de controle Windows e estão fora desta entrega. O JSON contém hashes e referências, não os bytes preparados; não é possível reconstruir fielmente o rascunho só a partir desse inventário.

Se essa frente for transferida para este ambiente, fornecer o conteúdo por ZIP ou por um commit separado, acompanhado do inventário atual. Os 77 exemplos nativos e 67 Vue preparados não recebem aceite desta correção.

Preservar a decisão de avisos configuráveis somente para pausas, com ACW inalterado. Notificações continuam exigindo responsável nativo atual, permissões atuais de remetente e destinatário e recibo independente, sem repetir o efeito nativo nem reativar pendências bloqueadas. A RAM permanece indicativa, sem reintroduzir o bloqueio obrigatório de 1,5 GiB.

## Integração posterior

1. Ler o JSON de continuidade e consultar novamente a branch e as execuções GitHub. Se a branch original avançou, preservar os commits novos; a base deste pacote é histórica.
2. Importar o bundle ou os patches em um checkout/worktree separado. O bundle é incremental e exige a base `c64edc26da5002a6f9afb7152fcbc33653e45050` no repositório receptor.
3. Revisar primeiro o delta de `678ba196a1dcd615f716793abb5d4ce24e5e465a` contra o arquivo atual. Incorporar apenas esse delta pelo mecanismo de overlay/checkpoint já adotado. Havendo mudança posterior no arquivo, resolver o conteúdo preservando os ajustes de ambas as frentes.
4. Incorporar a documentação separadamente. Mesclar as entradas novas de `TASKS.md` e `ROADMAP.md`; não substituir os documentos completos se tiverem evoluído.
5. Não aplicar no checkout Windows protegido em `b77ffe55c9d7bc93a904f9cabb88453b6eb1eb5f`, nem substituir toda a árvore do overlay. Conferir os três arquivos originais e os 63 arquivos de preparação antes e depois; alterações legítimas posteriores ao JSON devem ser preservadas e registradas.
6. Executar os gates aplicáveis na CI existente após integrar a correção, sem execução concorrente e sem reduzir cenários, timeouts ou critérios. Conferir os relatórios e capturas do novo SHA antes do aceite.

Esta entrega corrige um bloqueio de carregamento dos testes. Não conclui as 23 figuras, as notificações ou os 304 fluxos Chrome. A main, o ambiente Windows, produção, Docker, WSL e o servidor 5379 não foram alterados. Sem merge, publicação de imagem, deploy ou comandos ao PABX.
