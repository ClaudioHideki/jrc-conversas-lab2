# Matriz individual de acesso aos módulos

A Figura 11 reúne o perfil, as permissões herdadas da equipe e as escolhas individuais do agente. A versão anterior tinha somente concessões individuais de telefonia. O editor reutiliza o vínculo da conta e a revisão obrigatória da operação. Esta etapa atende aos agentes da conta 1.

Cada bloqueio individual restringe as operações que o módulo já autorizava. Remover um bloqueio preserva a elegibilidade, o perfil, as caixas, a carteira, a empresa e as unidades que o módulo exige. O controle de Projetos altera o campo nativo de habilitação. Escuta, download, aprovação e publicação continuam independentes. Os administradores sem poder de delegação consultam os dados permitidos. Não se aceitam mudanças no próprio vínculo nem em administradores por meio da nova matriz.

Os limites são gravados no vínculo em uma coluna JSONB aditiva. A alteração passa pela transação de autoridade, com nova leitura do responsável, revisão do alvo e registro de autoria no mesmo banco. O valor inicial vazio preserva os acessos existentes. A interface distingue uma ação não aplicável da autorização condicionada ao perfil.

As verificações cobrem edição e revisão na interface, negação pela API, isolamento, concorrência e separação das gravações. Uma versão anterior da aplicação não interpreta a nova coluna. Antes de um rollback operacional, revisar bloqueios ativos e manter as restrições necessárias nas permissões nativas.
