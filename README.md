# Backup — Projeto Agendamento (Ateliê Aurora)

## Projeto Supabase
- Nome: Agendamento
- Project ID / ref: zfsyercnjiaieofypazx
- URL da API: https://zfsyercnjiaieofypazx.supabase.co
- Região: sa-east-1
- Data do backup: 2026-12-20

## Tabelas criadas (schema public)
- `agendamento_servicos` — id (uuid PK), nome (text), duracao_min (int), ativo (bool), created_at (timestamptz). Seed com 3 serviços ativos.
- `agendamento_agendamentos` — id (uuid PK), servico_id (FK → agendamento_servicos), servico_nome (text snapshot), cliente_nome (text), cliente_telefone (text), data (date), horario_inicio (time), duracao_min (int), status (text, default 'pendente'), codigo_acompanhamento (uuid único), observacoes (text), created_at (timestamptz).
- `agendamento_horarios_ocupados` — view pública com data, início, duração e serviço dos horários ativos (sem dados pessoais).
- `agendamento_datas_bloqueadas` — folgas administradas pela equipe; a view pública correspondente revela somente a data.

## Índice de anti-duplicidade
- Um gatilho no banco valida expediente, dia aberto, folgas, duração total do serviço e sobreposição entre horários ativos. Uma trava transacional por data impede que pedidos simultâneos reservem intervalos conflitantes.

## Segurança (RLS)
- RLS habilitado em ambas as tabelas.
- `anon` lê `agendamento_servicos` (todos os campos) e `agendamento_horarios_ocupados` (apenas ocupados, sem dados pessoais).
- Somente usuários autenticados com perfil salvo podem agendar serviços ativos; clientes veem apenas os próprios pedidos e não podem alterar status.
- A equipe administrativa autenticada pode consultar todos os pedidos e atualizar seus status; o painel verifica uma lista explícita de administradores.

## Front-end
- `index.html` — página com calendário público. O link de conta no cabeçalho mostra o e-mail conectado e abre `minha-conta.html`; sem sessão, leva a `login.html`. Para enviar pedido, o cliente precisa entrar e ter nome e WhatsApp salvos. Usa apenas URL + chave publishable/anon no navegador (nunca service_role).
- `login.html` — tela única para entrar ou criar conta, tanto para clientes quanto para administradores. O acesso permanece salvo no navegador até a pessoa sair e, depois do login, abre a área de conta.
- `minha-conta.html` — perfil do cliente, lista privada de agendamentos e opção para sair. Exige nome e sobrenome e formata o WhatsApp enquanto a pessoa digita. Exibe o botão “Painel admin” somente quando `agendamento_is_admin()` confirma a permissão da conta.
- `admin.html` — painel administrativo com páginas `?page=identidade`, `?page=servicos`, `?page=disponibilidade`, `?page=administradores` e `?page=agendamentos`. Reutiliza a sessão Auth; o banco confirma o acesso admin. Permite configurar identidade, WhatsApp de suporte, expediente, dias atendidos, intervalos, folgas e serviços. A área de administradores concede e revoga permissões sem apagar contas. A lista de agendamentos tem filtros, busca, ordenação, alteração de status e CSV correspondente aos registros visíveis.
- `branding.js` — carrega a identidade pública configurada no painel em todas as páginas; sem configuração, mantém “Ateliê Aurora” e a inicial como padrão. A logo aceita PNG, JPG ou WebP, é reduzida no navegador e fica limitada a 220 KB no formato enviado ao banco.
- Novos pedidos entram como `pendente`; o horário fica reservado até a equipe aprovar ou cancelar no painel admin.
- Pedidos antigos podem ser vinculados à conta com o código de acompanhamento. Os novos pedidos são associados à conta conectada e acompanhados na área privada.
- A exportação CSV respeita os filtros de período, status e busca atualmente aplicados no painel.
- A tela de login permite solicitar redefinição de senha por e-mail, com retorno a `login.html?redefinir=1`.
- O WhatsApp é opcional e serve somente para suporte. Sem um telefone válido configurado no painel, o link não é mostrado.
- O calendário usa o expediente e as folgas do banco, considera a duração de cada serviço e mostra apenas horários em que o atendimento inteiro cabe. Ele pode ser navegado com as setas; Home/End movem ao começo/fim da semana e PageUp/PageDown mudam o mês. Padrões: segunda a sábado, 09:00–18:00, sábado até 14:00 e início de atendimento a cada 60 minutos.
- `styles.css` — design system aprovado (creme, blush, vinho, dourado, Playfair Display / DM Sans), responsivo.

## Primeiro usuário admin (Supabase Auth)
A migração `supabase/migrations/20261220204738_local_customer_accounts.sql` cria uma lista explícita de administradores. Ela preserva somente a conta administrativa existente, identificada pelo UUID conferido no projeto, e não promove os novos cadastros de clientes. O painel exige essa permissão e a política do banco não trata todo usuário autenticado como administrador.

Administradores podem gerenciar acessos na página `admin.html?page=administradores`. A conta existente pode receber acesso pelo e-mail; para novas contas, o painel envia um convite e atribui o acesso após a confirmação. O convite depende do provedor de e-mail e dos URLs de redirecionamento configurados em Authentication. O banco bloqueia a remoção do último administrador. Convites são enviados somente após confirmação explícita na página. A Edge Function também valida a sessão e a permissão do administrador antes de usar a chave de serviço no servidor.

`supabase/migrations/20261220223100_admin_user_management.sql` instala as rotinas de listagem, concessão e revogação, com verificação de permissão no banco. `supabase/functions/invite-admin/index.ts` envia convites usando a chave secreta disponível no ambiente da Edge Function; nenhuma chave secreta fica no navegador. Não há credenciais de teste neste repositório.

## Conta local e área do cliente
O cliente cria uma conta com e-mail e senha no próprio site, usando Supabase Auth, e precisa estar autenticado para enviar uma reserva. A sessão fica salva neste navegador e é renovada automaticamente; a pessoa continua conectada ao reabrir o site até escolher “Sair” ou limpar os dados do navegador. O perfil `agendamento_cliente_perfis` fica relacionado por `user_id` ao `auth.uid()`. Após entrar, informa nome completo e WhatsApp uma vez em `minha-conta.html`; esses dados são reutilizados ao solicitar novos horários. Os pedidos continuam `pendente` até aprovação manual. Visitantes ainda podem ver o calendário, mas não conseguem enviar um pedido sem entrar.

Pedidos novos são vinculados automaticamente à conta conectada. Pedidos criados antes da criação da conta não são associados automaticamente. O status dos pedidos é consultado depois de entrar, em `minha-conta.html`; a página inicial mostra apenas o e-mail conectado no cabeçalho.

### Configuração necessária antes de testar
1. No Supabase do projeto Agendamento, confirme que o provedor de e-mail está ativo em Authentication > Providers > Email. Se a confirmação de e-mail estiver ativa, o cliente precisará confirmar o link enviado antes do primeiro acesso.
2. Em Authentication > URL Configuration, defina `https://darkphanton0.github.io/agendamento-online/` como Site URL e permita essa URL e `http://127.0.0.1:8094/` em Redirect URLs. Permita também `https://darkphanton0.github.io/agendamento-online/login.html?redefinir=1` e `http://127.0.0.1:8094/login.html?redefinir=1` para a redefinição. O envio depende do provedor de e-mail/SMTP e do modelo de recuperação do Supabase.
3. A migração `supabase/migrations/20261220233000_schedule_settings_and_overlap_protection.sql` adiciona configurações de expediente, telefone e folgas, atualiza a view pública de horários sem dados pessoais e valida as novas reservas no banco. Para aplicar manualmente em outra instalação, use na raiz do repositório:

```sh
supabase link --project-ref zfsyercnjiaieofypazx
supabase db push
```

O esquema inicial foi criado diretamente no Supabase e não está incluído nessa pasta; as migrações locais documentam alterações posteriores, mas não recriam sozinhas um banco novo.

Uma leitura somente de contagens encontrou dois pares de agendamentos ativos com intervalos sobrepostos. Para não alterar reservas reais, a nova migração não corrige esses pares; depois de aplicada, ela impede novas sobreposições e alterações que reativem intervalos conflitantes. A equipe pode revisar os casos existentes no painel.

Para executar os testes focados de intervalos no navegador, abra `/tests/schedule-rules.test.html` pela prévia local. As políticas e gatilhos no banco dependem da migração remota e não foram alterados durante esta etapa.

## Conteúdo do ZIP
Pasta do projeto web em `C:/Users/geanp/OpenBot/Agents/agent-33176760-b654-44b8-945f-5ee4e668e31e/agendamento/` com todos os arquivos finais (html, css, config público).

Não inclui segredos: nenhuma service_role nem chave privada. A chave publishable/anon pública do front permanece como já está no site.
