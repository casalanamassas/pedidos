-- =====================================================================
-- CASA LANA — Aviso de aniversários no seu WhatsApp (todo dia às 8h)
-- Rode DEPOIS do supabase.sql.  Supabase > SQL Editor > New query > cole > Run
-- ANTES: pegue sua apikey do CallMeBot (passo a passo no LEIA-ME) e
--        troque SUA-APIKEY lá embaixo.
-- =====================================================================

create extension if not exists pg_cron;
create extension if not exists pg_net;

-- Configuração do aviso (fica trancada: ninguém lê pela internet)
create table if not exists public.config_alertas (
  id          int primary key default 1 check (id = 1),
  whatsapp    text not null,             -- número que RECEBE o aviso, ex.: +5547991390480
  apikey      text not null,             -- chave que o CallMeBot te mandou
  dias_antes  int  not null default 3,   -- também avisa quem faz aniversário nos próximos X dias
  painel_url  text                       -- link do seu painel (opcional, vai no fim da mensagem)
);
alter table public.config_alertas enable row level security;
revoke all on public.config_alertas from anon, authenticated;

create or replace function public.avisar_aniversarios() returns text
language plpgsql security definer set search_path = public, extensions as $$
declare
  cfg   record;
  r     record;
  hoje  date := (now() at time zone 'America/Sao_Paulo')::date;
  bloco_hoje text := '';
  bloco_prox text := '';
  msg   text;
  tel   text;
begin
  select * into cfg from public.config_alertas where id = 1;
  if not found then return 'Configure a tabela config_alertas primeiro'; end if;

  for r in
    with clientes as (   -- dados mais recentes de cada cliente que informou aniversário
      select distinct on (telefone) cliente_nome, telefone, aniversario_dia as d, aniversario_mes as m
      from public.pedidos
      where aniversario_dia is not null and aniversario_mes is not null and status <> 'cancelado'
      order by telefone, criado_em desc
    ), dias as (
      select gs::date as dia
      from generate_series(hoje::timestamp, (hoje + cfg.dias_antes)::timestamp, interval '1 day') gs
    )
    select c.*, x.dia, (x.dia - hoje) as faltam
    from clientes c join dias x
      on extract(month from x.dia) = c.m
     and ( extract(day from x.dia) = c.d
           -- quem nasceu em 29/02 é lembrado em 28/02 nos anos não bissextos
           or (c.m = 2 and c.d = 29 and extract(day from x.dia) = 28
               and extract(doy from make_date(extract(year from x.dia)::int, 12, 31)) = 365) )
    order by x.dia, c.cliente_nome
  loop
    tel := r.telefone;
    tel := case when length(tel) = 11 then '(' || substr(tel,1,2) || ') ' || substr(tel,3,5) || '-' || substr(tel,8)
                when length(tel) = 10 then '(' || substr(tel,1,2) || ') ' || substr(tel,3,4) || '-' || substr(tel,7)
                else tel end;
    if r.faltam = 0 then
      bloco_hoje := bloco_hoje || E'\n• ' || r.cliente_nome || ' — ' || tel;
    else
      bloco_prox := bloco_prox || E'\n• ' || to_char(r.dia, 'DD/MM') ||
        case when r.faltam = 1 then ' (amanhã)' else ' (em ' || r.faltam || ' dias)' end ||
        ' — ' || r.cliente_nome;
    end if;
  end loop;

  if bloco_hoje = '' and bloco_prox = '' then return 'Nenhum aniversário hoje'; end if;

  msg := '🎂 *Casa Lana — aniversários*';
  if bloco_hoje <> '' then msg := msg || E'\n\n*HOJE:*' || bloco_hoje; end if;
  if bloco_prox <> '' then msg := msg || E'\n\n*Próximos dias* (prepare o mimo):' || bloco_prox; end if;
  if cfg.painel_url is not null then msg := msg || E'\n\nMandar parabéns: ' || cfg.painel_url; end if;

  perform net.http_get(
    url    := 'https://api.callmebot.com/whatsapp.php',
    params := jsonb_build_object('phone', cfg.whatsapp, 'apikey', cfg.apikey, 'text', msg)
  );
  return 'Aviso enviado';
end $$;

-- Só o próprio banco pode disparar (evita alguém mandar mensagens pela internet)
revoke execute on function public.avisar_aniversarios() from public, anon, authenticated;

-- Todo dia às 8h de Brasília (= 11h UTC)
select cron.schedule('aniversarios-casa-lana', '0 11 * * *', $$select public.avisar_aniversarios()$$);

-- >>> TROQUE SUA-APIKEY (e o número, se o aviso deve ir para outro celular)
insert into public.config_alertas (whatsapp, apikey, dias_antes, painel_url)
values ('+5547991390480', 'SUA-APIKEY', 3, null)
on conflict (id) do update set whatsapp = excluded.whatsapp, apikey = excluded.apikey,
  dias_antes = excluded.dias_antes, painel_url = excluded.painel_url;

-- Para testar agora (manda a mensagem se houver aniversário hoje ou nos próximos dias):
-- select public.avisar_aniversarios();
