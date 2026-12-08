# Cadastro de ativos, SLA e telas de aprovação

- **Status** Proposta
- **Data** 2026-12-08

## Contexto

O inventário já guardava número de série, fabricante e localização. O SLA observado exibia médias em segundos. Os formulários de proposta e as listas e ações de aprovação exigiam espaço para informações secundárias.

## Decisão

O inventário usa os atributos do recurso operacional existente. Campos opcionais de cadastro integram a edição, a consulta e o CSV. A busca inclui patrimônio, modelo e hostname. Edições por clientes que ainda enviam somente os campos antigos conservam os atributos de cadastro adicionados.

O cálculo do SLA e as respostas da API conservam a unidade de origem. O painel observado e seu CSV convertem somente as três médias para minutos.

A proposta usa os controles atuais de produto, quantidade, preço e desconto. Os dados históricos de gratuidade e as regras comerciais continuam disponíveis para o cálculo e a auditoria de propostas existentes.

A Central de Aprovações compacta indicadores e filtros, lista solicitações e regras em tabelas e abre o fluxo atual de solicitação em um diálogo. As permissões, recursos autorizados e tipos de solicitação vêm dos mecanismos existentes.

## Validação local

Passaram 24 exemplos Rails de inventário, exportação e vínculos e 239 testes Vue de Aprovações, Service Desk e Propostas. No Chrome, a listagem, as regras e o envio simulado da janela de aprovação passaram em desktop e mobile. A validação usou respostas e registros sintéticos.
