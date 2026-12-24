public class KeypadDialog : Adw.Dialog {
    public signal void key_pressed (string name);

    construct {
        title = _ ("Numbers");
        content_width = 450;

        var grid = new Gtk.Grid ();
        grid.row_spacing = 10;
        grid.column_spacing = 10;
        grid.column_homogeneous = true;
        grid.halign = Gtk.Align.CENTER;

        add_key (grid, 0, 0, "1", "1", null);
        add_key (grid, 1, 0, "2", "2", null);
        add_key (grid, 2, 0, "3", "3", null);
        add_key (grid, 0, 1, "4", "4", null);
        add_key (grid, 1, 1, "5", "5", null);
        add_key (grid, 2, 1, "6", "6", null);
        add_key (grid, 0, 2, "7", "7", null);
        add_key (grid, 1, 2, "8", "8", null);
        add_key (grid, 2, 2, "9", "9", null);
        add_key (grid, 0, 3, "–", "DASH", _ ("Dash"));
        add_key (grid, 1, 3, "0", "0", null);
        add_key (grid, 2, 3, "*", "ASTERISK", _ ("Asterisk"));

        grid.margin_top = 18;
        grid.margin_bottom = 24;
        grid.margin_start = 18;
        grid.margin_end = 18;

        var toolbar_view = new Adw.ToolbarView ();
        toolbar_view.add_top_bar (new Adw.HeaderBar ());
        toolbar_view.content = grid;

        child = toolbar_view;
    }

    private void add_key (Gtk.Grid grid, int column, int row, string label, string name, string? tooltip) {
        var button = new Gtk.Button.with_label (label);
        button.width_request = 76;
        button.height_request = 48;
        button.add_css_class ("pill");
        if (tooltip != null) {
            button.tooltip_text = tooltip;
        }
        button.clicked.connect (() => key_pressed (name));
        grid.attach (button, column, row, 1, 1);
    }
}
