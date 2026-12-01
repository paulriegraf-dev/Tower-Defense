-- 30.11.2026 (Paul): Season 0 endet. Phantome, Duelle, Spieler-Elo und Angriffsläufe bekommen eine Season.
-- Season 0 = alte Regeln (bis Version 88), Season 1 = Standard B2 + Stufen v2 (Phantom.SEASON im Spiel).
-- Pool, Rangliste und Elo gelten nur innerhalb einer Season; Season 1 startet leer.
--
-- ERST einspielen, wenn die Web-Version mit Season 1 veröffentlicht wird – und dort Werte.ONLINE_SEASON_BEREIT = true.
-- Ältere Spielstände (Version 88 und früher) bleiben lauffähig: Alle Funktionen nehmen p_season als letzten, optionalen
-- Wert (Standard 0). Sie spielen dann weiter in Season 0 – unter sich, ohne Einfluss auf Season 1.
-- Geprüft am 30.11. gegen die Live-Datenbank nur in einer zurückgerollten Transaktion (nicht eingespielt).

begin;

-- 1) Spalten (bestehende Zeilen = Season 0)
alter table public.phantome add column if not exists season integer not null default 0;
alter table public.duelle add column if not exists season integer not null default 0;
alter table public.angriff_laeufe add column if not exists season integer not null default 0;
alter table public.spieler_elo add column if not exists season integer not null default 0;

-- 2) Spieler-Elo je Season: Schlüssel (profil, art, season)
alter table public.spieler_elo drop constraint if exists spieler_elo_pkey;
alter table public.spieler_elo add constraint spieler_elo_pkey primary key (profil, art, season);

-- 3) Listen der Phantome je Season (wie die bisherigen Indizes, mit Season)
create index if not exists phantome_art_season_elo on public.phantome (art, season, version, elo desc);
create index if not exists duelle_season on public.duelle (season);

-- 4) Alte Phantome (Season 0) archivieren, nicht löschen. Sie bleiben in der Tabelle (season = 0) und stehen weder im
--    Pool noch in der Rangliste. Wer sie zurückholen will: update phantome set archiviert = false where season = 0 …
update public.phantome set archiviert = true where season = 0 and not archiviert;

-- 5) phantom_hochladen mit p_season
drop function if exists public.phantom_hochladen(text, text, text, text, integer, integer, integer, jsonb);
create or replace function public.phantom_hochladen(p_art text, p_datei text, p_spieler text, p_profil text, p_version integer,
    p_spalten integer, p_wertung integer, p_daten jsonb, p_season integer default 0)
 returns uuid
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  v_id uuid;
  v_neu boolean := false;
  v_name text := left(coalesce(nullif(btrim(p_spieler), ''), 'Gast'), 16);
  v_gegner uuid;
  v_s double precision;
  v_season integer := coalesce(p_season, 0);
begin
  if p_art not in ('angriff', 'verteidigung') then raise exception 'art'; end if;
  if p_datei is null or p_datei !~ '^(angriff|verteidigung)-[0-9]{8}-[0-9]{6}\.json$' then raise exception 'datei'; end if;
  if p_daten is null or jsonb_typeof(p_daten) <> 'object' or not (p_daten ? 'runden') then raise exception 'daten'; end if;
  if octet_length(p_daten::text) > 600000 then raise exception 'zu gross'; end if;
  if char_length(coalesce(p_profil, '')) > 32 then raise exception 'profil'; end if;
  if v_season < 0 or v_season > 100 then raise exception 'season'; end if;
  insert into phantome (art, datei, spieler, profil, version, spalten, wertung, daten, season)
  values (p_art, p_datei, v_name, coalesce(p_profil, ''), coalesce(p_version, 1), coalesce(p_spalten, 28),
          greatest(0, least(coalesce(p_wertung, 0), 1000000)), p_daten, v_season)
  on conflict (art, datei, profil) do nothing
  returning id into v_id;
  v_neu := v_id is not null;
  if v_id is null then
    select id into v_id from phantome where art = p_art and datei = p_datei and profil = coalesce(p_profil, '');
  end if;
  if v_neu and p_profil = 'pool' and p_art = 'angriff' and coalesce(p_daten->>'gegen', '') <> '' then
    select id into v_gegner from phantome
      where art = 'verteidigung' and profil = 'pool' and season = v_season and daten->>'quelle' = p_daten->>'gegen' limit 1;
    if v_gegner is not null then
      v_s := case when coalesce((p_daten->'ergebnis'->>'geknackt')::numeric, 0) > 0 then 1.0
                  else least(1.0, coalesce((p_daten->'ergebnis'->>'leben_genommen')::numeric, 0)::double precision / 15.0) end;
      perform public.duell_melden(v_id, v_gegner, v_s, coalesce(p_wertung, 0), v_name, 'pool', null, v_season);
    end if;
  end if;
  return v_id;
end $function$;
grant execute on function public.phantom_hochladen(text, text, text, text, integer, integer, integer, jsonb, integer) to anon, authenticated;

-- 6) duell_melden mit p_season: beide Phantome müssen aus dieser Season sein, die Spieler-Elo zählt in dieser Season
drop function if exists public.duell_melden(uuid, uuid, double precision, integer, text, text, text);
create or replace function public.duell_melden(p_angriff uuid, p_verteidigung uuid, p_ergebnis double precision, p_wertung integer,
    p_spieler text, p_profil text, p_mensch text default null, p_season integer default 0)
 returns void
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  k constant double precision := 32;
  einstufung constant integer := 5;
  k_einstufung constant double precision := 48;
  k_spieler double precision := 32;
  nh integer := 0;
  sieg_ab constant double precision := 0.749;
  ra double precision := 1000;  pa text := '';
  rd double precision := 1000;  pv text := '';
  rh double precision := 1000;
  seite text := case when p_mensch in ('angriff', 'verteidigung') then p_mensch else null end;
  prof text := left(coalesce(p_profil, ''), 32);
  name text := left(coalesce(nullif(btrim(p_spieler), ''), 'Gast'), 16);
  v_season integer := coalesce(p_season, 0);
  s double precision;
  gegner_r double precision;
  besitzer text;
begin
  if p_angriff is null and p_verteidigung is null then return; end if;
  if p_ergebnis is null or p_ergebnis < 0 or p_ergebnis > 1 then raise exception 'ergebnis'; end if;
  s := p_ergebnis;
  if prof = '' or prof = 'pool' then seite := null; end if;
  if p_angriff is not null then
    select elo, coalesce(profil, '') into ra, pa from phantome where id = p_angriff and art = 'angriff' and season = v_season for update;
    if not found then raise exception 'angriff'; end if;
  end if;
  if p_verteidigung is not null then
    select elo, coalesce(profil, '') into rd, pv from phantome where id = p_verteidigung and art = 'verteidigung' and season = v_season for update;
    if not found then raise exception 'verteidigung'; end if;
  end if;
  if seite is not null then
    select elo, spiele into rh, nh from spieler_elo where profil = prof and art = seite and season = v_season for update;
    if not found then
      insert into spieler_elo (profil, art, spieler, season) values (prof, seite, name, v_season);
      rh := 1000;
      nh := 0;
    end if;
  end if;
  if coalesce(nh, 0) < einstufung then k_spieler := k_einstufung; end if;
  insert into duelle (angriff, verteidigung, ergebnis, wertung, spieler, profil, elo_angriff_vorher, elo_verteidigung_vorher, mensch, elo_mensch_vorher, season)
  values (p_angriff, p_verteidigung, s, greatest(0, least(coalesce(p_wertung, 0), 1000000)), name, prof, ra, rd, seite,
          case when seite is null then null else rh end, v_season);
  if p_angriff is not null then
    gegner_r := case when seite = 'verteidigung' then rh when p_verteidigung is not null then rd else 1000 end;
    besitzer := case when seite = 'verteidigung' then prof else pv end;
    if not (besitzer <> '' and besitzer = pa) then
      update phantome set elo = elo + k * (s - 1.0 / (1.0 + power(10.0, (gegner_r - ra) / 400.0))),
        spiele = spiele + 1, siege = siege + (case when s >= sieg_ab then 1 else 0 end),
        wertung = greatest(wertung, greatest(0, least(coalesce(p_wertung, 0), 1000000)))
      where id = p_angriff;
    end if;
  end if;
  if p_verteidigung is not null then
    gegner_r := case when seite = 'angriff' then rh when p_angriff is not null then ra else 1000 end;
    besitzer := case when seite = 'angriff' then prof else pa end;
    if not (besitzer <> '' and besitzer = pv) then
      update phantome set elo = elo + k * ((1 - s) - (1 - 1.0 / (1.0 + power(10.0, (rd - gegner_r) / 400.0)))),
        spiele = spiele + 1, siege = siege + (case when s < sieg_ab then 1 else 0 end)
      where id = p_verteidigung;
    end if;
  end if;
  -- Spieler-Angriffs-Elo: nicht hier, sondern einmal je Lauf in angriff_lauf_melden.
  if seite = 'verteidigung' and p_angriff is not null and pa <> prof then
    update spieler_elo set elo = elo + k_spieler * ((1 - s) - (1 - 1.0 / (1.0 + power(10.0, (rh - ra) / 400.0)))),
      elo_max = greatest(elo_max, elo + k_spieler * ((1 - s) - (1 - 1.0 / (1.0 + power(10.0, (rh - ra) / 400.0))))),
      spiele = spiele + 1, duelle = duelle + 1, siege = siege + (case when s < sieg_ab then 1 else 0 end), spieler = name, aktualisiert = now()
    where profil = prof and art = 'verteidigung' and season = v_season;
  end if;
end $function$;
grant execute on function public.duell_melden(uuid, uuid, double precision, integer, text, text, text, integer) to anon, authenticated;

-- 7) angriff_lauf_melden mit p_season: nur Verteidigungen dieser Season zählen, Spieler-Angriffs-Elo dieser Season
drop function if exists public.angriff_lauf_melden(text, text, text, jsonb);
create or replace function public.angriff_lauf_melden(p_profil text, p_spieler text, p_lauf text, p_duelle jsonb, p_season integer default 0)
 returns jsonb
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
  k double precision := 64;
  einstufung constant integer := 5;
  k_einstufung constant double precision := 96;
  sieg_ab constant double precision := 0.749;
  prof text := left(coalesce(p_profil, ''), 32);
  name text := left(coalesce(nullif(btrim(p_spieler), ''), 'Gast'), 16);
  v_season integer := coalesce(p_season, 0);
  r0 double precision;
  n0 integer := 0;
  vor double precision;
  neu double precision;
  zs double precision := 0;
  ze double precision := 0;
  zw double precision := 0;
  n_duelle integer := 0;
  n_geknackt integer := 0;
  it jsonb;
  v_id uuid;
  v_s double precision;
  v_w double precision;
  rd double precision;
  pv text;
  e double precision;
begin
  if prof = '' or prof = 'pool' then return null; end if;
  if p_lauf is null or char_length(p_lauf) < 8 or char_length(p_lauf) > 80 then raise exception 'lauf'; end if;
  if p_duelle is null or jsonb_typeof(p_duelle) <> 'array' or jsonb_array_length(p_duelle) = 0 or jsonb_array_length(p_duelle) > 25 then
    raise exception 'duelle';
  end if;
  insert into angriff_laeufe (lauf, profil, season) values (p_lauf, prof, v_season) on conflict do nothing;
  if not found then return null; end if;   -- diese Meldung kam schon an
  select elo, spiele into r0, n0 from spieler_elo where profil = prof and art = 'angriff' and season = v_season for update;
  if not found then
    insert into spieler_elo (profil, art, spieler, season) values (prof, 'angriff', name, v_season);
    r0 := 1000;
    n0 := 0;
  end if;
  if coalesce(n0, 0) < einstufung then k := k_einstufung; end if;
  vor := r0;
  for it in select value from jsonb_array_elements(p_duelle) loop
    v_id := (it->>'id')::uuid;
    v_s := (it->>'s')::double precision;
    v_w := coalesce((it->>'w')::double precision, 1);
    if v_s is null or v_s < 0 or v_s > 1 then raise exception 'ergebnis'; end if;
    v_w := greatest(0.0001, least(v_w, 100000));
    select elo, coalesce(profil, '') into rd, pv from phantome where id = v_id and art = 'verteidigung' and season = v_season;
    if not found then continue; end if;
    if pv = prof then continue; end if;   -- eigene Verteidigung zählt nicht
    e := 1.0 / (1.0 + power(10.0, (rd - r0) / 400.0));   -- Erwartung immer gegen die Elo vom Lauf-Start
    zs := zs + v_w * v_s;
    ze := ze + v_w * e;
    zw := zw + v_w;
    n_duelle := n_duelle + 1;
    if v_s >= sieg_ab then n_geknackt := n_geknackt + 1; end if;
  end loop;
  if zw = 0 then return null; end if;
  neu := r0 + k * (zs - ze) / zw;
  update spieler_elo set elo = neu, elo_max = greatest(elo_max, neu), spiele = spiele + 1,
    siege = siege + n_geknackt, duelle = duelle + n_duelle, spieler = name, aktualisiert = now()
  where profil = prof and art = 'angriff' and season = v_season;
  return jsonb_build_object('vorher', vor, 'nachher', neu, 'duelle', n_duelle, 'geknackt', n_geknackt);
end $function$;
grant execute on function public.angriff_lauf_melden(text, text, text, jsonb, integer) to anon, authenticated;

commit;

-- PostgREST soll die neuen Spalten und Funktionen gleich kennen
notify pgrst, 'reload schema';
