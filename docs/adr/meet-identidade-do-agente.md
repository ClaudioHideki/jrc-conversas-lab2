# JRC Meet na aba Vídeo Conferência

A aba usa a sessão do JRConversa. O Rails confirma a associação à conta e assina uma chamada ao JRC Meet com o ID e o nome do agente autenticado. O Meet associa a sala à conta e ao ID estável do agente. Ao iniciar a reunião, emite uma credencial de moderador para essa identidade. A entrada abre em nova guia. O agente usa a mesma sessão do JRConversa durante todo o fluxo e pode continuar atendendo na guia original.

Criar uma sala só prepara o convite. Cada sala tem um PIN configurado pelo agente e pode aguardar o moderador ou permitir entrada antecipada. O PIN permanece disponível para copiar junto ao link enquanto a tela está aberta e fica armazenado no Meet como hash. Depois de recarregar, a lista recupera o link e o agente compartilha o PIN que definiu. O botão apenas copia o convite. O envio é feito pelo agente no canal escolhido.

## Configuração

- No JRConversa, configurar JRC_MEET_ACCOUNT_ID, JRC_MEET_ORIGIN e JRC_MEET_SERVICE_SECRET. A origem é a URL HTTPS do portal Meet.
- No JRC Meet, configurar JRCONVERSA_ACCOUNT_ID, JRCONVERSA_ORGANIZATION_SLUG e o mesmo JRC_MEET_SERVICE_SECRET. A organização deve existir e o número da conta precisa corresponder em ambos os serviços.
- Atualizar o Meet antes de ativar a integração no JRConversa. A alteração na restrição de contexto do banco preserva as salas existentes.
- Manter o segredo nos ambientes protegidos dos serviços. O navegador usa somente a API autenticada do JRConversa.
- A autorização resulta da associação do agente à conta do JRConversa. Essa identidade vale para a reunião e não concede acesso ao painel administrativo independente do Meet.
