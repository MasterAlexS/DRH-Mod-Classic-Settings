package mods.classic_settings;

import facade.DBFacade;
import mods.api.Context;
import mods.api.Mod;
import openfl.display.DisplayObject;
import openfl.display.DisplayObjectContainer;
import openfl.display.MovieClip;
import openfl.display.Stage;
import openfl.events.Event;
import settings.SettingsPopup;
import stateMachine.mainStateMachine.TownState;
import town.HomeState;
import town.TownStateMachine;

/**
 * Main entry point for the Classic Settings mod.
 *
 * Uses event-driven hooks on the popup layer (`Layer 105`) and `Event.RENDER`
 * to reskin `SettingsPopup` without polling or visual flicker.
 */
class Main extends Mod {
	static inline final POPUP_LAYER = 105;

	var context:Null<Context>;
	var facade:Null<DBFacade>;
	var stage:Null<Stage>;
	var popupLayer:Null<DisplayObjectContainer>;

	var config:Null<ClassicSettingsConfig>;
	var art:Null<SettingsReskinArt>;
	var reskinner:Null<SettingsReskinner>;

	var activeClip:Null<MovieClip>;
	var activePopup:Null<SettingsPopup>;
	var activeScrollRoot:Null<DisplayObjectContainer>;

	var renderScheduled:Bool = false;
	var pendingFullApply:Bool = false;

	override public function init(context:Context):Void {
		this.context = context;
		config = new ClassicSettingsConfig(context, onConfigChanged);
	}

	override public function ready(context:Context):Void {
		facade = context.core.facade;
		if (facade == null) {
			return;
		}

		stage = facade.stageRef;
		if (stage == null && context.overlay != null) {
			stage = context.overlay.stage;
		}

		art = new SettingsReskinArt(facade, onArtReady, logWarn);
		reskinner = new SettingsReskinner(facade, art, config, onListContentChanged);

		if (facade.sceneGraphManager != null) {
			popupLayer = facade.sceneGraphManager.getLayer(POPUP_LAYER);
			if (popupLayer != null) {
				popupLayer.addEventListener(Event.ADDED, onPopupLayerAdded);
			}
		}

		context.log("Classic Settings mod loaded.");
	}

	override public function dispose():Void {
		if (renderScheduled && stage != null) {
			stage.removeEventListener(Event.RENDER, onRenderPass);
		}
		renderScheduled = false;
		pendingFullApply = false;

		if (popupLayer != null) {
			popupLayer.removeEventListener(Event.ADDED, onPopupLayerAdded);
			popupLayer = null;
		}

		detachActivePopup();

		if (reskinner != null) {
			reskinner.destroy();
			reskinner = null;
		}
		if (art != null) {
			art.destroy();
			art = null;
		}
		if (config != null) {
			config.dispose();
			config = null;
		}

		stage = null;
		facade = null;
		context = null;
	}

	function detachActivePopup():Void {
		if (activeClip != null) {
			activeClip.removeEventListener(Event.REMOVED_FROM_STAGE, onPopupRemoved);
			activeClip = null;
		}
		activePopup = null;
		activeScrollRoot = null;
		if (reskinner != null) {
			reskinner.clearPopupState();
		}
	}

	function onPopupLayerAdded(event:Event):Void {
		var target = Std.downcast(event.target, DisplayObject);
		if (target == null) {
			return;
		}

		var mc = Std.downcast(target, MovieClip);
		if (mc != null && isSettingsPopupClip(mc)) {
			if (activeClip != null && activeClip != mc) {
				detachActivePopup();
			}
			activeClip = mc;
			activeClip.addEventListener(Event.REMOVED_FROM_STAGE, onPopupRemoved);
			activePopup = resolveSettingsPopup(mc);
			activeScrollRoot = Std.downcast(mc.getChildByName("panel_two_scroll_panel"), DisplayObjectContainer);
			scheduleRender(true);
			return;
		}

		if (activeClip == null) {
			return;
		}

		if (activeScrollRoot == null) {
			activeScrollRoot = Std.downcast(activeClip.getChildByName("panel_two_scroll_panel"), DisplayObjectContainer);
		}
		if (activeScrollRoot != null && (target == activeScrollRoot || target.parent == activeScrollRoot || activeScrollRoot.contains(target))) {
			scheduleRender(false);
		} else if (target.parent == activeClip && SettingsReskinner.isPanelTab(target.name)) {
			scheduleRender(true);
		}
	}

	function onPopupRemoved(_:Event):Void {
		pendingFullApply = false;
		detachActivePopup();
	}

	function onArtReady():Void {
		if (reskinner != null) {
			reskinner.bumpStyleEpoch();
		}
		if (activeClip != null && activeClip.stage != null) {
			scheduleRender(true);
		}
	}

	function onConfigChanged():Void {
		if (reskinner != null) {
			reskinner.bumpStyleEpoch();
		}
		if (activeClip != null && activeClip.stage != null) {
			scheduleRender(true);
		}
	}

	function onListContentChanged():Void {
		if (activeClip != null && activeClip.stage != null) {
			scheduleRender(false);
		}
	}

	function scheduleRender(full:Bool):Void {
		if (full) {
			pendingFullApply = true;
		}
		if (stage == null) {
			return;
		}
		if (!renderScheduled) {
			renderScheduled = true;
			stage.addEventListener(Event.RENDER, onRenderPass);
		}
		stage.invalidate();
	}

	function onRenderPass(_:Event):Void {
		if (stage != null) {
			stage.removeEventListener(Event.RENDER, onRenderPass);
		}
		renderScheduled = false;
		var doFull = pendingFullApply;
		pendingFullApply = false;

		if (activeClip == null || activeClip.stage == null || reskinner == null) {
			return;
		}
		if (activePopup == null) {
			activePopup = resolveSettingsPopup(activeClip);
		}
		if (activeScrollRoot == null) {
			activeScrollRoot = Std.downcast(activeClip.getChildByName("panel_two_scroll_panel"), DisplayObjectContainer);
		}
		reskinner.apply(activeClip, activePopup, doFull);
	}

	function logWarn(msg:String):Void {
		if (context != null) {
			context.log(msg);
		}
	}

	/**
	 * Locates the logical SettingsPopup instance from the popup wrapper (`UIObject`)
	 * or falls back to the game's state machine / HUD references.
	 */
	function resolveSettingsPopup(mc:MovieClip):Null<SettingsPopup> {
		if (mc != null && mc.parent != null) {
			var direct = Std.downcast(ASCompat.getProperty(mc.parent, "UIObject"), SettingsPopup);
			if (direct != null) {
				return direct;
			}
		}
		if (facade == null) {
			return null;
		}

		var state:Dynamic = facade.mainStateMachine != null ? facade.mainStateMachine.currentState : null;
		if (state != null) {
			if (Std.isOfType(state, TownState)) {
				var ts:TownState = cast state;
				var tsm:TownStateMachine = ts.townStateMachine;
				if (tsm != null) {
					var sub = Std.downcast(tsm.currentState, HomeState);
					if (sub != null) {
						var p = @:privateAccess sub.mSettingsPopup;
						if (p != null) {
							return p;
						}
					}
					var hs:Null<HomeState> = @:privateAccess tsm.mHomeState;
					if (hs != null) {
						var p = @:privateAccess hs.mSettingsPopup;
						if (p != null) {
							return p;
						}
					}
				}
			}
		}

		var hud:Dynamic = facade.hud;
		if (hud != null) {
			var p:Dynamic = Reflect.field(hud, "mSettingsPopup");
			var typed = Std.downcast(p, SettingsPopup);
			if (typed != null) {
				return typed;
			}
		}

		return null;
	}

	static function isSettingsPopupClip(mc:MovieClip):Bool {
		return mc.getChildByName("panel_two_scroll_panel") != null || mc.getChildByName("panel_2") != null;
	}
}
