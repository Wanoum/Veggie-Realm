-- Blou Mint · règles d'accès, à coller une fois dans Supabase → SQL Editor → Run.
-- Ne touche à aucune donnée : seulement à qui peut lire quoi.
begin;

-- 1. Profils : chacun ne lit que le sien (l'e-mail s'y trouve). Le pseudo de l'auteur d'une recette
--    partagée passe par une fonction qui ne renvoie que lui, et seulement avec le bon lien de partage.
create or replace function public.shared_recipe_author(p_token text)
returns text language sql stable security definer set search_path = '' as $$
  select p.display_name from public.recipes r join public.profiles p on p.id = r.user_id
  where p_token <> '' and r.share_token::text = p_token limit 1
$$;
revoke all on function public.shared_recipe_author(text) from public;
grant execute on function public.shared_recipe_author(text) to anon, authenticated;

drop policy if exists "public read" on public.profiles;
drop policy if exists "own read" on public.profiles;
create policy "own read" on public.profiles for select to authenticated using ((select auth.uid()) = id);

-- 2. Recettes enregistrées : seulement une recette partagée, ou la sienne.
create or replace function public.can_save_recipe(p_recipe uuid)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.recipes r where r.id = p_recipe and (r.share_token is not null or r.user_id = (select auth.uid())))
$$;
revoke all on function public.can_save_recipe(uuid) from public;
grant execute on function public.can_save_recipe(uuid) to authenticated;
drop policy if exists "own saved insert" on public.saved_recipes;
create policy "own saved insert" on public.saved_recipes for insert to authenticated
  with check ((select auth.uid()) = user_id and public.can_save_recipe(recipe_id));

commit;
