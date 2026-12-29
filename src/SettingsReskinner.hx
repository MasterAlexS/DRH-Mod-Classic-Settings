package mods.classic_settings;

import brain.uI.UIButton;
import brain.utils.TextUtil;
import facade.DBFacade;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.MovieClip;
import openfl.filters.BitmapFilter;
import openfl.filters.DropShadowFilter;
import openfl.filters.GlowFilter;
import openfl.text.TextField;
import openfl.text.TextFormat;
import openfl.text.TextFormatAlign;
import settings.SettingsPopup;
import settings.view.SettingsCategoryTabs;
import settings.view.SettingsList;
import settings.view.rows.SettingRow;

private typedef TextSnapshot = {
	var color:Int;
	var filters:Array<BitmapFilter>;
}

/**
 * Transforms the in-game Settings popup into the classic Dungeon Rampage aesthetic,
 * supporting live customization, lossless vanilla restoration, DRH V20, and DRH V21 `ModsTab` /
 * `ModSettings` / `OptionsMenu` section headers.
 */
class SettingsReskinner {
	static inline final BASE_WIDTH = 1360.0;
	static inline final BASE_HEIGHT = 740.0;
	static inline final BASE_CENTER_X = 425.0;
	static inline final BASE_CENTER_Y = 285.0;

	static inline final BANNER_WIDTH = 700.0;
	static inline final BANNER_HEIGHT = 128.0;
	static inline final BANNER_X = 425.0;
	static inline final BANNER_Y = -82.0;

	static inline final TITLE_PAD = 120.0;
	static inline final TITLE_Y = -147.0;
	static inline final TITLE_HEIGHT = 160.0;

	static inline final CLOSE_X = 1121.0;
	static inline final CLOSE_Y = -79.5;

	static inline final GOLD_COLOR = 0xFFCC00;
	static inline final TAN_COLOR = 0xD4C4B0;
	static inline final WHITE_COLOR = 0xFFFFFF;
	static inline final SEARCH_HINT_COLOR = 0x8A8A8A;

	static inline final INJECTED_BASE_NAME = "drh_wood_base";
	static inline final INJECTED_BANNER_NAME = "drh_banner";

	static final TITLE_SHADOW:Array<BitmapFilter> = [
		new GlowFilter(0x000000, 0.65, 4.0, 4.0, 2.0, 2),
		new DropShadowFilter(3.0, 90.0, 0x000000, 0.6, 4.0, 4.0, 1.5, 2)
	];
	static final BOLD_SHADOW:Array<BitmapFilter> = [
		new GlowFilter(0x000000, 0.65, 3.0, 3.0, 2.0, 2),
		new DropShadowFilter(2.0, 90.0, 0x000000, 0.6, 2.5, 2.5, 1.3, 2)
	];
	static final DESC_SHADOW:Array<BitmapFilter> = [
		new GlowFilter(0x000000, 0.6, 2.5, 2.5, 1.6, 2),
		new DropShadowFilter(1.5, 90.0, 0x000000, 0.55, 2.0, 2.0, 1.0, 2)
	];
	static final EMPTY_FILTERS:Array<BitmapFilter> = [];

	static final FUNCTIONAL_NAMES:Map<String, Bool> = [
		"panel_two_scroll_panel" => true,
		"slider" => true,
		"uparrow" => true,
		"downarrow" => true,
		"leftarrow" => true,
		"rightarrow" => true,
		"title_label" => true,
		"reset_button" => true,
		"reset_label" => true,
		"Reset_Label" => true,
		"close" => true,
		"custom_settings_api_paging_bar" => true,
		INJECTED_BASE_NAME => true,
		INJECTED_BANNER_NAME => true
	];

	var facade:Null<DBFacade>;
	var art:Null<SettingsReskinArt>;
	var config:ClassicSettingsConfig;
	var onListChanged:Null<Void->Void>;

	var activeClip:Null<MovieClip>;
	var styleEpoch:Int = 1;
	var lastChromeEpoch:Int = -1;

	var backdropCaptured:Bool = false;
	var origBackdropChildren:Array<DisplayObject> = [];
	var woodBaseLoading:Bool = false;
	var bannerLoading:Bool = false;

	var origPopupCaptured:Bool = false;
	var origPopupX:Float = 0.0;
	var origPopupY:Float = 0.0;

	var origTitleCaptured:Bool = false;
	var origTitleX:Float = 0.0;
	var origTitleY:Float = 0.0;
	var origTitleW:Float = 0.0;
	var origTitleH:Float = 0.0;
	var origTitleAlign:Dynamic = null;
	var origTitleSize:Dynamic = null;
	var origTitleColor:Int = WHITE_COLOR;
	var origTitleFilters:Array<BitmapFilter> = EMPTY_FILTERS;

	var origCloseCaptured:Bool = false;
	var origCloseX:Float = 0.0;
	var origCloseY:Float = 0.0;

	var origTextSnapshots:Map<TextField, TextSnapshot> = new Map();
	var styledRowsEpoch:Map<DisplayObject, Int> = new Map();
	var styledHeadersEpoch:Map<DisplayObject, Int> = new Map();
	var hookedTabs:Null<SettingsCategoryTabs>;

	public function new(facade:DBFacade, art:SettingsReskinArt, config:ClassicSettingsConfig, onListChanged:Void->Void) {
		this.facade = facade;
		this.art = art;
		this.config = config;
		this.onListChanged = onListChanged;
	}

	public function bumpStyleEpoch():Void {
		styleEpoch++;
	}

	public function clearPopupState():Void {
		activeClip = null;
		lastChromeEpoch = -1;
		backdropCaptured = false;
		origBackdropChildren = [];
		woodBaseLoading = false;
		bannerLoading = false;
		origPopupCaptured = false;
		origTitleCaptured = false;
		origTitleAlign = null;
		origTitleSize = null;
		origTitleFilters = EMPTY_FILTERS;
		origCloseCaptured = false;
		origTextSnapshots.clear();
		styledRowsEpoch.clear();
		styledHeadersEpoch.clear();
		hookedTabs = null;
	}

	public static inline function isPanelTab(name:Null<String>):Bool {
		if (name == null || name == "panel_two_scroll_panel") {
			return false;
		}
		if (!StringTools.startsWith(name, "panel_")) {
			return false;
		}
		return Std.parseInt(name.substr(6)) != null;
	}

	/**
	 * Applies classic styling (or restores vanilla styling) for the currently open popup.
	 * Only mutates chrome when `fullChrome` or `styleEpoch` changed, and only styles rows/headers
	 * not yet processed at the current `styleEpoch`.
	 */
	public function apply(clip:MovieClip, popup:Null<SettingsPopup>, fullChrome:Bool):Bool {
		if (clip == null || facade == null || art == null) {
			return false;
		}
		if (activeClip != clip) {
			clearPopupState();
			activeClip = clip;
		}
		if (!origPopupCaptured) {
			origPopupCaptured = true;
			origPopupX = clip.x;
			origPopupY = clip.y;
		}

		var wantWood = config.woodBoard && art.townReady;
		var wantRibbon = config.redRibbon && art.townReady;
		var wantColors = config.classicTypography;
		var wantShadows = config.textShadows;
		var wantStripeAlpha = config.stripeAlpha();

		if (fullChrome || lastChromeEpoch != styleEpoch) {
			lastChromeEpoch = styleEpoch;
			applyBackdrop(clip, wantWood);
			applyBannerAndTitle(clip, wantRibbon, wantColors, wantShadows);
			applyCloseButton(clip, wantWood);
			applyPopupCentering(clip, wantWood, wantRibbon);

			if (popup != null) {
				styleCategoryTabs(@:privateAccess popup.mTabs, wantColors, wantShadows);
				styleResetButton(@:privateAccess popup.mResetButton, clip, wantColors, wantShadows);
				hookTabsCallback(@:privateAccess popup.mTabs);
			} else {
				styleCategoryTabsFromClip(clip, wantColors, wantShadows);
				styleResetButtonFromClip(clip, wantColors, wantShadows);
			}
		} else if (popup != null) {
			hookTabsCallback(@:privateAccess popup.mTabs);
		}

		applyRowsAndHeaders(clip, popup, wantColors, wantShadows, wantStripeAlpha);
		return true;
	}

	function applyBackdrop(clip:MovieClip, wantWood:Bool):Void {
		if (!backdropCaptured) {
			backdropCaptured = true;
			origBackdropChildren = [];
			var i = 0;
			while (i < clip.numChildren) {
				var child = clip.getChildAt(i);
				if (child != null && !isFunctionalChild(child)) {
					origBackdropChildren.push(child);
				}
				i++;
			}
		}

		for (child in origBackdropChildren) {
			if (child != null) {
				child.visible = !wantWood;
			}
		}

		var base = clip.getChildByName(INJECTED_BASE_NAME);
		if (wantWood) {
			if (base == null && !woodBaseLoading) {
				woodBaseLoading = true;
				var sync = true;
				art.loadWoodBase(function(loaded:Null<DisplayObject>) {
					woodBaseLoading = false;
					if (loaded == null || clip != activeClip || clip.stage == null || !config.woodBoard || clip.getChildByName(INJECTED_BASE_NAME) != null) {
						return;
					}
					loaded.name = INJECTED_BASE_NAME;
					loaded.scaleX = loaded.scaleY = 1.0;
					if (loaded.width > 0) loaded.scaleX = BASE_WIDTH / loaded.width;
					if (loaded.height > 0) loaded.scaleY = BASE_HEIGHT / loaded.height;
					loaded.x = BASE_CENTER_X;
					loaded.y = BASE_CENTER_Y;
					if (Std.isOfType(loaded, DisplayObjectContainer)) {
						var doc:DisplayObjectContainer = cast loaded;
						doc.mouseEnabled = true;
						doc.mouseChildren = false;
					}
					clip.addChildAt(loaded, 0);
					loaded.visible = true;
					if (!sync) {
						applyCloseButton(clip, true);
						applyPopupCentering(clip, true, config.redRibbon && art.townReady);
					}
				});
				sync = false;
			} else if (base != null) {
				base.visible = true;
			}
		} else if (base != null) {
			base.visible = false;
		}
	}

	static function isFunctionalChild(child:DisplayObject):Bool {
		var name = child.name;
		if (name != null && (FUNCTIONAL_NAMES.exists(name) || isPanelTab(name))) {
			return true;
		}
		var mc = Std.downcast(child, MovieClip);
		return mc != null && mc.getChildByName("reset_label") != null;
	}

	function applyBannerAndTitle(clip:MovieClip, wantRibbon:Bool, wantColors:Bool, wantShadows:Bool):Void {
		var banner = clip.getChildByName(INJECTED_BANNER_NAME);
		if (wantRibbon) {
			if (banner == null && !bannerLoading) {
				bannerLoading = true;
				var sync = true;
				art.loadBanner(function(loaded:Null<DisplayObject>) {
					bannerLoading = false;
					if (loaded == null || clip != activeClip || clip.stage == null || !config.redRibbon || clip.getChildByName(INJECTED_BANNER_NAME) != null) {
						return;
					}
					loaded.name = INJECTED_BANNER_NAME;
					applyBannerScale(loaded);
					disableMouse(loaded);
					var title = clip.getChildByName("title_label");
					if (title != null && title.parent == clip) {
						clip.addChildAt(loaded, clip.getChildIndex(title));
					} else {
						clip.addChild(loaded);
					}
					if (!sync) {
						applyPopupCentering(clip, config.woodBoard && art.townReady, true);
						if (title != null && title.parent == clip) {
							bringToTop(clip, title);
						}
					}
				});
				sync = false;
			} else if (banner != null) {
				applyBannerScale(banner);
				disableMouse(banner);
				banner.visible = true;
			}
		} else if (banner != null) {
			banner.visible = false;
		}

		var titleTf = Std.downcast(clip.getChildByName("title_label"), TextField);
		if (titleTf == null) {
			return;
		}
		if (!origTitleCaptured) {
			origTitleCaptured = true;
			origTitleX = titleTf.x;
			origTitleY = titleTf.y;
			origTitleW = titleTf.width;
			origTitleH = titleTf.height;
			var fmt0 = getPrimaryFormat(titleTf);
			origTitleAlign = fmt0 != null ? fmt0.align : null;
			origTitleSize = fmt0 != null ? fmt0.size : null;
			origTitleColor = readTextColor(titleTf);
			origTitleFilters = titleTf.filters != null ? titleTf.filters.copy() : EMPTY_FILTERS;
		}

		titleTf.mouseEnabled = false;
		titleTf.wordWrap = false;
		titleTf.multiline = false;

		if (wantRibbon) {
			var titleWidth = BANNER_WIDTH - TITLE_PAD;
			var fmt = getPrimaryFormat(titleTf);
			if (fmt != null) {
				fmt.align = TextFormatAlign.CENTER;
				if (origTitleSize != null) {
					fmt.size = origTitleSize;
				}
				titleTf.defaultTextFormat = fmt;
				titleTf.setTextFormat(fmt);
			}
			titleTf.width = titleWidth;
			titleTf.height = TITLE_HEIGHT;
			titleTf.x = BANNER_X - titleWidth * 0.5;
			titleTf.y = TITLE_Y;
			if (titleTf.textWidth > titleTf.width - 4) {
				TextUtil.fitToField(titleTf, 1);
			}
			bringToTop(clip, titleTf);
		} else {
			var fmt = getPrimaryFormat(titleTf);
			if (fmt != null) {
				if (origTitleAlign != null) {
					fmt.align = origTitleAlign;
				}
				if (origTitleSize != null) {
					fmt.size = origTitleSize;
				}
				titleTf.defaultTextFormat = fmt;
				titleTf.setTextFormat(fmt);
			}
			titleTf.x = origTitleX;
			titleTf.y = origTitleY;
			titleTf.width = origTitleW;
			titleTf.height = origTitleH;
		}

		titleTf.textColor = wantColors ? GOLD_COLOR : origTitleColor;
		titleTf.filters = wantShadows ? TITLE_SHADOW : origTitleFilters;
	}

	static function disableMouse(obj:DisplayObject):Void {
		if (Std.isOfType(obj, DisplayObjectContainer)) {
			var doc:DisplayObjectContainer = cast obj;
			doc.mouseEnabled = false;
			doc.mouseChildren = false;
		}
	}

	static function bringToTop(container:DisplayObjectContainer, child:DisplayObject):Void {
		if (child.parent == container) {
			var top = container.numChildren - 1;
			if (container.getChildIndex(child) != top) {
				container.setChildIndex(child, top);
			}
		}
	}

	function applyBannerScale(banner:DisplayObject):Void {
		if (Std.isOfType(banner, DisplayObjectContainer)) {
			var doc:DisplayObjectContainer = cast banner;
			for (i in 0...doc.numChildren) {
				var child = doc.getChildAt(i);
				if (child != null) {
					child.scale9Grid = null;
				}
			}
		}
		banner.scaleX = banner.scaleY = 1.0;
		if (banner.width > 0) banner.scaleX = BANNER_WIDTH / banner.width;
		if (banner.height > 0) banner.scaleY = BANNER_HEIGHT / banner.height;
		banner.x = BANNER_X;
		banner.y = BANNER_Y;
		banner.visible = true;
	}

	function applyCloseButton(clip:MovieClip, wantWood:Bool):Void {
		var closeBtn = clip.getChildByName("close");
		if (closeBtn == null) {
			return;
		}
		if (!origCloseCaptured) {
			origCloseCaptured = true;
			origCloseX = closeBtn.x;
			origCloseY = closeBtn.y;
		}
		if (wantWood) {
			closeBtn.x = CLOSE_X;
			closeBtn.y = CLOSE_Y;
			closeBtn.visible = true;
			bringToTop(clip, closeBtn);
		} else {
			closeBtn.x = origCloseX;
			closeBtn.y = origCloseY;
		}
	}

	function applyPopupCentering(clip:MovieClip, wantWood:Bool, wantRibbon:Bool):Void {
		if (wantWood || wantRibbon) {
			var hasBounds = false;
			var minX = 0.0;
			var minY = 0.0;
			var maxX = 0.0;
			var maxY = 0.0;
			for (i in 0...clip.numChildren) {
				var child = clip.getChildAt(i);
				if (child == null || !child.visible || child.name == "panel_two_scroll_panel" || child.scrollRect != null) {
					continue;
				}
				var cb = child.getBounds(clip);
				if (cb == null || cb.width <= 0 || cb.height <= 0) {
					continue;
				}
				var x1 = cb.x;
				var y1 = cb.y;
				var x2 = cb.x + cb.width;
				var y2 = cb.y + cb.height;
				if (!hasBounds) {
					hasBounds = true;
					minX = x1;
					minY = y1;
					maxX = x2;
					maxY = y2;
				} else {
					if (x1 < minX) minX = x1;
					if (y1 < minY) minY = y1;
					if (x2 > maxX) maxX = x2;
					if (y2 > maxY) maxY = y2;
				}
			}
			if (hasBounds && facade != null) {
				var cx = (minX + maxX) * 0.5;
				var cy = (minY + maxY) * 0.5;
				clip.x = facade.viewWidth * 0.5 - cx * clip.scaleX;
				clip.y = facade.viewHeight * 0.5 - cy * clip.scaleY;
			}
		} else if (origPopupCaptured) {
			clip.x = origPopupX;
			clip.y = origPopupY;
		}
	}

	function styleCategoryTabs(tabs:Null<SettingsCategoryTabs>, wantColors:Bool, wantShadows:Bool):Void {
		if (tabs == null) {
			return;
		}
		for (btn in tabs.buttons) {
			if (btn == null || btn.root == null) {
				continue;
			}
			var selClip:Null<DisplayObject> = @:privateAccess btn.mSelectedState;
			if (selClip == null) {
				selClip = Std.downcast(ASCompat.getProperty(btn.root, "selected"), DisplayObject);
			}
			stylePanelLabels(btn.root, selClip, wantColors, wantShadows, false);
		}
	}

	function styleCategoryTabsFromClip(clip:MovieClip, wantColors:Bool, wantShadows:Bool):Void {
		var i = 0;
		while (i < clip.numChildren) {
			var child = clip.getChildAt(i);
			if (child != null && isPanelTab(child.name)) {
				var doc = Std.downcast(child, DisplayObjectContainer);
				if (doc != null) {
					var selClip = Std.downcast(ASCompat.getProperty(doc, "selected"), DisplayObject);
					stylePanelLabels(doc, selClip, wantColors, wantShadows, false);
				}
			}
			i++;
		}
	}

	function stylePanelLabels(container:DisplayObjectContainer, selClip:Null<DisplayObject>, wantColors:Bool, wantShadows:Bool, inSelected:Bool):Void {
		var nowSelected = inSelected || (selClip != null && container == selClip);
		var i = 0;
		while (i < container.numChildren) {
			var child = container.getChildAt(i);
			if (child != null) {
				var tf = Std.downcast(child, TextField);
				if (tf != null) {
					var snap = ensureTextSnapshot(tf);
					var targetColor = snap.color;
					if (nowSelected) {
						targetColor = config.activeTabStyle == "white" ? WHITE_COLOR : GOLD_COLOR;
					} else if (wantColors) {
						targetColor = GOLD_COLOR;
					}
					tf.textColor = targetColor;
					tf.filters = wantShadows ? BOLD_SHADOW : snap.filters;
				} else {
					var nested = Std.downcast(child, DisplayObjectContainer);
					if (nested != null) {
						stylePanelLabels(nested, selClip, wantColors, wantShadows, nowSelected);
					}
				}
			}
			i++;
		}
	}

	function styleResetButton(resetBtn:Null<UIButton>, clip:MovieClip, wantColors:Bool, wantShadows:Bool):Void {
		var label:Null<TextField> = null;
		if (resetBtn != null) {
			label = Std.downcast(resetBtn.label, TextField);
			if (label == null && resetBtn.root != null) {
				label = Std.downcast(resetBtn.root.getChildByName("reset_label"), TextField);
			}
		}
		if (label == null) {
			styleResetButtonFromClip(clip, wantColors, wantShadows);
			return;
		}
		applyResetLabelStyle(label, wantColors, wantShadows);
	}

	function styleResetButtonFromClip(clip:MovieClip, wantColors:Bool, wantShadows:Bool):Void {
		var topLabel = Std.downcast(clip.getChildByName("reset_label"), TextField);
		if (topLabel != null) {
			applyResetLabelStyle(topLabel, wantColors, wantShadows);
			return;
		}
		var i = 0;
		while (i < clip.numChildren) {
			var mc = Std.downcast(clip.getChildAt(i), MovieClip);
			if (mc != null) {
				var nestedLabel = Std.downcast(mc.getChildByName("reset_label"), TextField);
				if (nestedLabel != null) {
					applyResetLabelStyle(nestedLabel, wantColors, wantShadows);
					return;
				}
			}
			i++;
		}
	}

	function applyResetLabelStyle(label:TextField, wantColors:Bool, wantShadows:Bool):Void {
		var snap = ensureTextSnapshot(label);
		label.textColor = wantColors ? WHITE_COLOR : snap.color;
		label.filters = wantShadows ? BOLD_SHADOW : snap.filters;
	}

	function hookTabsCallback(tabs:Null<SettingsCategoryTabs>):Void {
		if (tabs == null || hookedTabs == tabs) {
			return;
		}
		hookedTabs = tabs;
		var origCallback = @:privateAccess tabs.mSelectionCallback;
		var listCallback = onListChanged;
		@:privateAccess tabs.mSelectionCallback = function(category:String) {
			if (origCallback != null) {
				origCallback(category);
			}
			if (listCallback != null) {
				listCallback();
			}
		};
	}

	function applyRowsAndHeaders(clip:MovieClip, popup:Null<SettingsPopup>, wantColors:Bool, wantShadows:Bool, wantStripeAlpha:Float):Void {
		var list:Null<SettingsList> = popup != null ? @:privateAccess popup.mList : null;
		var rowRoots:Map<DisplayObject, Bool> = new Map();

		if (list != null && list.rows != null) {
			var canSkipFreshRow = !wantColors && !wantShadows && Math.abs(wantStripeAlpha - 1.0) < 0.001;
			var rows = list.rows;
			for (i in 0...rows.length) {
				var row = rows[i];
				if (row == null || row.root == null) {
					continue;
				}
				rowRoots.set(row.root, true);
				if (styledRowsEpoch.get(row.root) != styleEpoch) {
					if (canSkipFreshRow && !styledRowsEpoch.exists(row.root)) {
						continue;
					}
					styleRow(row, wantColors, wantShadows, wantStripeAlpha);
					styledRowsEpoch.set(row.root, styleEpoch);
				}
			}
		}

		var scrollRoot:Null<DisplayObjectContainer> = null;
		if (list != null && @:privateAccess list.mScrollPane != null) {
			scrollRoot = @:privateAccess list.mScrollPane.root;
		} else {
			scrollRoot = Std.downcast(clip.getChildByName("panel_two_scroll_panel"), DisplayObjectContainer);
		}
		if (scrollRoot == null) {
			return;
		}

		// Style non-SettingRow children (ModSettings, OptionsMenu, CONTROLS headers)
		var canSkipFreshHeader = !wantColors && !wantShadows;
		var i = 0;
		while (i < scrollRoot.numChildren) {
			var ch = scrollRoot.getChildAt(i);
			if (ch != null && !rowRoots.exists(ch) && styledHeadersEpoch.get(ch) != styleEpoch) {
				if (canSkipFreshHeader && !styledHeadersEpoch.exists(ch)) {
					i++;
					continue;
				}
				var doc = Std.downcast(ch, DisplayObjectContainer);
				if (doc != null) {
					styleHeaderContainer(doc, wantColors, wantShadows);
				} else {
					var tf = Std.downcast(ch, TextField);
					if (tf != null) {
						styleHeaderField(tf, wantColors, wantShadows);
					}
				}
				styledHeadersEpoch.set(ch, styleEpoch);
			}
			i++;
		}
	}

	function styleRow(row:SettingRow, wantColors:Bool, wantShadows:Bool, wantStripeAlpha:Float):Void {
		if (row == null || row.root == null) {
			return;
		}
		var isNotice = (row.definition == null && !row.root.buttonMode);

		var nameLabel:Null<TextField> = @:privateAccess row.mNameLabel;
		if (nameLabel != null) {
			var snap = ensureTextSnapshot(nameLabel);
			if (isNotice) {
				nameLabel.textColor = wantColors ? TAN_COLOR : snap.color;
				nameLabel.filters = wantShadows ? DESC_SHADOW : snap.filters;
			} else {
				nameLabel.textColor = wantColors ? GOLD_COLOR : snap.color;
				nameLabel.filters = wantShadows ? BOLD_SHADOW : snap.filters;
			}
		}

		var descLabel:Null<TextField> = @:privateAccess row.mDescriptionLabel;
		if (descLabel != null) {
			var snap = ensureTextSnapshot(descLabel);
			descLabel.textColor = wantColors ? TAN_COLOR : snap.color;
			descLabel.filters = wantShadows ? DESC_SHADOW : snap.filters;
		}

		var valLabel:Null<TextField> = @:privateAccess row.mValueLabel;
		if (valLabel != null) {
			var snap = ensureTextSnapshot(valLabel);
			valLabel.textColor = wantColors ? WHITE_COLOR : snap.color;
			valLabel.filters = wantShadows ? BOLD_SHADOW : snap.filters;
		}

		var r1 = row.root.getChildByName("dark_row_1");
		if (r1 != null) r1.alpha = wantStripeAlpha;
		var r2 = row.root.getChildByName("dark_row_2");
		if (r2 != null) r2.alpha = wantStripeAlpha;

		styleRemainingRowTextFields(row.root, nameLabel, descLabel, valLabel, wantShadows);
	}

	function styleRemainingRowTextFields(container:DisplayObjectContainer, known1:Null<TextField>, known2:Null<TextField>, known3:Null<TextField>, wantShadows:Bool):Void {
		var i = 0;
		while (i < container.numChildren) {
			var child = container.getChildAt(i);
			if (child != null) {
				var tf = Std.downcast(child, TextField);
				if (tf != null) {
					if (tf != known1 && tf != known2 && tf != known3 && !isEditableOrHintField(tf)) {
						var snap = ensureTextSnapshot(tf);
						tf.filters = wantShadows ? DESC_SHADOW : snap.filters;
					}
				} else {
					var nested = Std.downcast(child, DisplayObjectContainer);
					if (nested != null) {
						styleRemainingRowTextFields(nested, known1, known2, known3, wantShadows);
					}
				}
			}
			i++;
		}
	}

	function styleHeaderContainer(container:DisplayObjectContainer, wantColors:Bool, wantShadows:Bool):Void {
		var i = 0;
		while (i < container.numChildren) {
			var child = container.getChildAt(i);
			if (child != null) {
				var tf = Std.downcast(child, TextField);
				if (tf != null) {
					styleHeaderField(tf, wantColors, wantShadows);
				} else {
					var nested = Std.downcast(child, DisplayObjectContainer);
					if (nested != null) {
						styleHeaderContainer(nested, wantColors, wantShadows);
					}
				}
			}
			i++;
		}
	}

	function styleHeaderField(tf:TextField, wantColors:Bool, wantShadows:Bool):Void {
		if (isEditableOrHintField(tf)) {
			return;
		}
		var snap = ensureTextSnapshot(tf);
		tf.textColor = wantColors ? GOLD_COLOR : snap.color;
		tf.filters = wantShadows ? BOLD_SHADOW : snap.filters;
	}

	function isEditableOrHintField(tf:TextField):Bool {
		var rawType:Dynamic = tf.type;
		if (tf.selectable || rawType == 1 || Std.string(rawType) == "input") {
			return true;
		}
		var snap = ensureTextSnapshot(tf);
		return snap.color == SEARCH_HINT_COLOR;
	}

	function ensureTextSnapshot(tf:TextField):TextSnapshot {
		var existing = origTextSnapshots.get(tf);
		if (existing != null) {
			return existing;
		}
		var snap:TextSnapshot = {
			color: readTextColor(tf),
			filters: tf.filters != null ? tf.filters.copy() : EMPTY_FILTERS
		};
		origTextSnapshots.set(tf, snap);
		return snap;
	}

	static function readTextColor(tf:TextField):Int {
		if (tf.length > 0) {
			var fmt = tf.getTextFormat(0, 1);
			if (fmt != null && fmt.color != null) {
				return fmt.color;
			}
		}
		return tf.textColor;
	}

	static function getPrimaryFormat(tf:TextField):Null<TextFormat> {
		var fmt = tf.defaultTextFormat;
		if (fmt == null && tf.length > 0) {
			fmt = tf.getTextFormat(0, 1);
		} else if (fmt == null) {
			fmt = tf.getTextFormat();
		}
		return fmt;
	}

	public function destroy():Void {
		clearPopupState();
		onListChanged = null;
		facade = null;
		art = null;
	}
}
