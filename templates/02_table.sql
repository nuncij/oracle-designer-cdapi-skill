-- Template: table + columns + PK + table-entity mapping via CDAPI.
set serveroutput on size unlimited
set feedback off

declare
   tab   ciotable_definition.data;
   col   ciocolumn.data;
   col0  ciocolumn.data;
   pk    cioprimary_key_constraint.data;
   kc    ciokey_component.data;
   map   ciotable_entity.data;
   st    varchar2(10);
   wa    varchar2(2000);
   n_ent number;
   n_col_id number;
begin
   select id into n_ent from ci_entities where name = '<ENTITY NAME>';

   jr_context.set_workarea('<WORKAREA>');
   cdapi.initialize('<APP>');
   cdapi.open_activity;

   tab.v.name          := '<TABLE_NAME>';  tab.i.name          := true;
   tab.v.alias         := '<ALIAS>';       tab.i.alias         := true;
   tab.v.table_type    := 'TABLE';         tab.i.table_type    := true;
   tab.v.display_title := '<Title>';       tab.i.display_title := true;
   ciotable_definition.ins(null, tab);
   dbms_output.put_line('Table ID = ' || tab.v.id);

   -- surrogate key column (mirror your site's pattern)
   col := col0;
   col.v.table_reference  := tab.v.id;   col.i.table_reference  := true;
   col.v.name             := 'ID';       col.i.name             := true;
   col.v.datatype         := 'NUMBER';   col.i.datatype         := true;
   col.v.maximum_length   := 15;         col.i.maximum_length   := true;
   col.v.decimal_places   := 0;          col.i.decimal_places   := true;
   col.v.null_indicator   := 'NOT NULL'; col.i.null_indicator   := true;
   col.v.sequence_number  := 10;         col.i.sequence_number  := true;
   -- col.v.domain_reference := <ID_DOMAIN>; col.i.domain_reference := true;
   ciocolumn.ins(null, col);
   n_col_id := col.v.id;
   dbms_output.put_line('Column ID = ' || col.v.id);

   -- further columns: copy the block above (with the col := col0 reset)

   -- primary key on ID
   pk.v.table_reference := tab.v.id;      pk.i.table_reference := true;
   pk.v.name            := '<ALIAS>_PK';  pk.i.name            := true;
   cioprimary_key_constraint.ins(null, pk);
   kc.v.constraint_reference := pk.v.id;   kc.i.constraint_reference := true;
   kc.v.column_reference     := n_col_id;  kc.i.column_reference     := true;
   kc.v.sequence_number      := 1;         kc.i.sequence_number      := true;
   ciokey_component.ins(null, kc);

   -- table <-> entity mapping (what the Database Design Transformer records)
   map.v.table_reference  := tab.v.id;  map.i.table_reference  := true;
   map.v.entity_reference := n_ent;     map.i.entity_reference := true;
   ciotable_entity.ins(null, map);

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
