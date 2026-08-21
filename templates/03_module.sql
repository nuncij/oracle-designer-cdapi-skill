-- Template: complete form module definition via CDAPI.
-- Discover first (see references/procedures.md): Forms language_reference and your
-- site's preference set IDs, plus window dimensions from an existing form.
set serveroutput on size unlimited
set feedback off

declare
   gm    ciogeneral_module.data;
   win   ciowindow.data;
   mun   ciospecific_mco.data;      -- NOT ciomodule_component (no ins there)
   mcn   ciomodule_component_inclusion.data;
   dtu   ciomodule_detail_table_usage.data;
   itm   ciodata_bound_item.data;
   itm0  ciodata_bound_item.data;
   psu   ciopreference_set_usage.data;
   psu0  ciopreference_set_usage.data;
   st    varchar2(10);
   wa    varchar2(2000);
   n_tab  number;
   n_lang number := <FORMS_LANGUAGE_REF>;

   procedure add_item(p_name varchar2, p_prompt varchar2, p_visible varchar2,
                      p_ins varchar2, p_upd varchar2, p_seq number, p_width number) is
      n_col number;
   begin
      select id into n_col from ci_columns
      where table_reference = n_tab and name = p_name;   -- fails on 0/2+ rows: intended
      itm := itm0;
      itm.v.module_unit_reference        := mun.v.id;  itm.i.module_unit_reference        := true;
      itm.v.detail_table_usage_reference := dtu.v.id;  itm.i.detail_table_usage_reference := true;
      itm.v.column_reference             := n_col;     itm.i.column_reference             := true;
      itm.v.name           := p_name;     itm.i.name           := true;
      itm.v.item_type      := 'DBI';      itm.i.item_type      := true;
      itm.v.display_type   := 'TEXT';     itm.i.display_type   := true;
      itm.v.prompt         := p_prompt;   itm.i.prompt         := true;
      itm.v.display_flag   := p_visible;  itm.i.display_flag   := true;
      itm.v.insert_flag    := p_ins;      itm.i.insert_flag    := true;
      itm.v.update_flag    := p_upd;      itm.i.update_flag    := true;
      itm.v.select_flag    := 'Y';        itm.i.select_flag    := true;  -- ALWAYS, or generation fails
      itm.v.usage_sequence := p_seq;      itm.i.usage_sequence := true;
      if p_width is not null then
         itm.v.display_width := p_width;  itm.i.display_width := true;  -- explicit, or layout collapses
      end if;
      ciodata_bound_item.ins(null, itm);
      dbms_output.put_line('Item ' || p_name || ' = ' || itm.v.id);
   end;

begin
   select id into n_tab from ci_table_definitions where name = '<TABLE_NAME>';

   jr_context.set_workarea('<WORKAREA>');
   cdapi.initialize('<APP>');
   cdapi.open_activity;

   gm.v.name                := '<Module name>';   gm.i.name                := true;
   gm.v.short_name          := '<FORMCODE>';      gm.i.short_name          := true;
   gm.v.purpose             := '<Purpose>';       gm.i.purpose             := true;
   gm.v.module_type         := 'GEM';             gm.i.module_type         := true;
   gm.v.general_module_type := 'DEFAULT';         gm.i.general_module_type := true;
   gm.v.language_reference  := n_lang;            gm.i.language_reference  := true;
   gm.v.top_title           := '<Title>';         gm.i.top_title           := true;
   gm.v.short_title         := '<Title>';         gm.i.short_title         := true;
   ciogeneral_module.ins(null, gm);
   dbms_output.put_line('Module = ' || gm.v.id);

   win.v.general_module_reference := gm.v.id;   win.i.general_module_reference := true;
   win.v.name       := 'WINDOW';   win.i.name       := true;
   win.v.title      := '<Title>';  win.i.title      := true;
   win.v.req_width  := 76;         win.i.req_width  := true;   -- copy an existing form
   win.v.req_height := 44;         win.i.req_height := true;
   ciowindow.ins(null, win);

   mun.v.general_module_reference := gm.v.id;  mun.i.general_module_reference := true;
   mun.v.name                := '<ALIAS>_BLOCK'; mun.i.name              := true;
   mun.v.language_reference  := n_lang;          mun.i.language_reference := true;
   mun.v.display_title       := '<Title>';       mun.i.display_title     := true;
   mun.v.rows_displayed      := 15;              mun.i.rows_displayed    := true;
   mun.v.insert_flag         := 'Y';             mun.i.insert_flag       := true;
   mun.v.update_flag         := 'Y';             mun.i.update_flag       := true;
   mun.v.delete_flag         := 'Y';             mun.i.delete_flag       := true;
   mun.v.select_flag         := 'Y';             mun.i.select_flag       := true;
   mun.v.autoquery_flag      := 'D';             mun.i.autoquery_flag    := true;
   mun.v.datasource_type     := 'TABLE';         mun.i.datasource_type   := true;
   mun.v.req_overflow        := 'WRAP LINE';     mun.i.req_overflow      := true;
   ciospecific_mco.ins(null, mun);
   dbms_output.put_line('Component = ' || mun.v.id);

   mcn.v.general_module_reference   := gm.v.id;     mcn.i.general_module_reference   := true;
   mcn.v.module_component_reference := mun.v.id;    mcn.i.module_component_reference := true;
   mcn.v.window_reference           := win.v.id;    mcn.i.window_reference           := true;
   mcn.v.mcn_for                    := 'MCO';       mcn.i.mcn_for                    := true;
   mcn.v.usage_sequence             := 10;          mcn.i.usage_sequence             := true;
   mcn.v.req_placement              := 'NEW PAGE';  mcn.i.req_placement              := true;
   ciomodule_component_inclusion.ins(null, mcn);

   dtu.v.module_unit_reference := mun.v.id;  dtu.i.module_unit_reference := true;
   dtu.v.table_reference       := n_tab;     dtu.i.table_reference       := true;
   dtu.v.usage_type            := 'BASE';    dtu.i.usage_type            := true;
   ciomodule_detail_table_usage.ins(null, dtu);

   -- items: hidden key first, then visible fields with explicit widths
   add_item('ID',     'Id',      'N', 'N', 'N', 100, null);
   add_item('<COL1>', '<Prompt>','Y', 'Y', 'Y', 10, 10);
   add_item('<COL2>', '<Prompt>','Y', 'Y', 'Y', 20, 40);

   -- preference sets: module-level and component-level (usage_for is mandatory)
   psu := psu0;
   psu.v.cielement_reference      := gm.v.id;              psu.i.cielement_reference      := true;
   psu.v.preference_set_reference := <MODULE_PREF_SET>;    psu.i.preference_set_reference := true;
   psu.v.preference_set_usage_for := 'GEM';                psu.i.preference_set_usage_for := true;
   ciopreference_set_usage.ins(null, psu);
   psu := psu0;
   psu.v.cielement_reference      := mun.v.id;             psu.i.cielement_reference      := true;
   psu.v.preference_set_reference := <COMPONENT_PREF_SET>; psu.i.preference_set_reference := true;
   psu.v.preference_set_usage_for := 'MCO';                psu.i.preference_set_usage_for := true;
   ciopreference_set_usage.ins(null, psu);

   cdapi.validate_activity(st, wa);
   dbms_output.put_line('validate = ' || st || ', warnings = ' || nvl(wa, 'none'));
   if st = 'Y' then
      cdapi.close_activity(st);
      if st = 'Y' then commit; dbms_output.put_line('COMMIT done.');
      else cdapi.abort_activity; end if;
   else
      while cdapi.stacksize > 0 loop
         dbms_output.put_line('VIOLATION: ' || cdapi.pop_instantiated_message);
      end loop;
      cdapi.abort_activity;
   end if;
exception
   when others then
      dbms_output.put_line('ERROR: ' || sqlerrm);
      while cdapi.stacksize > 0 loop
         dbms_output.put_line('MSG: ' || cdapi.pop_instantiated_message);
      end loop;
      cdapi.abort_activity;
end;
/

exit
