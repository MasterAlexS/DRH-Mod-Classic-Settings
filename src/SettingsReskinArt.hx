package mods.classic_settings;

import mods.api.Context;
import openfl.display.DisplayObject;
import openfl.display.MovieClip;
import openfl.text.TextField;

/**
 * Handles loading and extracting original art assets from the game's town SWF
 * via Mod API 1.8.0 `context.art(...)`.
 *
 * Rather than shipping custom PNGs or duplicate art, this class taps directly
 * into `db_UI_town.swf` from the game's art repository. This gives us the genuine
 * vector wooden plank board (`popup_base`) and the classic red ribbon banner,
 * keeping the mod lightweight and visually authentic to pre-1.0 Dungeon Rampage.
 */
class SettingsReskinArt {
	public static inline final TOWN_SWF = "Resources/Art2D/UI/db_UI_town.swf";

	public var townReady(default, null):Bool = false;

	var context:Null<Context>;
	var disposed:Bool = false;

	public function new(context:Context, onReady:Void->Void = null) {
		this.context = context;
		context.art(TOWN_SWF, "popup", function(clip:Null<MovieClip>) {
			if (clip != null) {
				clip.stop();
			}
			if (disposed || clip == null) {
				return;
			}
			townReady = true;
			if (onReady != null) {
				onReady();
			}
		});
	}

	/**
	 * Extracts the wooden plank board (`popup_base`) and stops the discarded wrapper clip.
	 */
	public function loadWoodBase(ready:Null<DisplayObject>->Void):Void {
		if (disposed || context == null) {
			if (ready != null) {
				ready(null);
			}
			return;
		}
		context.art(TOWN_SWF, "popup", function(p:Null<MovieClip>) {
			if (p == null) {
				if (!disposed && ready != null) {
					ready(null);
				}
				return;
			}
			if (disposed) {
				p.stop();
				return;
			}
			var base = p.getChildByName("popup_base");
			if (base != null) {
				p.removeChild(base);
			}
			p.stop();
			if (ready != null) {
				ready(base);
			}
		});
	}

	/**
	 * Extracts the authentic red ribbon banner from the town assets.
	 *
	 * Pulls the ribbon from `UI_town_train` (authored with Flash 9-slice scaling)
	 * so stretching it horizontally preserves the curved ends, falling back to the
	 * generic popup banner when needed.
	 */
	public function loadBanner(ready:Null<DisplayObject>->Void):Void {
		if (disposed || context == null) {
			if (ready != null) {
				ready(null);
			}
			return;
		}
		var ctx = context;
		ctx.art(TOWN_SWF, "UI_town_train", function(train:Null<MovieClip>) {
			if (disposed) {
				if (train != null) {
					train.stop();
				}
				return;
			}
			var ribbon:Null<DisplayObject> = null;
			if (train != null) {
				for (i in 0...train.numChildren) {
					var child = train.getChildAt(i);
					if (child != null && child.width > 300 && child.width < 450 && child.height > 60 && child.height < 120) {
						train.removeChild(child);
						ribbon = child;
						break;
					}
				}
				// Fallback: child index 6 is the ribbon's default depth in UI_town_train
				if (ribbon == null && train.numChildren > 6) {
					var c6 = train.getChildAt(6);
					if (c6 != null && !Std.isOfType(c6, TextField) && c6.width > 0 && c6.height > 0) {
						train.removeChild(c6);
						ribbon = c6;
					}
				}
				train.stop();
			}
			if (ribbon != null) {
				if (ready != null) {
					ready(ribbon);
				}
				return;
			}
			ctx.art(TOWN_SWF, "popup", function(p:Null<MovieClip>) {
				if (p == null) {
					if (!disposed && ready != null) {
						ready(null);
					}
					return;
				}
				if (disposed) {
					p.stop();
					return;
				}
				var b = p.getChildByName("banner_title_label");
				if (b != null) {
					p.removeChild(b);
				}
				p.stop();
				if (ready != null) {
					ready(b);
				}
			});
		});
	}

	public function destroy():Void {
		disposed = true;
		townReady = false;
		context = null;
	}
}
