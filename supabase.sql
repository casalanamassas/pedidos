-- =====================================================================
-- CASA LANA — Banco de dados (Supabase)
-- Como usar: Supabase > SQL Editor > New query > cole TUDO > Run.
-- Já está pronto para a Casa Lana (e-mail da equipe: casalanamassas@gmail.com).
-- =====================================================================

-- Quem pode ver o painel (e-mails da equipe)
create table if not exists public.equipe (email text primary key);

create or replace function public.is_equipe() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.equipe
    where lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  );
$$;

-- Cardápio
create table if not exists public.produtos (
  id        text primary key,               -- ex.: carne, frango
  nome      text not null,
  descricao text,
  peso_g    int,
  preco     numeric(10,2) not null check (preco >= 0),
  ativo     boolean not null default true,
  ordem     int not null default 0,
  selo      text                              -- etiqueta opcional, ex.: Novidade
);
alter table public.produtos add column if not exists selo text;  -- para quem já tinha rodado a versão anterior

-- Frete por distância (igual iFood): até X km custa R$ Y
create table if not exists public.faixas_frete (
  ate_km numeric(6,2) primary key check (ate_km > 0),
  valor  numeric(10,2) not null check (valor >= 0)
);

-- Pedidos
create table if not exists public.pedidos (
  id               uuid primary key default gen_random_uuid(),
  numero           bigint generated always as identity,
  criado_em        timestamptz not null default now(),
  origem           text not null default 'site' check (origem in ('site','manual')),
  status           text not null default 'novo'
                   check (status in ('novo','confirmado','em_preparo','saiu','entregue','cancelado')),
  cliente_nome     text not null check (char_length(cliente_nome) between 2 and 120),
  telefone         text not null check (telefone ~ '^[0-9]{10,13}$'),
  aniversario_dia  smallint check (aniversario_dia between 1 and 31),
  aniversario_mes  smallint check (aniversario_mes between 1 and 12),
  tipo_entrega     text not null default 'entrega' check (tipo_entrega in ('entrega','retirada')),
  cep              text check (char_length(cep) <= 9),
  rua              text check (char_length(rua) <= 150),
  numero_end       text,
  complemento      text check (char_length(complemento) <= 80),
  bairro           text check (char_length(bairro) <= 80),
  cidade           text check (char_length(cidade) <= 80),
  referencia       text check (char_length(referencia) <= 150),
  lat              double precision,
  lng              double precision,
  distancia_km     numeric(6,2) check (distancia_km >= 0),
  data_entrega     date not null,
  horario_entrega  text not null check (char_length(horario_entrega) <= 40),
  pagamento        text not null check (pagamento in ('pix','dinheiro','cartao_credito','cartao_debito')),
  troco_para       numeric(10,2),
  pago             boolean not null default false,
  itens            jsonb not null,
  subtotal         numeric(10,2),
  frete            numeric(10,2),
  total            numeric(10,2),
  observacoes      text check (char_length(observacoes) <= 500),
  como_conheceu    text check (char_length(como_conheceu) <= 60),
  aceita_mensagens boolean not null default false
);

create index if not exists pedidos_criado_idx  on public.pedidos (criado_em desc);
create index if not exists pedidos_entrega_idx on public.pedidos (data_entrega);
create index if not exists pedidos_tel_idx     on public.pedidos (telefone);

-- Esta função também recalcula preços e frete no servidor (ninguém consegue mudar o preço pelo navegador)
create or replace function public.preparar_pedido() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  item   jsonb;
  prod   record;
  novos  jsonb := '[]'::jsonb;
  sub    numeric := 0;
  q      int;
  eh_equipe boolean := public.is_equipe();
begin
  if tg_op = 'INSERT' or new.itens is distinct from old.itens then
    if jsonb_typeof(new.itens) <> 'array' or jsonb_array_length(new.itens) = 0 then
      raise exception 'Pedido sem itens';
    end if;
    if jsonb_array_length(new.itens) > 20 then raise exception 'Itens demais'; end if;
    for item in select * from jsonb_array_elements(new.itens) loop
      q := (item ->> 'qtd')::int;
      if q is null or q < 1 or q > 50 then raise exception 'Quantidade inválida'; end if;
      select * into prod from public.produtos where id = item ->> 'produto';
      if not found or (not prod.ativo and not eh_equipe) then
        raise exception 'Produto indisponível: %', item ->> 'produto';
      end if;
      novos := novos || jsonb_build_array(jsonb_build_object(
        'produto', prod.id, 'nome', prod.nome, 'peso_g', prod.peso_g, 'preco', prod.preco, 'qtd', q));
      sub := sub + prod.preco * q;
    end loop;
    new.itens := novos;
    new.subtotal := sub;
  end if;

  if not eh_equipe then
    -- pedido vindo do site: o servidor decide status, data e frete
    new.origem    := 'site';
    new.status    := 'novo';
    new.pago      := false;
    new.criado_em := now();
    if new.tipo_entrega = 'retirada' then
      new.frete := 0;
    elsif new.distancia_km is null then
      new.frete := null;                     -- frete a combinar
    else
      select valor into new.frete from public.faixas_frete
      where ate_km >= new.distancia_km order by ate_km limit 1;  -- fora da área = null (a combinar)
    end if;
  end if;

  new.total := coalesce(new.subtotal, 0) + coalesce(new.frete, 0);
  return new;
end $$;

drop trigger if exists trg_preparar_pedido on public.pedidos;
create trigger trg_preparar_pedido before insert or update on public.pedidos
for each row execute function public.preparar_pedido();

-- ---------------- Segurança (RLS) ----------------
alter table public.equipe       enable row level security;   -- ninguém lê pela internet
alter table public.produtos     enable row level security;
alter table public.faixas_frete enable row level security;
alter table public.pedidos      enable row level security;

drop policy if exists produtos_ler on public.produtos;
create policy produtos_ler on public.produtos for select using (true);
drop policy if exists produtos_equipe on public.produtos;
create policy produtos_equipe on public.produtos for all to authenticated
  using (public.is_equipe()) with check (public.is_equipe());

drop policy if exists faixas_ler on public.faixas_frete;
create policy faixas_ler on public.faixas_frete for select using (true);
drop policy if exists faixas_equipe on public.faixas_frete;
create policy faixas_equipe on public.faixas_frete for all to authenticated
  using (public.is_equipe()) with check (public.is_equipe());

-- Qualquer pessoa pode CRIAR pedido (o gatilho acima limpa e recalcula), só a equipe vê/edita
drop policy if exists pedidos_criar on public.pedidos;
create policy pedidos_criar on public.pedidos for insert to anon, authenticated with check (true);
drop policy if exists pedidos_ver on public.pedidos;
create policy pedidos_ver on public.pedidos for select to authenticated using (public.is_equipe());
drop policy if exists pedidos_editar on public.pedidos;
create policy pedidos_editar on public.pedidos for update to authenticated
  using (public.is_equipe()) with check (public.is_equipe());
drop policy if exists pedidos_excluir on public.pedidos;
create policy pedidos_excluir on public.pedidos for delete to authenticated using (public.is_equipe());

grant select on public.produtos, public.faixas_frete to anon, authenticated;
grant insert, update, delete on public.produtos, public.faixas_frete to authenticated;
grant insert on public.pedidos to anon, authenticated;
grant select, update, delete on public.pedidos to authenticated;
grant usage on all sequences in schema public to anon, authenticated;

-- Pedido novo aparece na hora no painel
do $$ begin
  alter publication supabase_realtime add table public.pedidos;
exception when duplicate_object then null; end $$;

-- ---------------- Dados iniciais ----------------
-- Pode rodar de novo sem medo: atualiza nomes e descrições, mas mantém os preços que você mudou no painel
insert into public.produtos (id, nome, descricao, peso_g, preco, ordem, selo) values
  ('frango',         'Lasanha de Frango',   'Receita da Chef, feita artesanalmente. Do freezer direto ao forno.', 650, 39.90, 1, null),
  ('carne',          'Lasanha à Bolonhesa', 'Receita da Chef, feita artesanalmente. Do freezer direto ao forno.', 650, 39.90, 2, null),
  ('quatro-queijos', 'Lasanha 4 Queijos',   'Gorgonzola, provolone, parmesão e mussarela. Receita da Chef.',       650, 39.90, 3, 'Novidade')
on conflict (id) do update set nome = excluded.nome, descricao = excluded.descricao,
  ordem = excluded.ordem, selo = excluded.selo;

-- Sugestão de frete — ajuste no painel em "Ajustes"
insert into public.faixas_frete (ate_km, valor) values
  (2, 5.00), (4, 7.00), (6, 9.00), (8, 12.00), (12, 15.00)
on conflict (ate_km) do nothing;

-- >>> TROQUE pelo e-mail que você vai usar para entrar no painel (pode repetir a linha para sua mãe)
insert into public.equipe (email) values ('casalanamassas@gmail.com') on conflict do nothing;
