# Inventário da unidade JRC

Leitura estrutural do arquivo de referência do cadastro patrimonial. Nenhum registro real foi importado. As contagens abaixo são de linhas com dados em colunas identificadas, antes da revisão e da separação de equipamentos.

| Aba | Cabeçalho | Linhas | Categoria ou situação proposta |
| --- | ---: | ---: | --- |
| APARELHOS CELULAR | 1 | 45 | Celulares |
| NOTEBOOKS | 1 | 32 | Notebooks |
| ESTOQUE NOTEBOOK | 1 | 12 | Notebooks em estoque |
| CPU | 1 | 8 | Computadores e CPUs |
| MONITORES_iPAD | 1 | 23 | Monitores ou tablets, conforme o equipamento |
| ESTOQUE | 1 | 178 | Categoria indicada na coluna F, situação Em estoque |
| HEADSET | 1 | 19 | Headsets |
| TECLADO_MOUSE | 1 | 17 | Mouses, teclados e webcams separados |
| CARREGADOR DE CELULAR | 2 | 11 | Carregadores de celular |
| NOTEBOOK_MONITOR_CEL__INATIVO | 1 | 25 | Categoria indicada na coluna C, situação Inativo |
| **Total** | | **370** | |

## Mapeamento proposto

As letras identificam a coluna original. Crie campos na categoria quando o destino não estiver no cadastro geral. Identificadores como IMEI, série, patrimônio, GLPI, DID e chip usam texto para preservar zeros à esquerda presentes na origem. Confirme o responsável, o setor e a situação quando estiverem misturados no mesmo valor.

| Aba | Colunas e destinos |
| --- | --- |
| APARELHOS CELULAR | A GLPI → referência GLPI. B Status → revisar situação, localização ou responsável. C Aparelho → nome. D Valor → valor unitário. E Cor → cor. F IMEI → IMEI/série. G DID → DID. H Chip → chip. I Responsável → responsável. J Setor → setor. K Validado → validação. L Empresa → proprietária. M Gmail backup → endereço de backup, se válido. N Senha → excluída. O Termo → referência do termo. P Observação → observações. |
| NOTEBOOKS | A GLPI → referência GLPI. B Data da entrega → data de entrega. C Status → revisar situação. D Usuário TI → usuário de TI. E Usuário/responsável → responsável. F Setor de localização → setor/localização. G Fabricante → fabricante. H Tipo → tipo. I Processador → processador. J Memória → RAM. K IMEI/serial → número de série. L Armazenamento → armazenamento. M Modelo → nome/modelo. N Unidade → verificar se representa lote ou unidade organizacional. O Valor → valor unitário. P Termo → referência do termo. Q Observação → observações. |
| ESTOQUE NOTEBOOK | A Entrada → data de entrada. B NF → número da nota fiscal. C Fornecedor → fornecedor. D Saída → data de saída. E Status → revisar situação. F Categoria → confirmar Notebooks. G Quantidade → quantidade. H Descrição/modelo → nome/modelo. I Processador → processador. J IMEI/serial → série. K Memória → RAM. L Armazenamento → armazenamento. M Unidade → revisar. N Valor → valor unitário. O Gmail backup → endereço de backup, se válido. P Senha → excluída. Q Usuário/responsável → responsável. R Setor de localização → setor/localização. S Observação → observações. |
| CPU | A GLPI → referência GLPI. B Status → situação. C Usuário TI → usuário de TI. D Colaborador → responsável. E Setor → setor. F Modelo → nome/modelo. G ID dispositivo → identificação do dispositivo. H Valores → valor unitário. I Unidades → quantidade, se numérica. J Anotação → observações. |
| MONITORES_iPAD | A GLPI → referência GLPI. B Nº NF/data → referência fiscal composta para revisão. C Data da entrega → data de entrega. D Status → revisar situação. E Usuário → responsável. F Setor → setor. G Modelo → nome/modelo. H SN → número de série. I Valores → valor unitário. J Unidades → quantidade, se numérica. K Anotação → observações. |
| ESTOQUE | A Entrada → data de entrada. B NF → número da nota fiscal. C Fornecedor → fornecedor. D Saída → data de saída. E Status → situação. F Categoria → categoria. G Quantidade → quantidade. H Descrição/modelo → nome/modelo. I Processador → processador. J IMEI/serial → série. K Memória → RAM. L Armazenamento → armazenamento. M Unidade → revisar. N Valor → valor unitário. O DID/chip → referência composta. P Gmail backup → endereço de backup, se válido. Q Senha → excluída. R Usuário/responsável → responsável. S Setor de localização → setor/localização. T Observação → observações. |
| HEADSET | A GLPI → referência GLPI. B Status → situação. C Usuário → responsável. D Setor → setor. E Modelo → nome/modelo. F Valor → valor unitário. |
| TECLADO_MOUSE | A GLPI, B Status, C Usuário e D Setor → dados compartilhados quando confirmados. E Mouse e F Valor → mouse. G Teclado e H Valor → teclado. I Web can e J Valor → webcam. |
| CARREGADOR DE CELULAR | A Quantidade → quantidade. B Colaborador → responsável. C Descrição → nome/descrição. D Obs → observações. |
| NOTEBOOK_MONITOR_CEL__INATIVO | A GLPI → referência GLPI. B Status → revisar situação. C Categoria → categoria. D Modelo → nome/modelo. E Valor → valor unitário. F Cor → cor. G IMEI → IMEI/série. H DID → DID. I Chip → chip. J Responsável → responsável. K Setor → setor. L Validado → validação. M Empresa → proprietária. N Gmail backup → endereço de backup, se válido. O Senha → excluída. P Observação → observações. |

Colunas sem título devem permanecer fora da importação automática. Três abas têm linhas formatadas que chegam perto de um milhão. As contagens ignoram essas linhas quando vazias.

## Exclusões

- PLAUD, MAQUINA DE CARTÃO e CONSERTO JNA.
- PILHA REC. ELGIN AA 270, PILHA REC. AVANTUSE AAA 1000 MA, PILHA REC.GLACIER AA 4700 MAH, PILHA REC. POTENCY AA 4700 e PILHA REC. GLACIER AAA 2700.
- CARREGADOR DE PILHAR, TROCA DE PILHA GOPURE e TROCA DE PILHA RECEPÇÃO.
- Colunas de senha nas quatro abas em que foram identificadas.

## Pontos de revisão

A triagem encontrou **46 grupos com possíveis duplicidades**, cobrindo **98 linhas distintas**, por coincidência de identificador ou referência GLPI. A coincidência exige revisão e não confirma que os registros representam o mesmo item.

- Comparar **ESTOQUE NOTEBOOK** com **ESTOQUE**. Um código patrimonial ou serial repetido é sinal para revisão. Um modelo repetido por si só pode representar vários equipamentos.
- Preservar o valor associado a cada tipo de periférico em **TECLADO_MOUSE**. Conferir linhas com apenas um valor e descrição incompleta.
- Separar tablets dos monitores e classificar equipamento inativo pela categoria original. Não inferir categoria ou responsável a partir de uma sigla ambígua.
- Confirmar se valores são unitários antes de calcular o patrimônio. Conferir datas em texto, datas seriais do Excel e campos fiscais compostos.
- Conferir ativos existentes antes da primeira confirmação. Os dois monitores atuais permanecem cadastrados.

## Homologação e atualização

1. Aplicar as migrações de categorias e lotes em uma base de homologação antes de iniciar a aplicação dessa branch. Antes de usar a migração em qualquer outro ambiente, preservar um backup da base.
2. Em **Service Desk → Ativos e equipamentos**, selecionar a unidade e testar **Nova categoria**. Criar Impressoras e cadastrar um campo de seleção com as opções Laser, Jato de tinta e Térmica. Criar um equipamento de teste, selecionar a categoria e conferir o campo na ficha e na exportação.
3. Em **Importar Excel ou CSV**, carregar o arquivo, escolher as abas, revisar cada coluna e usar **Revisar mapeamento**. Conferir categorias, quantidades, descartes e indícios de duplicidade. Para um teste real de gravação, usar um arquivo pequeno de dados fictícios.
4. Confirmar apenas depois de aprovar os resultados da revisão. Conferir o histórico de importações. A reversão arquiva somente equipamentos intocados e sem vínculos e mantém os registros e a auditoria.

Limites atuais do importador por arquivo. Até 20 MB comprimidos, 100 MB por aba descompactada, 320 MB descompactados no total, 150 colunas e 2.000 linhas com dados. As fórmulas da origem ficam fora da importação. Os administradores podem definir até 100 campos por categoria e até 100 opções por campo de seleção.

### Verificações adicionais

- Em **Configurar campos**, adicione um vínculo com usuário, empresa, equipe ou unidade. Informe o ID do registro autorizado. Quando o campo for de usuário, use o ID do vínculo da pessoa na conta. Teste também um ID de outra conta e confirme que a gravação é recusada.
- Em **Regras de mudança de situação**, selecione uma situação atual e habilite a restrição. Uma lista vazia bloqueia a saída daquela situação. Teste uma transição permitida e uma recusada.
- Crie um campo **Anexo**, salve o equipamento e abra sua ficha para enviar um arquivo fictício. O botão de download só aparece depois da verificação. A homologação precisa de armazenamento de anexos e de ClamAV configurado pelo socket `JRC_SD_CLAMAV_SOCKET`.
- Depois de confirmar um lote, carregue outro arquivo com o mesmo nome de aba e os mesmos cabeçalhos. A unidade reaproveita o último mapeamento compatível entre os 30 lotes mais recentes que não foram revertidos. Revise antes de confirmar o novo lote.
