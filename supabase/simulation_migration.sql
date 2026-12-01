-- INVESTLAB repeatable market replay and 45-minute competition clock.
-- Apply after schema.sql in Supabase SQL Editor.
alter table public.competitions
 add column if not exists elapsed_seconds integer not null default 0,
 add column if not exists segment_started_at timestamptz,
 add column if not exists duration_seconds integer not null default 2700,
 add column if not exists sim_year_seconds integer not null default 240;
update public.competitions set segment_started_at=clock_timestamp() where status='live' and segment_started_at is null;
revoke update on public.competitions from anon,authenticated;

create or replace function public.market_wave(p_symbol text,p_phase double precision)
returns double precision language plpgsql immutable set search_path=public,pg_temp as $$
declare
 v_phase double precision:=p_phase-floor(p_phase);
 v_offset double precision;
 v_vol double precision;
 v_group text;
 v_budget double precision;v_monsoon double precision;v_rates double precision;v_oil double precision;v_festival double precision;
begin
 select mod(coalesce(sum(ascii(substr(p_symbol,n,1))),0)::numeric*0.017453292519943295::numeric,6.283185307179586::numeric)::double precision
 into v_offset from generate_series(1,char_length(p_symbol)) n;
 v_group:=case when p_symbol='GOLDBEES' then 'gold'
  when p_symbol in('HDFCBANK','ICICIBANK','SBIN') then 'banking'
  when p_symbol in('ITC','TATAMOTORS') then 'consumer'
  when p_symbol='LT' then 'infrastructure'
  when p_symbol='RELIANCE' then 'energy'
  when p_symbol in('TCS','INFY') then 'technology'
  when p_symbol='BHARTIARTL' then 'telecom' else 'broad' end;
 v_vol:=case v_group when 'gold' then .075 when 'banking' then .05 when 'consumer' then .052 when 'technology' then .058 when 'infrastructure' then .045 when 'energy' then .052 when 'telecom' then .038 else .035 end;
 v_budget:=exp(-.5*power(least(abs(v_phase-.10),1-abs(v_phase-.10))/.04,2));
 v_monsoon:=exp(-.5*power(least(abs(v_phase-.29),1-abs(v_phase-.29))/.04,2));
 v_rates:=exp(-.5*power(least(abs(v_phase-.52),1-abs(v_phase-.52))/.04,2));
 v_oil:=exp(-.5*power(least(abs(v_phase-.72),1-abs(v_phase-.72))/.04,2));
 v_festival:=exp(-.5*power(least(abs(v_phase-.90),1-abs(v_phase-.90))/.04,2));
 return v_vol*(.65*sin(2*pi()*v_phase+v_offset)+.35*sin(4*pi()*v_phase+v_offset*.5))
  +.010*sin(2*pi()*v_phase+v_offset)+.004*sin(4*pi()*v_phase+v_offset*.5)
  +v_budget*(case v_group when 'infrastructure' then .020 when 'banking' then .009 else .003 end)
  +v_monsoon*(case v_group when 'consumer' then .014 when 'energy' then .006 when 'banking' then .004 else .002 end)
  +v_rates*(case v_group when 'banking' then .014 when 'gold' then .004 when 'technology' then -.003 else .001 end)
  +v_oil*(case v_group when 'gold' then .023 when 'energy' then .006 when 'banking' then -.013 when 'technology' then -.014 when 'consumer' then -.010 else -.010 end)
  +v_festival*(case v_group when 'consumer' then .016 when 'banking' then .004 else .002 end);
end;$$;

create or replace function public.simulated_market_price(p_symbol text,p_base numeric,p_phase double precision)
returns numeric language sql immutable set search_path=public,pg_temp as $$
 select round((p_base*exp(public.market_wave(p_symbol,p_phase)-public.market_wave(p_symbol,0)))::numeric,4);
$$;
revoke all on function public.market_wave(text,double precision) from public;
revoke all on function public.simulated_market_price(text,numeric,double precision) from public;
grant execute on function public.market_wave(text,double precision) to authenticated;
grant execute on function public.simulated_market_price(text,numeric,double precision) to authenticated;

create or replace function public.set_competition_status(p_competition uuid,p_status text) returns void language plpgsql security definer set search_path=public,pg_temp as $$
declare v_room public.competitions;v_now timestamptz:=clock_timestamp();v_elapsed integer;
begin
 if auth.uid() is null then raise exception 'Sign in is required';end if;
 if p_status not in('live','paused','completed') then raise exception 'Invalid room status';end if;
 select * into v_room from public.competitions where id=p_competition and host_id=auth.uid() for update;
 if not found then raise exception 'Only the host can change this room';end if;
 if p_status='live' then
  if v_room.status='completed' then raise exception 'This round has ended';end if;
  if v_room.status='live' then return;end if;
  update public.competitions set status='live',segment_started_at=v_now where id=p_competition;
 elsif p_status='paused' then
  if v_room.status<>'live' then raise exception 'Only a live round can be paused';end if;
  v_elapsed:=v_room.elapsed_seconds+greatest(0,floor(extract(epoch from(v_now-v_room.segment_started_at)))::integer);
  update public.competitions set status='paused',elapsed_seconds=least(v_elapsed,duration_seconds),segment_started_at=null where id=p_competition;
 else
  if v_room.status='live' then
   v_elapsed:=v_room.elapsed_seconds+greatest(0,floor(extract(epoch from(v_now-v_room.segment_started_at)))::integer);
  else v_elapsed:=v_room.elapsed_seconds;end if;
  update public.competitions set status='completed',elapsed_seconds=least(v_elapsed,duration_seconds),segment_started_at=null where id=p_competition;
 end if;
end;$$;
revoke all on function public.set_competition_status(uuid,text) from public;
grant execute on function public.set_competition_status(uuid,text) to authenticated;

create or replace function public.get_competition_market(p_competition uuid)
returns table(symbol text,price numeric,change_percent numeric,elapsed_ms double precision,remaining_seconds integer,simulation_status text,scenario text,simulated_day integer)
language plpgsql security definer set search_path=public,pg_temp as $$
declare v_room public.competitions;v_now timestamptz:=clock_timestamp();v_elapsed_ms double precision;v_phase double precision;v_name text;
begin
 if auth.uid() is null or not public.is_competition_player(p_competition) then raise exception 'Join this competition first';end if;
 select * into v_room from public.competitions where id=p_competition;
 if not found then raise exception 'Competition not found';end if;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0;
 if v_room.status='live' and v_room.segment_started_at is not null then v_elapsed_ms:=v_elapsed_ms+greatest(0,extract(epoch from(v_now-v_room.segment_started_at))*1000.0);end if;
 if v_room.status='live' and v_elapsed_ms>=v_room.duration_seconds*1000.0 then
  v_elapsed_ms:=v_room.duration_seconds*1000.0;
  update public.competitions set status='completed',elapsed_seconds=duration_seconds,segment_started_at=null where id=p_competition and status='live';
  v_room.status:='completed';
 end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 v_name:=case when v_phase<.19 then 'Union Budget & infrastructure orders'
  when v_phase<.39 then 'Monsoon outlook & rural demand'
  when v_phase<.61 then 'RBI policy and interest-rate outlook'
  when v_phase<.82 then 'Global risk-off and oil-price pressure'
  else 'Festive demand and quarterly earnings' end;
 return query select mp.symbol,
  public.simulated_market_price(mp.symbol,mp.price,v_phase),
  round(((public.simulated_market_price(mp.symbol,mp.price,v_phase)/public.simulated_market_price(mp.symbol,mp.price,v_phase-1.0/365.0)-1)*100)::numeric,3),
  v_elapsed_ms,greatest(0,ceil((v_room.duration_seconds*1000.0-v_elapsed_ms)/1000.0)::integer),v_room.status,v_name,floor(v_phase*365)::integer+1
 from public.market_prices mp order by mp.symbol;
end;$$;
revoke all on function public.get_competition_market(uuid) from public;
grant execute on function public.get_competition_market(uuid) to authenticated;

create or replace function public.place_virtual_order(p_competition uuid,p_symbol text,p_side text,p_quantity numeric) returns public.orders language plpgsql security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_cash numeric;v_qty numeric;v_cost numeric;v_new_qty numeric;v_price numeric;v_base numeric;v_id uuid;v_room public.competitions;v_elapsed_ms double precision;v_phase double precision;
begin
 if v_player is null or not public.is_competition_player(p_competition) then raise exception 'Join this competition first';end if;
 if p_side not in('buy','sell') or p_quantity<=0 then raise exception 'Invalid order';end if;
 select * into v_room from public.competitions where id=p_competition for update;
 if v_room.status<>'live' then raise exception 'Competition is not live';end if;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0+greatest(0,extract(epoch from(clock_timestamp()-v_room.segment_started_at))*1000.0);
 if v_elapsed_ms>=v_room.duration_seconds*1000.0 then
  update public.competitions set status='completed',elapsed_seconds=duration_seconds,segment_started_at=null where id=p_competition;
  raise exception 'This round has ended';
 end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 select price into v_base from public.market_prices where symbol=p_symbol;
 if v_base is null then raise exception 'Unknown instrument';end if;
 v_price:=public.simulated_market_price(p_symbol,v_base,v_phase);
 select cash into v_cash from public.competition_players where competition_id=p_competition and player_id=v_player for update;
 if not found then raise exception 'Join this competition first';end if;
 select quantity,average_cost into v_qty,v_cost from public.holdings where competition_id=p_competition and player_id=v_player and symbol=p_symbol for update;
 v_qty:=coalesce(v_qty,0);v_cost:=coalesce(v_cost,0);
 if p_side='buy' then
  if v_cash<p_quantity*v_price then raise exception 'Insufficient virtual cash';end if;
  update public.competition_players set cash=cash-p_quantity*v_price where competition_id=p_competition and player_id=v_player;v_new_qty:=v_qty+p_quantity;
  insert into public.holdings(competition_id,player_id,symbol,quantity,average_cost,updated_at) values(p_competition,v_player,p_symbol,v_new_qty,((v_qty*v_cost)+(p_quantity*v_price))/v_new_qty,now()) on conflict(competition_id,player_id,symbol) do update set quantity=excluded.quantity,average_cost=excluded.average_cost,updated_at=now();
 else
  if v_qty<p_quantity then raise exception 'Insufficient units';end if;
  update public.competition_players set cash=cash+p_quantity*v_price where competition_id=p_competition and player_id=v_player;v_new_qty:=v_qty-p_quantity;
  update public.holdings set quantity=v_new_qty,updated_at=now() where competition_id=p_competition and player_id=v_player and symbol=p_symbol;
 end if;
 insert into public.orders(competition_id,player_id,symbol,side,quantity,price) values(p_competition,v_player,p_symbol,p_side,p_quantity,v_price) returning id into v_id;
 return (select o from public.orders o where o.id=v_id);
end;$$;
revoke all on function public.place_virtual_order(uuid,text,text,numeric) from public;
grant execute on function public.place_virtual_order(uuid,text,text,numeric) to authenticated;

create or replace function public.get_competition_leaderboard(p_competition uuid) returns table(player_id uuid,display_name text,cash numeric,portfolio_value numeric) language plpgsql stable security definer set search_path=public,pg_temp as $$
declare v_room public.competitions;v_elapsed_ms double precision;v_phase double precision;
begin
 if auth.uid() is null or not public.is_competition_player(p_competition) then raise exception 'Join this competition first';end if;
 select * into v_room from public.competitions where id=p_competition;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0;
 if v_room.status='live' and v_room.segment_started_at is not null then v_elapsed_ms:=v_elapsed_ms+greatest(0,extract(epoch from(clock_timestamp()-v_room.segment_started_at))*1000.0);end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 return query select cp.player_id,coalesce(p.display_name,'Investor'),cp.cash,
  cp.cash+coalesce(sum(h.quantity*public.simulated_market_price(mp.symbol,mp.price,v_phase)),0) as portfolio_value
 from public.competition_players cp left join public.profiles p on p.id=cp.player_id
 left join public.holdings h on h.competition_id=cp.competition_id and h.player_id=cp.player_id
 left join public.market_prices mp on mp.symbol=h.symbol
 where cp.competition_id=p_competition group by cp.player_id,p.display_name,cp.cash order by portfolio_value desc,cp.joined_at asc;
end;$$;
revoke all on function public.get_competition_leaderboard(uuid) from public;
grant execute on function public.get_competition_leaderboard(uuid) to authenticated;

create or replace function public.get_competition_portfolio(p_competition uuid) returns jsonb language plpgsql stable security definer set search_path=public,pg_temp as $$
declare v_player uuid:=auth.uid();v_result jsonb;v_room public.competitions;v_elapsed_ms double precision;v_phase double precision;
begin
 if v_player is null or not public.is_competition_player(p_competition) then raise exception 'Join this competition first';end if;
 select * into v_room from public.competitions where id=p_competition;
 v_elapsed_ms:=v_room.elapsed_seconds*1000.0;
 if v_room.status='live' and v_room.segment_started_at is not null then v_elapsed_ms:=v_elapsed_ms+greatest(0,extract(epoch from(clock_timestamp()-v_room.segment_started_at))*1000.0);end if;
 v_phase:=(v_elapsed_ms/1000.0)/v_room.sim_year_seconds-floor((v_elapsed_ms/1000.0)/v_room.sim_year_seconds);
 select jsonb_build_object('cash',cp.cash,'holdings',coalesce(jsonb_agg(jsonb_build_object('symbol',h.symbol,'quantity',h.quantity,'average_cost',h.average_cost,'price',public.simulated_market_price(mp.symbol,mp.price,v_phase)) order by h.symbol) filter(where h.symbol is not null),'[]'::jsonb))
 into v_result from public.competition_players cp left join public.holdings h on h.competition_id=cp.competition_id and h.player_id=cp.player_id left join public.market_prices mp on mp.symbol=h.symbol
 where cp.competition_id=p_competition and cp.player_id=v_player group by cp.cash;
 return v_result;
end;$$;
revoke all on function public.get_competition_portfolio(uuid) from public;
grant execute on function public.get_competition_portfolio(uuid) to authenticated;

