package;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.FlxState;
import flixel.input.touch.FlxTouch;
import flixel.math.FlxMath;
import flixel.sound.FlxSound;
import flixel.system.scaleModes.StageSizeScaleMode;
import flixel.util.FlxColor;
import foxlite.FoxCamera;
import foxlite.FoxScene;
import foxlite.FoxShader;
import foxlite.material.FoxMaterial;
import foxlite.renderer.FoxRenderer;
import lime.graphics.bgfx.BGFX;
import openfl.geom.Vector3D;
import openfl.media.Sound;
import openfl.utils.Assets;

enum abstract View(Int) from Int to Int
{
	var FIRST_PERSON = 0;
	var BEHIND = 1;
	var FRONT = 2;
}

#if emscripten
@:cppFileCode('#include <emscripten/html5.h>')
#end
class LadderState extends FlxState
{
	static inline final TICK:Float = 0.05;

	/** How far a fall doesn't hurt. **/
	static inline final SAFE_FALL:Float = 3;

	/** The mod has a deadly liquid that far under the player. **/
	static inline final LIQUID_BELOW:Float = 110;
	static inline final FLOOD_VIDEO:Float = 3.266;
	static inline final FLOOD_FRAMES:Int = 98;
	static inline final FLOOD_END:Float = 6.266;

	/** It starts 10 seconds of climbing below where it turns blue. **/
	static inline final START_Y:Float = Tower.PEAK_Y - 10 * 20 * 0.1176;

	static inline final PLAYER_Z:Float = 9.5125;
	static inline final FOV:Float = 70;
	static inline final FAST_FOV:Float = 7;
	static inline final HAND_FOV:Float = 70;

	final steps:Array<Sound> = [];

	var scene:FoxScene;
	var camera3D:FoxCamera;
	var tower:Tower;
	var player:Player;
	var playerMaterial:FoxMaterial;
	var handMaterial:FoxMaterial;
	var hand:Hand;
	var walker:Walker;
	var peak:Peak;

	var calm:FlxSound;
	var song:FlxSound;

	var x:Float = Tower.AXIS;
	var y:Float = START_Y;
	var z:Float = PLAYER_Z;
	var untilTick:Float = 0;
	var started:Bool = false;
	var walked:Float = 0;
	var nextStep:Int = 1;
	var lastTouches:Int = 0;
	var lastRoll:Float = 0;
	var shakeMove:Vector3D = new Vector3D();
	var shakeTurn:Vector3D = new Vector3D();
	/** Ticks since it turned blue, or less than 0. **/
	var ticks:Float = -1;
	var clock:Float = 0;
	var view:View = FIRST_PERSON;
	var pitch:Float = 60;
	var yaw:Float = 180;

	/** `LADDER_DEMO=view,ticks,pitch,yaw,1 to 3` climbs by itself from there, for screenshots, crouched, fast or tired. `LADDER_AT=x,y,z` lets it stand there instead. **/
	static var demoStarted:Bool = false;
	static var debugStats:Bool = false;

	/** Where it was before the window changed its size. **/
	static var resume:Null<{y:Float, x:Float, z:Float, ticks:Float, clock:Float, pitch:Float, yaw:Float, view:View, scroll:Float, paused:Bool}> = null;
	var hud:Hud;
	var pause:Menu;

	var captions:Captions;

	/** What is over everything at the start: black, or the light it just reached. **/
	var cover:FlxSprite;
	var coverTime:Float = 0;
	var covered:Float = 0;
	static var arrived:Bool = false;

	/** Whether the song still fades out with that light. **/
	var glowing:Bool = false;

	/** The death screen. **/
	var over:Null<Menu> = null;

	/** Seconds since the liquid got it, or less than 0. **/
	var flooded:Float = -1;

	var cutscene:FlxSprite;
	var frame:Int = -1;

	var debris:Debris;
	final vitals:Vitals = new Vitals();
	final stones:Array<Sound> = [];
	var hurtSound:Sound;

	// How high the eyes are, and how much walking moves the view, in this tick and the last one
	var eyes:Float = Player.EYES;
	var lastEyes:Float = Player.EYES;
	var bob:Float = 0;
	var lastBob:Float = 0;
	var walkedOnGround:Float = 0;
	var lastWalkedOnGround:Float = 0;
	var demo:Bool = false;
	var demoFrames:Int = 0;
	var demoCrouch:Bool = false;
	var demoSprint:Bool = false;
	var demoStands:Bool = false;

	override function create():Void
	{
		super.create();
		// One pixel of the game is one of the screen
		if (!(FlxG.scaleMode is StageSizeScaleMode))
			FlxG.scaleMode = new StageSizeScaleMode();
		FlxG.mouse.useSystemCursor = true;
		lockMouse(false);
		FlxG.autoPause = false;

		FoxRenderer.initLibs();

		scene = new FoxScene(FlxG.width, FlxG.height);
		scene.scrollFactor.set();
		add(scene);

		camera3D = new FoxCamera(0, 0, 0, FlxColor.BLACK);
		camera3D.near = 0.05;
		camera3D.far = 600;
		scene.foxCameras.push(camera3D);

		final blocks:FoxShader = Peak.blockShader();
		inline function block(id:String):FoxMaterial
			return FoxMaterial.create(blocks, ['bitmap' => Files.block(id)]);
		tower = new Tower(scene, id -> block(id), block('belowland:steel_ladder'));

		playerMaterial = FoxMaterial.create(Peak.playerShader(), ['bitmap' => Files.skin()]);
		player = new Player(playerMaterial);
		scene.add(player);
		handMaterial = FoxMaterial.create(playerMaterial.shader, ['bitmap' => Files.skin()]);
		hand = new Hand(handMaterial);

		if (resume != null)
		{
			x = resume.x;
			y = resume.y;
			z = resume.z;
			clock = resume.clock;
			pitch = resume.pitch;
			yaw = resume.yaw;
			view = resume.view;
		}
		peak = new Peak(scene, camera3D, y);
		player.setGroup(peak.group);
		playerMaterial.textures.set('DepthSampler', scene.renderTargets.get('default').depthBuffer);
		handMaterial.setParam('uWalls', 0.0);
		debris = new Debris(tower, blocks);
		scene.add(debris);
		hand.groups = [peak.frontGroup];
		scene.add(hand);
		walker = new Walker(tower, x, y, z);

		for (i in 1...6)
			steps.push(Files.sound('step$i'));
		for (i in 1...5)
			stones.push(Files.sound('stone$i'));
		hurtSound = Files.sound('hurt');
		calm = FlxG.sound.load(Files.sound('calm'), 0, true);
		song = FlxG.sound.load(Files.song(), 0, true);
		calm.play();
		if (resume == null)
			FlxG.sound.play(Files.sound('start'));

		hud = new Hud(peak.vines);
		add(hud);
		add(captions = new Captions(hud.size));
		cover = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		cover.origin.set();
		cover.scale.set(FlxG.width, FlxG.height);
		add(cover);
		if (resume == null)
		{
			cover.color = arrived ? 0xFFD1FFFF : FlxColor.BLACK;
			glowing = arrived;
			if (glowing)
				song.play(true, Peak.END * 50);
			covered = coverTime = arrived ? 3 : 1.6;
			captions.say('I have to climb up to get out of this place.');
		}
		cover.alpha = covered > 0 ? 1 : 0;
		arrived = false;
		pause = Menu.pause(hud.size, [
			{text: 'Back to Game', click: () -> setPaused(false)},
			{text: 'Restart', click: () -> {
				rememberMouse();
				FlxG.resetState();
			}},
			{text: 'Exit Game', click: () -> lime.system.System.exit(0)}
		]);
		pause.visible = false;
		pause.active = false; // Its buttons would also be clicked when it isn't seen
		add(pause);
		final wasPaused:Bool = resume != null && resume.paused;
		if (resume != null)
		{
			peak.scroll = resume.scroll;
			started = true;
			if (resume.ticks >= 0)
				turnBlue(resume.ticks);
			resume = null;
		}

		final start:Null<String> = demoStarted ? null : Sys.getEnv('LADDER_DEMO');
		if (start != null)
		{
			demoStarted = true;
			demo = true;
			final values:Array<Float> = [for (value in start.split(',')) Std.parseFloat(value)];
			view = Std.int(values[0]);
			pitch = values[2];
			yaw = values[3];
			demoCrouch = values[4] == 1;
			demoSprint = values[4] >= 2;
			final at:Null<String> = Sys.getEnv('LADDER_AT');
			if (at != null)
			{
				final from:Array<Float> = [for (value in at.split(',')) Std.parseFloat(value)];
				walker = new Walker(tower, x = from[0], y = from[1], z = from[2]);
				demoStands = true;
			}
			if (values[4] == 3)
				walker.stamina.left = 20;
			if (values[1] >= 0)
				turnBlue(values[1]);
		}
		else
			lockMouse(true);

		FlxG.stage.window.onMouseMoveRelative.add(look);
		updateWorld(0);
		if (wasPaused)
			setPaused(true);
	}

	/** On phones and the web, only after a click of a real one. **/
	static var usesMouse:Bool = #if desktop true #else false #end;

	static function lockMouse(value:Bool):Void
	{
		FlxG.stage.window.mouseLock = value && usesMouse;
		FlxG.mouse.visible = false;
	}

	#if emscripten
	var hadMouse:Bool = false;

	@:functionCode('
		EmscriptenPointerlockChangeEvent state;
		return emscripten_get_pointerlock_status(&state) == EMSCRIPTEN_RESULT_SUCCESS && state.isActive;
	')
	static function holdsMouse():Bool
		return false;
	#end

	/** Where it was in the last menu, from 0 to 1. **/
	static var mouseX:Float = 0.5;

	static var mouseY:Float = 0.5;

	static function rememberMouse():Void
	{
		mouseX = FlxMath.bound(FlxG.mouse.viewX / FlxG.width, 0, 1);
		mouseY = FlxMath.bound(FlxG.mouse.viewY / FlxG.height, 0, 1);
	}

	/** It's where it was left in the last menu. **/
	static function showMouse():Void
	{
		#if desktop
		FlxG.stage.window.warpMouse(Math.round(FlxG.stage.window.width * mouseX), Math.round(FlxG.stage.window.height * mouseY));
		#end
		FlxG.mouse.visible = true;
	}

	function setPaused(value:Bool):Void
	{
		pause.visible = value;
		if (!value)
			rememberMouse();
		lockMouse(!value);
		if (value)
			showMouse();
		if (value)
			FlxG.sound.pause();
		else
			FlxG.sound.resume();
	}

	function look(x:Float, y:Float):Void
	{
		if (FlxG.stage.window.mouseLock && touches() == 0)
			turn(x, y, 0.15);
	}

	function turn(x:Float, y:Float, speed:Float):Void
	{
		if (demo || over != null || flooded >= 0)
			return;
		yaw -= x * speed;
		pitch = FlxMath.bound(pitch - y * speed, -89, 89);
	}

	/** Without a keyboard: a finger climbs and looks around, two go fast, and three change the view. **/
	static function touches():Int
	{
		var count:Int = 0;
		for (touch in FlxG.touches.list)
			if (touch.pressed)
				count++;
		return count;
	}

	function turnBlue(from:Float):Void
	{
		trace('Blue at Y ${Math.round(y * 1000) / 1000}, after ${Math.round(clock * 100) / 100} seconds');
		ticks = from;
		// The mod lets nothing else be heard in this part
		FlxG.sound.list.forEachAlive(sound -> sound.stop());
		song.play(true, from * 50);
		glowing = false;
	}

	override function update(elapsed:Float):Void
	{
		if (FlxG.keys.justPressed.F11)
			FlxG.fullscreen = !FlxG.fullscreen;
		if (FlxG.keys.justPressed.ESCAPE && over == null && flooded < 0)
			setPaused(!pause.visible);
		#if emscripten
		// The browser takes the mouse back with Escape, and the game doesn't get that key
		final held:Bool = holdsMouse();
		if (hadMouse && !held && !pause.visible && over == null && flooded < 0)
			setPaused(true);
		hadMouse = held;
		#end
		if (pause.visible)
		{
			pause.update(elapsed);
			return;
		}

		// Minecraft ignores these too while a screen is open
		final playing:Bool = over == null && flooded < 0;
		hud.locked = !playing;
		if (playing && (FlxG.keys.justPressed.F5 || touches() >= 3 && lastTouches < 3))
			view = (view + 1) % 3;
		lastTouches = touches();
		final finger:Null<FlxTouch> = FlxG.touches.getFirst();
		if (finger != null && !finger.justPressed && lastTouches == 1)
			turn(finger.deltaViewX, finger.deltaViewY, 0.12 * 1080 / FlxG.height);
		if (playing && FlxG.keys.justPressed.F1)
			hud.visible = captions.visible = !hud.visible;
		if (FlxG.keys.justPressed.F3)
			BGFX.setDebug((debugStats = !debugStats) ? BGFX.DEBUG_STATS : 0);
		// Fingers click too
		if (FlxG.mouse.justPressed && over == null && FlxG.touches.list.length == 0)
			FlxG.stage.window.mouseLock = usesMouse = true;

		clock += elapsed;
		final pull:Float = Peak.pull(ticks);
		if (pull > 0)
			pitch = FlxMath.lerp(pitch, 65, 1 - Math.exp(-Math.min(elapsed, 0.1) * 2.2 * pull));
		if (demo && clock >= 1)
		{
			demoFrames++;
			if (clock >= 3 && clock - elapsed < 3)
				trace('Y ${Math.round(y * 100) / 100}, ${Math.round(demoFrames / 2)} FPS at ${FlxG.width}x${FlxG.height}');
		}
		if (flooded < 0)
			climb(elapsed);
		covered = Math.max(0, covered - elapsed);
		cover.alpha = covered > 0 ? Math.pow(covered / coverTime, 2) : 0;
		if (ticks >= Peak.END)
		{
			arrived = true;
			FlxG.resetState();
			return;
		}
		if (flooded >= 0)
			updateFlood(elapsed);
		updateWorld(elapsed);
		if (over != null)
		{
			// Like Minecraft, it can be clicked after a second
			if (flooded < 0 && !over.enabled && vitals.deadFor >= 20)
				over.enabled = true;
		}
		super.update(elapsed);
	}

	function climb(elapsed:Float):Void
	{
		untilTick += Math.min(elapsed, 0.25);
		while (untilTick >= TICK)
		{
			untilTick -= TICK;
			tick();
		}
		final part:Float = untilTick / TICK;
		x = FlxMath.lerp(walker.lastX, walker.x, part);
		y = FlxMath.lerp(walker.lastY, walker.y, part);
		z = FlxMath.lerp(walker.lastZ, walker.z, part);

		if (ticks >= 0)
			ticks += elapsed * 20;
		else if (y >= Tower.PEAK_Y)
		{
			turnBlue(0);
			captions.say('Something up there is pulling me in.');
		}

		player.pose(part, pitch, yaw, crouching(), vitals.fallenOver(part));
	}

	function tick():Void
	{
		if (Sys.getEnv('LADDER_LOG') != null)
			Sys.println('AT ${Math.round(clock * 100) / 100} ${Math.round(walker.x * 1000) / 1000} ${Math.round(walker.y * 1000) / 1000} ${Math.round(walker.z * 1000) / 1000} ${walker.onLadder} ${walker.stamina.boosting} $view');
		inline function axis(more:Bool, less:Bool):Float
			return (more ? 1 : 0) - (less ? 1 : 0);
		final keys = FlxG.keys;
		final up:Bool = demo && !demoStands || touches() > 0;
		final fly:Bool = demo && !demoStands || keys.pressed.SPACE;
		final sprint:Bool = demoSprint || !demo && (keys.pressed.CONTROL #if web || keys.pressed.R /* Ctrl+W closes the tab */ #end || touches() >= 2);
		// It holds on until the first step
		started = started || demo || up || keys.anyPressed([W, A, S, D, UP, LEFT, DOWN, RIGHT, SPACE]);
		peak.tick(walker.y, clock);
		debris.tick();
		vitals.tick();
		hud.shakeHearts(vitals);
		if (!started)
		{
			player.tick(0, 0, yaw);
			return;
		}
		final alive:Bool = !vitals.isDead();
		walker.tick(!alive ? 0 : up ? 1 : axis(keys.anyPressed([W, UP]), keys.anyPressed([S, DOWN])),
			alive ? axis(keys.anyPressed([D, RIGHT]), keys.anyPressed([A, LEFT])) : 0, (demo ? 180 : yaw) * Math.PI / 180, alive && fly,
			alive && keys.pressed.SHIFT, alive && sprint, ticks >= 0);

		final movedX:Float = walker.x - walker.lastX;
		final movedY:Float = walker.y - walker.lastY;
		final movedZ:Float = walker.z - walker.lastZ;
		player.tick(movedX, movedZ, yaw);
		moveView(Math.sqrt(movedX * movedX + movedZ * movedZ));
		if (walker.landed > 0)
			land(walker.landed);
		else if (alive && ticks < 0 && walker.falling() >= LIQUID_BELOW)
			flood();
		step(movedX, movedY, movedZ);
	}

	/** What Camera.tick, with what the mod changes in it, and Player.aiStep do. **/
	function moveView(moved:Float):Void
	{
		lastEyes = eyes;
		eyes = crouching() ? Player.SNEAK_EYES : Player.EYES;
		lastBob = bob;
		bob += ((walker.onGround && !vitals.isDead() ? Math.min(0.1, moved) : 0) - bob) * 0.4;
		lastWalkedOnGround = walkedOnGround;
		walkedOnGround += moved * 0.6;
	}

	/** Like Minecraft, there is a step every 1.67 blocks, that sounds like what is under the feet. **/
	function step(x:Float, y:Float, z:Float):Void
	{
		final under:Int = Math.floor(walker.y - 0.2);
		final ladder:Bool = Tower.hasLadder(Math.floor(walker.x), under, Math.floor(walker.z));
		final block:Null<String> = blockUnder();
		walked += 0.6 * Math.sqrt(x * x + z * z + (ladder ? y * y : 0));
		if (walked <= nextStep || !(ladder || block != null && walker.onGround) || walker.crouching && walker.onGround)
			return;
		nextStep = Std.int(walked) + 1;
		if (Sys.getEnv('LADDER_LOG') != null)
			Sys.println('STEP ${ladder ? 'ladder' : block} at $clock');
		if (ticks < 0)
			FlxG.sound.play(FlxG.random.getObject(ladder ? steps : stones), 0.15).pitch = ladder ? 1 : pitchOf(block);
	}

	function blockUnder():Null<String>
	{
		// Also when only an edge of the player stands on something
		final y:Int = Math.floor(walker.y - 0.2);
		for (offset in [[0.0, 0.0], [0.3, 0.0], [-0.3, 0.0], [0.0, 0.3], [0.0, -0.3], [0.3, 0.3], [-0.3, 0.3], [0.3, -0.3], [-0.3, -0.3]])
		{
			final block:Null<String> = tower.blockAt(Math.floor(walker.x + offset[0]), y, Math.floor(walker.z + offset[1]));
			if (block != null)
				return block;
		}
		return null;
	}

	/** Metal sounds higher. **/
	static inline function pitchOf(block:Null<String>):Float
		return block == 'belowland:titanium_plating' ? 1.5 : 1;

	/** What LivingEntity.checkFallDamage and causeFallDamage do. **/
	function land(fallen:Float):Void
	{
		final damage:Int = Math.ceil(fallen - SAFE_FALL);
		final block:Null<String> = blockUnder();
		if (damage <= 0 || vitals.isDead())
			return;
		if (block != null)
			debris.burst(block, walker.x, walker.y, walker.z, damage);
		// The mod turns it off in the blue part
		if (ticks >= 0)
			return;
		FlxG.sound.play(FlxG.random.getObject(stones), 0.5).pitch = 0.75 * pitchOf(block);
		hurt(damage, 'Steve fell off a ladder');
	}

	/** The liquid of the mod got it: its cutscene, a while of nothing, and then the death screen. **/
	function flood():Void
	{
		// Straight to the end when there are no pictures of it
		final hasFrames:Bool = Assets.exists('assets/flood/${FLOOD_FRAMES - 1}.png');
		flooded = hasFrames ? 0 : FLOOD_END;
		if (hasFrames)
			FlxG.sound.play(Files.sound('flood'));
		cover.color = FlxColor.BLACK;
		cutscene = new FlxSprite();
		add(cutscene);
	}

	function updateFlood(elapsed:Float):Void
	{
		flooded += elapsed;
		if (flooded < FLOOD_VIDEO)
			showFrame(FlxMath.minInt(Std.int(flooded * 30), FLOOD_FRAMES - 1));
		else
			cutscene.visible = false;
		if (over == null && flooded >= FLOOD_END)
			die('Fused into the mass');
		cover.alpha = over == null ? 1 : 0;
		if (over != null && flooded >= FLOOD_END + 1)
			over.enabled = true;
	}

	function showFrame(number:Int):Void
	{
		if (number == frame)
			return;
		frame = number;
		cutscene.loadGraphic(Assets.getBitmapData('assets/flood/$number.png', false, false, false));
		final scale:Float = Math.min(FlxG.width / cutscene.frameWidth, FlxG.height / cutscene.frameHeight);
		cutscene.origin.set();
		cutscene.scale.set(scale, scale);
		cutscene.setPosition((FlxG.width - cutscene.frameWidth * scale) / 2, (FlxG.height - cutscene.frameHeight * scale) / 2);
	}

	function hurt(damage:Int, cause:String):Void
	{
		if (demo)
			trace('Hurt $damage of ${vitals.health}');
		vitals.damage(damage);
		FlxG.sound.play(hurtSound).pitch = FlxG.random.float(0.8, 1.2);
		if (vitals.isDead())
			die(cause);
	}

	function die(cause:String):Void
	{
		if (!vitals.isDead())
			vitals.damage(Vitals.MAX);
		over = Menu.death(hud.size, cause, [
			{text: 'Retry', click: () -> {
				rememberMouse();
				FlxG.resetState();
			}, broken: true},
			{text: 'Exit Game', click: () -> lime.system.System.exit(0)}
		]);
		add(over);
		lockMouse(false);
		showMouse();
	}

	function updateWorld(elapsed:Float):Void
	{
		final blue:Float = Peak.bleed(ticks);
		tower.update(y, Peak.dissolve(ticks) < 1);
		player.setPosition(x, crouching() ? y - Player.SNEAK_DOWN : y, z);
		player.visible = view != FIRST_PERSON;
		hand.visible = view == FIRST_PERSON && hud.visible;
		hud.showCrosshair(view == FIRST_PERSON);
		hud.showStamina(walker.stamina, view == FIRST_PERSON, elapsed);
		hud.showHealth(vitals);

		placeCamera();
		final up:Float = pitch * Math.PI / 180;
		final around:Float = yaw * Math.PI / 180;
		final side:Int = view == FRONT ? -1 : 1;
		final look:Vector3D = new Vector3D(-Math.sin(around) * Math.cos(up) * side, Math.sin(up) * side, -Math.cos(around) * Math.cos(up) * side);
		peak.update(ticks, clock, elapsed, look, untilTick / TICK);
		final part:Float = untilTick / TICK;
		debris.show(camera3D, up * side, around + (side < 0 ? Math.PI : 0), part);
		playerMaterial.setParam('uBleed', blue);
		playerMaterial.setParam('uRed', vitals.isRed() ? 1.0 : 0.0);
		playerMaterial.setParam('uWalls', Peak.dissolve(ticks) < 0.999 ? 1.0 : 0.0);
		handMaterial.setParam('uRed', 0.0);
		playerMaterial.setParam('uLight', peak.lightAt(x, y + 1, z, ticks));
		handMaterial.setParam('uBleed', 0.0);
		handMaterial.setParam('uLight', 1.0);

		calm.volume = 0.85 * (1 - blue) * (1 - Math.exp(-clock * 0.8));
		song.volume = 0.9 * (glowing ? 0.6 * covered / coverTime : Peak.songLevel(ticks));
		if (Sys.getEnv('LADDER_LOG') != null && Std.int(clock * 2) != Std.int((clock - elapsed) * 2))
			Sys.println('SOUND $clock blue ${Std.int(ticks)}: song ${song.playing} ${Math.round(song.volume * 100)}% at ${Std.int(song.time / 100) / 10}, calm ${calm.playing} ${Math.round(calm.volume * 100)}%, others ${FlxG.sound.list.members.filter(s -> s != null && s != calm && s != song && s.playing).length}');
		if (glowing && covered <= 0)
		{
			glowing = false;
			song.stop();
		}
	}

	inline function crouching():Bool
		return walker.crouching || demoCrouch;

	static function randomInSphere():Vector3D
	{
		final result:Vector3D = new Vector3D();
		do
			result.setTo(FlxG.random.float(-1, 1), FlxG.random.float(-1, 1), FlxG.random.float(-1, 1))
		while (result.lengthSquared > 1);
		return result;
	}

	function placeCamera():Void
	{
		final up:Float = pitch * Math.PI / 180;
		final around:Float = yaw * Math.PI / 180;
		final lookX:Float = -Math.sin(around) * Math.cos(up);
		final lookY:Float = Math.sin(up);
		final lookZ:Float = -Math.cos(around) * Math.cos(up);

		final part:Float = untilTick / TICK;
		final eyeY:Float = y + FlxMath.lerp(lastEyes, eyes, part);
		var distance:Float = 0;
		if (view != FIRST_PERSON)
		{
			final side:Float = view == BEHIND ? -1 : 1;
			distance = 4;
			// Minecraft looks from around the eyes, for what is in the way
			if (Peak.dissolve(ticks) < 1)
				for (corner in 0...8)
				{
					final fromX:Float = x + (corner & 1 == 0 ? -0.1 : 0.1);
					final fromY:Float = eyeY + (corner & 2 == 0 ? -0.1 : 0.1);
					final fromZ:Float = z + (corner & 4 == 0 ? -0.1 : 0.1);
					var free:Float = 0;
					while (free < distance && !tower.isInside(fromX + lookX * side * free, fromY + lookY * side * free, fromZ + lookZ * side * free))
						free += 0.05;
					distance = Math.min(distance, free);
				}
			distance *= side;
		}

		final shake:Float = Peak.shake(ticks);
		if (shake > 0 && clock - lastRoll >= 0.025)
		{
			lastRoll = clock;
			shakeMove = randomInSphere();
			shakeTurn = randomInSphere();
		}
		final move:Float = Math.min(shake, 0.45);
		final turned:Float = Math.min(shake * 14, 6);
		camera3D.setPosition(x + lookX * distance + shakeMove.x * move, eyeY + lookY * distance + shakeMove.y * move, z
			+ lookZ * distance
			+ shakeMove.z * move);
		final roll:Float = Peak.roll(ticks, clock) + shakeTurn.z * turned;
		if (view == FRONT)
			camera3D.setAngle(-pitch + shakeTurn.y * turned, yaw + 180 + shakeTurn.x * turned, roll);
		else
			camera3D.setAngle(pitch + shakeTurn.y * turned, yaw + shakeTurn.x * turned, roll);
		camera3D.fov = FOV + walker.stamina.fastLook * FAST_FOV + Peak.fov(ticks);

		// The hand stays where it would be without what follows, so it moves on the screen.
		// Minecraft draws it with the same field of view all the time
		hand.setPosition(camera3D.x, camera3D.y, camera3D.z);
		hand.setAngle(camera3D.angleX, camera3D.angleY, camera3D.angleZ);
		final wider:Float = Math.tan(camera3D.fov * Math.PI / 360) / Math.tan(HAND_FOV * Math.PI / 360);
		hand.setScale(wider, wider, 1);

		// GameRenderer.bobHurt and bobView
		final walk:Float = -FlxMath.lerp(lastWalkedOnGround, walkedOnGround, part);
		final amount:Float = FlxMath.lerp(lastBob, bob, part);
		final sway:Float = Math.sin(walk * Math.PI) * amount;
		final dip:Float = Math.abs(Math.cos(walk * Math.PI) * amount);
		final turnedYaw:Float = camera3D.angleY * Math.PI / 180;
		camera3D.x -= Math.cos(turnedYaw) * sway * 0.5;
		camera3D.z += Math.sin(turnedYaw) * sway * 0.5;
		camera3D.y += dip;
		camera3D.angleX -= Math.abs(Math.cos(walk * Math.PI - 0.2) * amount) * 5;
		camera3D.angleZ -= sway * 3 + vitals.tilt(part);
	}

	override function onResize(width:Int, height:Int):Void
	{
		super.onResize(width, height);
		// Everything that it draws to has the size of the screen
		if (scene != null && (scene.__width != width || scene.__height != height))
		{
			resume = {x: x, y: y, z: z, ticks: ticks, clock: clock, pitch: pitch, yaw: yaw, view: view, scroll: peak.scroll, paused: pause.visible};
			FlxG.resetState();
		}
	}

	override function destroy():Void
	{
		FlxG.stage.window.onMouseMoveRelative.remove(look);
		super.destroy();
	}
}
