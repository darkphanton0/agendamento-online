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
- `agendamento_horarios_ocupados` — view que expõe apenas `data`, `horario_inicio` e `servico_id` (sem dados pessoais do cliente).

## Índice de anti-duplicidade
- `agendamento_agendamentos_slot_ativo_unico` — índice único em (servico_id, data, horario_inicio) onde status in ('pendente', 'confirmado', 'agendado'), impedindo solicitações ou agendamentos ativos duplicados no mesmo slot.

## Segurança (RLS)
- RLS habilitado em ambas as tabelas.
- `anon` lê `agendamento_servicos` (todos os campos) e `agendamento_horarios_ocupados` (apenas ocupados, sem dados pessoais).
- Somente usuários autenticados com perfil salvo podem agendar serviços ativos; clientes veem apenas os próprios pedidos e não podem alterar status.
- A equipe administrativa autenticada pode consultar todos os pedidos e atualizar seus status; o painel verifica uma lista explícita de administradores.

## Front-end
- `index.html` — página com calendário público. O link de conta no cabeçalho mostra o e-mail conectado e abre `minha-conta.html`; sem sessão, leva a `login.html`. Para enviar pedido, o cliente precisa entrar e ter nome e WhatsApp salvos. Usa apenas URL + chave publishable/anon no navegador (nunca service_role).
- `login.html` — tela única para entrar ou criar conta, tanto para clientes quanto para administradores. O acesso permanece salvo no navegador até a pessoa sair e, depois do login, abre a área de conta.
- `minha-conta.html` — perfil do cliente, lista privada de agendamentos e opção para sair. Exige nome e sobrenome e formata o WhatsApp enquanto a pessoa digita. Exibe o botão “Painel admin” somente quando `agendamento_is_admin()` confirma a permissão da conta.
- `admin.html` — painel administrativo com barra lateral fixa à esquerda e páginas separadas: `?page=identidade`, `?page=servicos`, `?page=administradores` e `?page=agendamentos`. Reutiliza a sessão Supabase Auth da tela única; acesso direto sem sessão volta ao login, e o banco confirma que a conta é administradora antes de abrir o painel. Permite configurar nome e logo do ateliê, cadastrar e editar serviços, duração, descrição e disponibilidade; serviços desativados ficam fora do site sem apagar o histórico. A página de administradores lista acessos, permite conceder acesso a contas existentes, convidar uma nova conta por e-mail e revogar permissões sem apagar a conta. Também lista agendamentos com filtros, busca, ordenação e atualização de status, e exporta CSV.
- `branding.js` — carrega a identidade pública configurada no painel em todas as páginas; sem configuração, mantém “Ateliê Aurora” e a inicial como padrão. A logo aceita PNG, JPG ou WebP, é reduzida no navegador e fica limitada a 220 KB no formato enviado ao banco.
- Novos pedidos entram como `pendente`; o horário fica reservado até a equipe aprovar ou cancelar no painel admin.
- Pedidos antigos podem ser vinculados à conta com o código de acompanhamento. Os novos pedidos são associados à conta conectada e acompanhados na área privada.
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
2. Em Authentication > URL Configuration, defina `https://darkphanton0.github.io/agendamento-online/` como Site URL e permita essa URL e `http://127.0.0.1:8094/` em Redirect URLs.
3. No projeto Agendamento atual, as migrações anteriores foram aplicadas. Os arquivos em `supabase/migrations/` documentam as alterações de conta, segurança, gerenciamento de serviços, identidade da marca, agendamento apenas de serviços ativos e gerenciamento de administradores. O esquema inicial deste projeto foi criado diretamente no Supabase e não está incluído nessa pasta; portanto, esses arquivos não recriam sozinhos um banco novo. A migração `20261220210157_require_customer_login.sql` remove a criação anônima de agendamentos e `20261220210351_require_login_for_status_lookup.sql` exige login para consulta de status por código. Somente a conta administrativa existente é preservada como admin; novos cadastros não recebem acesso administrativo automaticamente.

## Conteúdo do ZIP
Pasta do projeto web em `C:/Users/geanp/OpenBot/Agents/agent-33176760-b654-44b8-945f-5ee4e668e31e/agendamento/` com todos os arquivos finais (html, css, config público).

Não inclui segredos: nenhuma service_role nem chave privada. A chave publishable/anon pública do front permanece como já está no site.
