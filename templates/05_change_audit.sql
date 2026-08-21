-- Change audit: everything a given user changed in the Designer repository since a date.
-- Usage: edit the date and username in the WITH section, run against the repository DB.
-- Purpose: after EVERY CDAPI migration verify that ONLY the intended elements changed.
set pagesize 500
set linesize 200
set feedback off

with params as (
   select to_date('<DD.MM.YYYY>','DD.MM.YYYY') d_from,
          '<USER>' username
   from dual
)
select elem_type, elem_name, changed_on, changed_by_usr from (
   select 'ENTITY' elem_type, e.name elem_name, e.date_changed changed_on, e.changed_by changed_by_usr
   from ci_entities e, params p
   where nvl(e.date_changed, e.date_created) >= p.d_from and nvl(e.changed_by, e.created_by) = p.username
   union all
   select 'ATTRIBUTE', en.name || '.' || a.name, a.date_changed, a.changed_by
   from ci_attributes a, ci_entities en, params p
   where nvl(a.date_changed, a.date_created) >= p.d_from and nvl(a.changed_by, a.created_by) = p.username
   and en.id = a.entity_reference
   union all
   select 'TABLE', t.name, t.date_changed, t.changed_by
   from ci_table_definitions t, params p
   where nvl(t.date_changed, t.date_created) >= p.d_from and nvl(t.changed_by, t.created_by) = p.username
   union all
   select 'COLUMN', tb.name || '.' || c.name, c.date_changed, c.changed_by
   from ci_columns c, ci_table_definitions tb, params p
   where nvl(c.date_changed, c.date_created) >= p.d_from and nvl(c.changed_by, c.created_by) = p.username
   and tb.id = c.table_reference
   union all
   select 'CONSTRAINT', tb.name || '.' || k.name, k.date_changed, k.changed_by
   from ci_constraints k, ci_table_definitions tb, params p
   where nvl(k.date_changed, k.date_created) >= p.d_from and nvl(k.changed_by, k.created_by) = p.username
   and tb.id = k.table_reference
   union all
   select 'MAPPING TAB-ENT', tb.name, m.date_changed, m.changed_by
   from ci_tables_entities m, ci_table_definitions tb, params p
   where nvl(m.date_changed, m.date_created) >= p.d_from and nvl(m.changed_by, m.created_by) = p.username
   and tb.id = m.table_reference
   union all
   select 'SEQUENCE', s.name, s.date_changed, s.changed_by
   from ci_sequences s, params p
   where nvl(s.date_changed, s.date_created) >= p.d_from and nvl(s.changed_by, s.created_by) = p.username
   union all
   select 'DB TRIGGER', tr.name, tr.date_changed, tr.changed_by
   from ci_database_triggers tr, params p
   where nvl(tr.date_changed, tr.date_created) >= p.d_from and nvl(tr.changed_by, tr.created_by) = p.username
   union all
   select 'PLSQL MODULE', pm.name, pm.date_changed, pm.changed_by
   from ci_plsql_modules pm, params p
   where nvl(pm.date_changed, pm.date_created) >= p.d_from and nvl(pm.changed_by, pm.created_by) = p.username
   union all
   select 'MODULE (FORM)', gm.short_name || ' ' || gm.name, gm.date_changed, gm.changed_by
   from ci_general_modules gm, params p
   where nvl(gm.date_changed, gm.date_created) >= p.d_from and nvl(gm.changed_by, gm.created_by) = p.username
   union all
   select 'COMPONENT', mc.name, mc.date_changed, mc.changed_by
   from ci_module_components mc, params p
   where nvl(mc.date_changed, mc.date_created) >= p.d_from and nvl(mc.changed_by, mc.created_by) = p.username
   union all
   select 'WINDOW', gm.short_name || '.' || w.name, w.date_changed, w.changed_by
   from ci_windows w, ci_general_modules gm, params p
   where nvl(w.date_changed, w.date_created) >= p.d_from and nvl(w.changed_by, w.created_by) = p.username
   and gm.id = w.general_module_reference
   union all
   select 'INCLUSION MCN', gm.short_name, i.date_changed, i.changed_by
   from ci_module_component_inclusions i, ci_general_modules gm, params p
   where nvl(i.date_changed, i.date_created) >= p.d_from and nvl(i.changed_by, i.created_by) = p.username
   and gm.id = i.general_module_reference
   union all
   select 'TABLE USAGE MTI', tb.name, u.date_changed, u.changed_by
   from ci_module_detail_table_usages u, ci_table_definitions tb, params p
   where nvl(u.date_changed, u.date_created) >= p.d_from and nvl(u.changed_by, u.created_by) = p.username
   and tb.id = u.table_reference
   union all
   select 'ITEM', mc.name || '.' || it.name, it.date_changed, it.changed_by
   from ci_data_bound_items it, ci_module_components mc, params p
   where nvl(it.date_changed, it.date_created) >= p.d_from and nvl(it.changed_by, it.created_by) = p.username
   and mc.id = it.module_unit_reference
   union all
   select 'PREF SET USAGE', to_char(psu.cielement_reference), psu.date_changed, psu.changed_by
   from ci_preference_set_usages psu, params p
   where nvl(psu.date_changed, psu.date_created) >= p.d_from and nvl(psu.changed_by, psu.created_by) = p.username
   union all
   select 'FOLDER/SHARE', ap.name || ': ' || to_char(fm.member_object), fm.date_changed, fm.changed_by
   from <REPO_OWNER>.i$sdd_folder_members fm, ci_application_systems ap, params p
   where nvl(fm.date_changed, fm.date_created) >= p.d_from and nvl(fm.changed_by, fm.created_by) = p.username
   and ap.id = fm.folder_reference
)
order by elem_type, elem_name;

exit


