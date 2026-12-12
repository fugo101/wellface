import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Each font loads once, the first time it is requested. The
// renderer draws a FaceModel font id with the font loaded from the same
// catalog entry that FaceModel measured it with.
class Fonts {
    // Indexed by the catalog index returned by FontCatalog.index.
    private var _loaded as Array<FontResource?>;

    function initialize() {
        _loaded = new Array<FontResource?>[FontCatalog.entries().size()];
    }

    function get(id as FontId) as FontResource {
        var index = FontCatalog.index(id);
        var font = _loaded[index];
        if (font == null) {
            font = WatchUi.loadResource(FontCatalog.entry(id).resource) as FontResource;
            _loaded[index] = font;
        }
        return font;
    }
}
