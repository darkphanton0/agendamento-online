# Projeto Agendamento (Ateliê Aurora)

Site estático para agendamento online, integrado ao projeto Supabase separado **Agendamento** (`zfsyercnjiaieofypazx`). Agendamento somente pelo site; WhatsApp é para dúvidas e suporte.

## Arquivos
- `index.html`: página pública com serviços, calendário, horários e confirmação.
- `admin.html`: painel administrativo autenticado, com filtros, atualização de status e exportação CSV.
- `styles.css`: estilos da página pública.

O front-end usa somente a chave pública anon/publishable do Supabase. Dados pessoais dependem de autenticação e das políticas RLS; não há senha administrativa no repositório.

## GitHub Pages
Configure Pages para publicar a branch `main` na raiz e adicione o endereço publicado às URLs permitidas do Supabase Auth.
