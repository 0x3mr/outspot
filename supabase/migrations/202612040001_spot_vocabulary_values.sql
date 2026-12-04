-- Store tags and budgets as the stable values from lib/models/spot_vocabulary.dart.
-- Rows written before the shared vocabulary may hold display labels; map the
-- known labels to their values. Unknown free-text values are left as they are.

update public.spots
set tags = array(
  select case lower(tag)
    when 'peaceful' then 'peaceful'
    when 'good for studying' then 'good_for_studying'
    when 'affordable' then 'affordable'
    when 'outdoor' then 'outdoor'
    when 'quiet' then 'quiet'
    else tag
  end
  from unnest(tags) as tag
)
where tags && array['Peaceful', 'Good for studying', 'Affordable', 'Outdoor', 'Quiet'];

update public.spots
set budget_label = case budget_label
  when 'Free' then 'free'
  when 'Under 100 EGP' then 'under_100_egp'
  when '100–300 EGP' then '100_300_egp'
  when '300+ EGP' then '300_plus_egp'
  when 'Not specified' then null
  else budget_label
end
where budget_label in ('Free', 'Under 100 EGP', '100–300 EGP', '300+ EGP', 'Not specified');
