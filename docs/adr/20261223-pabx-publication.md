# Publicação explícita de cadastros do Control Desk

Decisão de 23/12/2026. A leitura anterior continua independente. O operador escolhe a unidade, preenche o formulário da central, revisa os valores e confirma o envio. Salvar um rascunho local ou importar dados continua sem efeitos na central.

## Alcance

No cartão PABX JRC, importar cadastros ou vincular filas primeiro. No cartão correspondente, usar **Publicar no PABX**. Escolher um registro da unidade ou criar onde a API permitir.

| Cartão | Operações disponíveis | Cuidados |
| --- | --- | --- |
| Ramais | Criar ou atualizar com tronco autorizado | Informar DDD e restrições. Internacional bloqueado. Sem troca de senha ou numeração. |
| Números | Redirecionar um DID existente | Somente destinos locais vinculados a ramal, fila, URA ou áudio. |
| Filas | Criar a partir de fila de voz ou atualizar vínculo autorizado | Informar a composição final. A API substitui a lista. Vincular a nova fila após confirmar o ID na central. |
| URA | Criar ou substituir o menu | Revisar todas as opções. O menu do provedor tem menos recursos que o editor de fluxos local. |
| Áudios | Criar anúncio ou música de espera, renomear | Arquivo privado WAV ou MP3 inspecionado. Atualizar o nome conserva o arquivo existente. |
| Horários | Criar ou editar expediente semanal | Um intervalo por grupo de dias. Sem conversão automática de feriados ou exceções. |

Não há exclusão, publicação em segundo plano ou execução de comandos arbitrários. Este fluxo não autoriza outros adaptadores nem substitui aprovações de rotas locais.

## Habilitação controlada

Manter a integração HTTPS e o mapeamento de tenant aprovados, bem como a seleção de leitura por `JRC_BRD_READ_ACCOUNT_ID`. A escrita vem desligada. Só depois de validar o contrato de cada recurso, configurar `JRC_BRD_PUBLISH_SCOPE` no servidor com valores verificados. Exemplo exclusivamente sintético

```json
{
  "account_id": 1,
  "integration_id": 31,
  "accountcode": "41",
  "url": "https://synthetic.example.test",
  "units": {
    "9": {
      "issuer_company_id": 77,
      "business_unit_id": 85,
      "resources": ["extensions", "numbers", "queues", "ivr", "audio", "hours"],
      "trunks": [5],
      "queues": [8]
    }
  }
}
```

As chaves das unidades são IDs locais. Usar os dois campos de cobertura, com valor nulo apenas se o campo correspondente estiver vazio na unidade. Troncos e filas usam IDs da central. Limitar o contrato aos recursos homologados. Nenhuma credencial pertence a essa configuração. Remover a variável de escrita bloqueia novas solicitações. Uma operação já enviada pode ter sido aplicada.

O operador precisa de administração, configuração e publicação, acesso integral e cobertura organizacional sem restrição. Bloqueios de módulo, criação e edição permanecem válidos. A revisão expira em cinco minutos e vincula o operador, o escopo, o formulário, o estado local e a leitura remota. Uma mudança entre a última consulta e a gravação ainda é possível em APIs sem precondição de versão. Coordenar edições concorrentes com a administração da central.

## Evidência e recuperação

A reserva persistente guarda o plano criptografado e registra a transição na auditoria da unidade. Cada envio usa a sessão verificada, sem reautenticação nem repetição automática. Verificar o histórico no mesmo cartão para consultar novamente sem escrever. Só a releitura compatível confirma os dados observáveis. O nome não atesta o conteúdo binário de um áudio nem o funcionamento de uma chamada. Listagens parciais e mensagens de validação podem deixar o resultado pendente. Nesse caso, interromper novas tentativas para o mesmo alvo e solicitar a conferência do provedor. Preservar o histórico na reversão da imagem. Reverter o aplicativo não desfaz mudanças da central.
