// Fictitious ext::ui-style hooks for source_ui_action_audit demo.
void on_action_id(const char *id);
void on_click(const char *control);

void init_actions() {
  on_action_id("act_start");
  on_action_id("act_stop");
  on_action_id("act_pause");
  on_action_id("act_remove");
  on_action_id("act_copy_link");
}

void main_window::on_context_menu() {
  on_action("#act_start");
}