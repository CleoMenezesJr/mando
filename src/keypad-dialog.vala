public class KeypadDialog : Adw.Dialog {
    public signal void key_pressed (string name);

    construct {
        title = _ ("Numbers & Colors");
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

        var colors = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 8);
        colors.homogeneous = true;
        colors.append (make_color_button (_ ("Red button"), "RED", "color-red"));
        colors.append (make_color_button (_ ("Green button"), "GREEN", "color-green"));
        colors.append (make_color_button (_ ("Yellow button"), "YELLOW", "color-yellow"));
        colors.append (make_color_button (_ ("Blue button"), "BLUE", "color-blue"));

        var content = new Gtk.Box (Gtk.Orientation.VERTICAL, 18);
        content.margin_top = 18;
        content.margin_bottom = 24;
        content.margin_start = 18;
        content.margin_end = 18;
        content.append (grid);
        content.append (colors);

        var toolbar_view = new Adw.ToolbarView ();
        toolbar_view.add_top_bar (new Adw.HeaderBar ());
        toolbar_view.content = content;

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

    private Gtk.Button make_color_button (string label, string name, string color_class) {
        var button = new Gtk.Button ();
        button.height_request = 40;
        button.add_css_class ("color-button");
        button.add_css_class (color_class);
        button.tooltip_text = label;
        button.update_property (Gtk.AccessibleProperty.LABEL, label, -1);
        button.set_child (ColorDots.create (color_class.substring (6)));
        button.clicked.connect (() => key_pressed (name));
        return button;
    }
}
