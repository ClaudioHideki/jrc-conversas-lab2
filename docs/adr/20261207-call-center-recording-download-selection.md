# Download de gravações selecionadas

A figura 17 prevê seleção e download com autorização por gravação. A implementação reutiliza o leitor privado, os vínculos nativos e o direito independente de download. Não cria catálogo, armazenamento ou operação de fornecedor paralelos.

A seleção é restrita à página e exige revisão explícita. O ZIP transitório é limitado tecnicamente a 20 gravações e 40 MiB de áudio. Todas as origens são autorizadas antes da leitura; I/O e compressão não mantêm o mutex da conta. A entrega exige nova autorização e identidade de todas as origens, seguida dos recibos independentes numa transação. Qualquer falha impede a entrega parcial. Os originais permanecem intactos.

Os limites são de memória e transporte, sem representar política comercial, retenção ou capacidade homologada do PABX. O cliente verifica conta, seleção e checksum, invalida respostas antigas e impede submissões simultâneas. Os testes do gateway sintético não representam homologação externa. Referência: [candidata e evidências pendentes](../jrc_contact_center/recording_archive_candidate_20261207.json).
