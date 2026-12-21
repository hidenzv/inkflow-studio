# InkFlow

Plataforma SaaS multi-tenant para gestão de estúdios de tatuagem — agenda,
clientes, orçamentos, financeiro e tatuadores em um único painel.

## Funcionalidades

- **Agenda e atendimentos** — agendamento e gestão de sessões
- **Clientes e orçamentos** — cadastro, histórico e propostas
- **Financeiro** — controle de receitas, cobranças e faturas
- **Equipe** — gestão de tatuadores e serviços do estúdio
- **Planos e assinaturas** — página pública de planos, upgrade/downgrade,
  cancelamento e histórico de faturas
- **Multi-tenant** — cada estúdio com seus dados isolados, autenticação e
  onboarding guiado
- **Painel da plataforma** — visão de receita e faturas em atraso (super admin)

## Tecnologias

- React + TypeScript (Vite)
- Tailwind CSS + shadcn/ui
- Supabase (banco de dados, autenticação e Row Level Security)
- React Query, React Router e Zod

## Como rodar

1. Instale as dependências: `npm install`
2. Crie um arquivo `.env` com as variáveis do Supabase:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_PUBLISHABLE_KEY`
   - `VITE_SUPABASE_PROJECT_ID`
3. Inicie o servidor de desenvolvimento: `npm run dev`

## Autor

Gabriel Alves — [github.com/hidenzv](https://github.com/hidenzv)
