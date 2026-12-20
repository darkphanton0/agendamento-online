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
- `anon` insere em `agendamento_agendamentos` (cria agendamento).
- `anon` NÃO lê, edita nem apaga dados pessoais de outros clientes na tabela de agendamentos.

## Front-end
- `index.html` — página única com calendário, seletor de serviço, grade de horários, resumo e confirmação. Integra ao Supabase via REST API usando apenas URL + chave publishable/anon (nunca service_role). Agendamento somente pelo site (sem WhatsApp de agendamento).
- `admin.html` — painel administrativo. Login via Supabase Auth (email/senha) no projeto separado Agendamento. Lista agendamentos com filtros, busca, ordenação e atualização de status. Exporta CSV.
- Novos pedidos entram como `pendente`; o horário fica reservado até a equipe aprovar ou cancelar no painel admin.
- Cada pedido recebe um código aleatório de acompanhamento. A página pública consulta somente status, serviço, data e horário via `consultar_agendamento`; não expõe nome ou telefone do cliente.
- `styles.css` — design system aprovado (creme, blush, vinho, dourado, Playfair Display / DM Sans), responsivo.

## Primeiro usuário admin (Supabase Auth)
Não há usuário admin pré-criado. Para acessar `admin.html`, crie o primeiro usuário no painel do Supabase:
1. Acesse https://app.supabase.com/project/zfsyercnjiaieofypazx/auth/users
2. Authentication > Users > Add user
3. Insira e-mail e senha (não invente credenciais de teste; use as que desejar para o admin real)
4. Depois, abra `admin.html`, faça login com esse e-mail/senha e gerencie os agendamentos.
Não crie nem invente email/senha de admin neste repositório.

## Conteúdo do ZIP
Pasta do projeto web em `C:/Users/geanp/OpenBot/Agents/agent-33176760-b654-44b8-945f-5ee4e668e31e/agendamento/` com todos os arquivos finais (html, css, config público).

Não inclui segredos: nenhuma service_role nem chave privada. A chave publishable/anon pública do front permanece como já está no site.
