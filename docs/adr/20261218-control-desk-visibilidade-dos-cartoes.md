# Visibilidade dos cartões do Control Desk

Decisão de 18 de dezembro de 2026

O painel usava a lista de áreas autorizadas também como catálogo. Por isso um administrador com os direitos básicos via oito dos quinze cartões e precisava de poderes adicionais para conhecer os outros sete.

A conta 1 usa o catálogo da própria tela para o vínculo de administrador após obter a resposta da mesma conta. A grade conserva nomes, ordem, ícones e descrições. Quando o servidor omite uma área, a tela mostra apenas informação estática com um cadeado. O cartão não cria link, contador nem chamada de dados. A seleção de seção continua baseada exclusivamente na lista original do servidor.

A regra exige acesso prévio ao Control Desk. As demais contas e papéis mantêm o comportamento atual. A troca de conta, usuário ou perfil invalida a resposta em andamento. Nenhum direito é concedido e a autorização do servidor continua obrigatória.

O teste ControlDeskPage.spec.js verifica a grade, os links, a rota forçada, as mudanças de contexto e as falhas de carregamento. A validação de imagem ocorre em infraestrutura isolada. O aceite operacional depende de implantação autorizada em separado.
