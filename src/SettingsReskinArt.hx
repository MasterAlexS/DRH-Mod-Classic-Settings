package mods.classic_settings;

import brain.assetRepository.AssetLoadingComponent;
import brain.assetRepository.SwfAsset;
import facade.DBFacade;
import openfl.display.DisplayObject;
import openfl.display.MovieClip;
import openfl.text.TextField;

/**
 * Handles loading and extracting original art assets from the game's town SWF.
 *
 * Rather than shipping custom PNGs or duplicate art, this class taps directly
 * into `db_UI_town.swf` from the game's art repository. This gives us the genuine
 * vector wooden plank board (`popup_base`) and the classic red ribbon banner,
 * keeping the mod lightweight and visually authentic to pre-1.0 Dungeon Rampage.
 */
class SettingsReskinArt {
	public static inline final TOWN_SWF = "Resources/Art2D/UI/db_UI_town.swf";

	public var townReady(get, never):Bool;

	var loader:Null<AssetLoadingComponent>;
	var townAsset:Null<SwfAsset>;

	public function new(facade:DBFacade, onReady:Void->Void = null, onError:String->Void = null) {
		loader = new AssetLoadingComponent(facade);
		loader.getSwfAsset(
			DBFacade.buildFullDownloadPath(TOWN_SWF),
			function(asset:SwfAsset) {
				if (loader == null) {
					return;
				}
				townAsset = asset;
				if (onReady != null) {
					onReady();
				}
			},
			function() {
				if (loader == null) {
					return;
				}
				if (onError != null) {
					onError("Failed to load " + TOWN_SWF + "; falling back to vanilla settings art.");
				}
			}
		);
	}

	function get_townReady():Bool {
		return townAsset != null;
	}

	/**
	 * Creates an instance of the town popup symbol, which contains
	 * the wooden board (`popup_base`) with its metallic borders and rivets.
	 */
	public function popup():Null<MovieClip> {
		return townSymbol("popup");
	}

	/**
	 * Extracts the wooden plank board (`popup_base`) and stops the discarded wrapper clip.
	 */
	public function woodBase():Null<DisplayObject> {
		var p = popup();
		if (p == null) {
			return null;
		}
		var base = p.getChildByName("popup_base");
		if (base != null) {
			p.removeChild(base);
		}
		p.stop();
		return base;
	}

	/**
	 * Extracts the authentic red ribbon banner from the town assets.
	 *
	 * Pulls the ribbon from `UI_town_train` (authored with Flash 9-slice scaling)
	 * so stretching it horizontally preserves the curved ends, falling back to the
	 * generic popup banner when needed.
	 */
	public function banner():Null<DisplayObject> {
		var train = townSymbol("UI_town_train");
		if (train != null) {
			for (i in 0...train.numChildren) {
				var child = train.getChildAt(i);
				if (child != null && child.width > 300 && child.width < 450 && child.height > 60 && child.height < 120) {
					train.removeChild(child);
					train.stop();
					return child;
				}
			}
			// Fallback: child index 6 is the ribbon's default depth in UI_town_train
			if (train.numChildren > 6) {
				var c6 = train.getChildAt(6);
				if (c6 != null && !Std.isOfType(c6, TextField) && c6.width > 0 && c6.height > 0) {
					train.removeChild(c6);
					train.stop();
					return c6;
				}
			}
			train.stop();
		}

		var p = popup();
		if (p != null) {
			var b = p.getChildByName("banner_title_label");
			if (b != null) {
				p.removeChild(b);
				p.stop();
				return b;
			}
			p.stop();
		}
		return null;
	}

	/**
	 * Instantiates a raw MovieClip symbol from the loaded town SWF by its exported class name.
	 */
	public function townSymbol(name:String):Null<MovieClip> {
		if (townAsset == null) {
			return null;
		}
		var type:Dynamic = townAsset.getClass(name);
		if (type == null) {
			return null;
		}
		return Std.downcast(ASCompat.createInstance(type, []), MovieClip);
	}

	public function destroy():Void {
		if (loader != null) {
			loader.destroy();
			loader = null;
		}
		townAsset = null;
	}
}
