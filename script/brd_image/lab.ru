require '/app/config/environment'
prefix = "jrc-bo-candidate-#{ENV.fetch('GITHUB_RUN_ID')}-1"
raise unless Rails.env.production? && ENV['RUNNER_ENVIRONMENT'] == 'github-hosted' && ENV['GITHUB_ACTIONS']=='true'
raise unless ENV['POSTGRES_HOST'] == "#{prefix}-pg" && ENV['REDIS_URL']=="redis://#{prefix}-redis:6379/15"
raise unless ActiveRecord::Base.connection.current_database=='backoffice_candidate_smoke_test'
raise unless File.read('/app/.git_sha').strip==ENV.fetch('CANDIDATE_SHA')
raise if ENV['SUPABASE_URL'].present? || ENV['OPENAI_API_KEY'].present? || ENV['DATABASE_URL'].present?
# Only the HTTP transport of the test provider is replaced.
module LabExchange
  def exchange(method, path, payload = nil, **options)
    raise unless @settings.data.fetch('base_url') == 'https://fixture.example.test'
    rows = Array.new(40) { |i| { id: i + 1, accountcode: 41, name: "41#{1100+i}", alias: "Ramal #{1100+i}", web: i < 37, ativo: true } }
    rows.first[:tronco] = '4'
    page = ->(items) { { current_page: 1, last_page: 1, per_page: 50, total: items.length, data: items } }
    labels = ['Atendimento', 'Suporte sintético', 'Comercial', 'Financeiro', 'Cadastro', 'Qualidade', 'Relacionamento', 'Projetos', 'Entrega', 'Retenção']
    queues = labels.each_with_index.map { |label,i| {id: 7+i, accountcode: 41, name: "41#{i+1}", qId: (6001+i).to_s,
        descricao: "#{label} (0800 000 0000)", membros: i.zero? ? [{ramal: rows.first, penalty: 2, paused: false}] : []} }
    data = case [method,path]
           when [:post, '/api/v1/auth/login']
             if is_a?(Pabx::BrdOperatorClient)
               index = %w[operacao laboperator delegada quarto].map { |name| "#{name}@example.test" }.index(payload.fetch(:email))
               raise 'invalid fixture login' unless index && payload[:password] == ENV.fetch('LAB_OPERATOR_PASSWORD') && payload[:two_factor_code] == '001234'
               {user:{id:171+index,email:payload[:email]},token:"lab-personal-#{index}-#{SecureRandom.hex}"}
             else
               { token: SecureRandom.hex }
             end
           when [:get, '/api/v1/auth/2fa/status'], [:get, '/api/v1/admin/alias/41']
             raise 'unexpected simulated identity' unless is_a?(Pabx::BrdOperatorClient) && options[:token].to_s.start_with?('lab-personal-')
             path.end_with?('/status') ? {enabled:true} : []
           when [:get, '/api/v1/admin/dashboard-extension']
             { status: 'success', filters: {accountcode: 41}, summary: {totalCalls: 1, establishedCalls: 1, totalChannels: 2},
               statusMap: rows.to_h { |r| [r[:name], r[:id] < 6 ? 'FREE' : 'UNREGISTERED'] }.merge(8.times.to_h { |i| ["41990#{i}", 'FREE'] }), extensionsInCall: [] }
           when [:get, '/api/v1/admin/ramais'] then { ramais: page.call(rows), status: {} }
           when [:get, '/api/v1/admin/filas'] then page.call(queues)
           when [:get, '/api/v1/admin/times']
             [{id: 4, accountcode: 41, nome: 'Horário de verão'}, {id: 5, accountcode: 41, nome: 'Atendimento geral'}]
           when [:get, '/api/v1/admin/grupos-customizados']
             [{id: 3, accountcode: 41, name: 'Fora de horário'}, {id: 5, accountcode: 41, name: 'Distribuição regional'}]
           when [:post, '/api/v1/admin/dashboard-queue/search'] then {}
           when [:get, '/api/v1/admin/dashboard-queue'] then { status: 'success', queues: queues.map { |r| r.slice(:id,:accountcode,:name) } }
           when [:get, '/api/v1/admin/audios']
             [{ id: 2, accountcode: 41, alias: 'Saudação sintética', type: 'wav' }]
           when [:get, '/api/v1/admin/expediente']
             [{ id: 4, accountcode: 41, nome: 'Expediente sintético' }]
           when [:get, '/api/v1/admin/expediente/4']
             { success: true, data: { grupo: {id: 4, nome: 'Expediente sintético'}, sabado: nil, domingo: nil,
               semana: { dias: '1,2,3,4,5', hour_ini: '08:00:00', hour_fin: '17:00:00' } } }
           when [:get, '/api/v1/admin/uras']
             [{ id: 3, accountcode: 41, nome: 'Menu principal', audio_id: 2, timeout: 5, repeticao: 2, ddr: 0,
                opcoes: [{opcao:1,redir:'Q',via:'QUEUE',destino:{id:7,tipo:'Grupo de ramais'}},
                         {opcao:2,redir:'R',via:'SIP',destino:{id:3,tipo:'Ramal'}},
                         {opcao:9,redir:'F',via:'FUCAOINTERNA',destino:{tipo:'Funcao interna'},forward_num:'hangup'}] }]
           when [:get, '/api/v1/admin/blacklist']
             [{ id: 1, accountcode: 41, numero: '11999991111', secret: 'test-discard-this' }]
           when [:get, '/api/v1/admin/ramais/web/3']
             {data: {id: 3, accountcode: 41, web: 'N', webrtc: 'normal', pass_web: 'test-redact-this'}}
           when [:get, '/api/v1/dids']
             [{ id: 2, accountcode: 41, did: '559999999991', obs: 'Linha de teste', via: 'T', forward_alias: 4 }]
           else raise Pabx::Error, 'INVALID_REQUEST'
           end
    { status: 200, content_type: 'application/json', body: data.to_json }
  end
end
Pabx::Client.prepend(LabExchange)
run Rails.application
