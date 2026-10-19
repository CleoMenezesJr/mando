/**
 * Colour-button dot patterns, as on the physical remote:
 * red = 1 dot, green = 2 in a row, yellow = 3 in a triangle, blue = 4 in a square.
 */
namespace ColorDots {
    private Gtk.Box dot () {
        var dot = new Gtk.Box (Gtk.Orientation.HORIZONTAL, 0);
        dot.width_request = 6;
        dot.height_request = 6;
        dot.add_css_class ("color-dot");
        return dot;
    }

    private Gtk.Box centered (Gtk.Orientation orientation, int spacing) {
        var box = new Gtk.Box (orientation, spacing);
        box.halign = Gtk.Align.CENTER;
        box.valign = Gtk.Align.CENTER;
        return box;
    }

    public Gtk.Widget create (string color) {
        switch (color) {
            case "green":
                var box = centered (Gtk.Orientation.HORIZONTAL, 4);
                box.append (dot ());
                box.append (dot ());
                return box;

            case "yellow":
                var box = centered (Gtk.Orientation.VERTICAL, 4);
                var top = centered (Gtk.Orientation.HORIZONTAL, 0);
                top.append (dot ());
                var bottom = centered (Gtk.Orientation.HORIZONTAL, 4);
                bottom.append (dot ());
                bottom.append (dot ());
                box.append (top);
                box.append (bottom);
                return box;

            case "blue":
                var grid = new Gtk.Grid ();
                grid.row_spacing = 4;
                grid.column_spacing = 4;
                grid.halign = Gtk.Align.CENTER;
                grid.valign = Gtk.Align.CENTER;
                grid.attach (dot (), 0, 0, 1, 1);
                grid.attach (dot (), 1, 0, 1, 1);
                grid.attach (dot (), 0, 1, 1, 1);
                grid.attach (dot (), 1, 1, 1, 1);
                return grid;

            case "red":
            default:
                var box = centered (Gtk.Orientation.HORIZONTAL, 0);
                box.append (dot ());
                return box;
        }
    }
}
