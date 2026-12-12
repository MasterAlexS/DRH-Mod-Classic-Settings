package mods.classic_settings;

import mods.api.Context;
import mods.api.Subscription;
import mods.api.settings.Choice;
import mods.api.settings.Flag;
import mods.api.settings.Slider;

/**
 * Native settings configuration for Classic Settings, registered in `Settings -> MODS`.
 * All options apply live while the Settings menu is open.
 */
class ClassicSettingsConfig {
	public var enabled:Bool = true;
	public var woodBoard:Bool = true;
	public var redRibbon:Bool = true;
	public var classicTypography:Bool = true;
	public var textShadows:Bool = true;
	public var activeTabStyle:String = "gold";
	public var rowStripeOpacity:Float = 30.0;

	var onChanged:Null<Void->Void>;
	var subs:Array<Subscription> = [];

	var enabledFlag:Null<Flag>;
	var woodBoardFlag:Null<Flag>;
	var redRibbonFlag:Null<Flag>;
	var classicTypographyFlag:Null<Flag>;
	var textShadowsFlag:Null<Flag>;
	var activeTabChoice:Null<Choice>;
	var rowStripeSlider:Null<Slider>;

	public function new(context:Context, onChanged:Void->Void) {
		this.onChanged = onChanged;
		register(context);
	}

	function register(context:Context):Void {
		enabledFlag = context.settings.flag(
			"enabled",
			"Enabled",
			"Turn Classic Settings on or restore vanilla UI.",
			true
		);
		woodBoardFlag = context.settings.flag(
			"wood_board",
			"Wooden Board",
			"Use the classic town wooden board and corner X.",
			true
		);
		redRibbonFlag = context.settings.flag(
			"red_ribbon",
			"Red Ribbon Banner",
			"Show the classic red ribbon behind the title.",
			true
		);
		classicTypographyFlag = context.settings.flag(
			"classic_typography",
			"Classic Colors",
			"Gold titles, parchment descriptions, white values.",
			true
		);
		textShadowsFlag = context.settings.flag(
			"text_shadows",
			"Text Drop Shadows",
			"Add soft drop shadows to settings text.",
			true
		);
		activeTabChoice = context.settings.choice(
			"active_tab_style",
			"Active Tab Text",
			"Text color for the selected category tab.",
			[
				{value: "gold", label: "Classic Gold"},
				{value: "white", label: "White"}
			],
			"gold"
		);
		rowStripeSlider = context.settings.slider(
			"row_stripe_opacity",
			"Row Opacity (%)",
			"Opacity of alternating dark row stripes.",
			0,
			100,
			5,
			30,
			0
		);

		enabled = enabledFlag.value;
		woodBoard = woodBoardFlag.value;
		redRibbon = redRibbonFlag.value;
		classicTypography = classicTypographyFlag.value;
		textShadows = textShadowsFlag.value;
		activeTabStyle = normalizeTabStyle(activeTabChoice.value);
		rowStripeOpacity = clampOpacity(rowStripeSlider.value);

		subs.push(enabledFlag.onChange(function(val:Bool) {
			enabled = val;
			notifyChanged();
		}));
		subs.push(woodBoardFlag.onChange(function(val:Bool) {
			woodBoard = val;
			notifyChanged();
		}));
		subs.push(redRibbonFlag.onChange(function(val:Bool) {
			redRibbon = val;
			notifyChanged();
		}));
		subs.push(classicTypographyFlag.onChange(function(val:Bool) {
			classicTypography = val;
			notifyChanged();
		}));
		subs.push(textShadowsFlag.onChange(function(val:Bool) {
			textShadows = val;
			notifyChanged();
		}));
		subs.push(activeTabChoice.onChange(function(val:String) {
			activeTabStyle = normalizeTabStyle(val);
			notifyChanged();
		}));
		subs.push(rowStripeSlider.onChange(function(val:Float) {
			rowStripeOpacity = clampOpacity(val);
			notifyChanged();
		}));
	}

	static inline function normalizeTabStyle(val:Null<String>):String {
		return val == "white" ? "white" : "gold";
	}

	static inline function clampOpacity(val:Float):Float {
		return val < 0.0 ? 0.0 : (val > 100.0 ? 100.0 : val);
	}

	inline function notifyChanged():Void {
		if (onChanged != null) {
			onChanged();
		}
	}

	public inline function stripeAlpha():Float {
		return clampOpacity(rowStripeOpacity) / 100.0;
	}

	public function dispose():Void {
		for (sub in subs) {
			if (sub != null) {
				sub.cancel();
			}
		}
		subs = [];
		onChanged = null;
		enabledFlag = null;
		woodBoardFlag = null;
		redRibbonFlag = null;
		classicTypographyFlag = null;
		textShadowsFlag = null;
		activeTabChoice = null;
		rowStripeSlider = null;
	}
}
