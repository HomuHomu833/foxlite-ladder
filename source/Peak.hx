package;

import flixel.FlxG;
import flixel.math.FlxMath;
import foxlite.FoxCamera;
import foxlite.FoxScene;
import foxlite.FoxShader;
import foxlite.material.FoxBlendMode;
import foxlite.material.FoxMaterial;
import foxlite.post.FoxPostProcess;
import foxlite.renderer.FoxRenderPass;
import foxlite.texture.FoxFramebuffer;
import foxlite.texture.FoxTexture;
import openfl.display.BitmapData;
import openfl.geom.Vector3D;

/**
	What the mod draws over the shaft: the flashlight, the water and the blue part.
	Its shaders go in the same order, with the same values. The only change is that no ladder goes away.
**/
class Peak
{
	// In ticks, there are 20 in a second
	public static inline final LIFT:Float = 360;
	public static inline final ARRIVE:Float = 3560;
	public static inline final END:Float = 3600;

	static inline final RIFT_FAR:Float = 400;
	static inline final BELOW:Int = 60;
	static inline final ABOVE:Float = 420;
	static inline final COARSE_AFTER:Float = 40;
	static inline final MOTES:Int = 420;
	static inline final MOTE_SPAN:Float = 64;
	static inline final LADDER_AWAY:Float = 4.45;

	// The flashlight, it follows the view a bit late
	static inline final FLASH_RANGE:Float = 24;
	static inline final FLASH_LAG:Float = 0.14;
	static inline final FLASH_MAX_LAG:Float = 22;
	static final FLASH_OUTER:Float = Math.cos(32.5 * Math.PI / 180);
	static final FLASH_INNER:Float = Math.cos(17.875 * Math.PI / 180);

	/** The draw group of what goes over the world. **/
	public final group:Int;

	/** And of what is always in front, the hand. **/
	public final frontGroup:Int;

	final scene:FoxScene;
	final camera:FoxCamera;
	/** The ones of the blue part. **/
	final passes:Array<FoxRenderPass> = [];
	final darkPasses:Array<FoxRenderPass> = [];
	final background:FoxMaterial;
	final world:FoxMaterial;
	final rays:FoxMaterial;
	final composite:FoxMaterial;
	final ladderMaterial:FoxMaterial;
	/** The vines that move over the hotbar, the HUD shows them. **/
	public final vines:BitmapData;

	final vinesMaterial:FoxMaterial;
	final flash:FoxMaterial;
	final dropsMaterial:FoxMaterial;
	final distortions:Array<FoxMaterial> = [];
	final drops:Drops;
	final ladder:Batch;
	final motes:Batch;
	final moteData:Array<Array<Float>> = [];

	// A row of the ladder: its middle, and half of its width
	final low:Array<Float> = [0, 0, 0, 0];
	final high:Array<Float> = [0, 0, 0, 0];

	/** How far everything was pulled up. **/
	public var scroll:Float = 0;

	var flashTo:Null<Vector3D> = null;
	var flashPower:Float = 1;

	public function new(scene:FoxScene, camera:FoxCamera, y:Float)
	{
		this.scene = scene;
		this.camera = camera;

		final clouds:FoxTexture = Files.effect('ladder_peak_clouds');
		final wisps:FoxTexture = Files.effect('chain_fire_wisps');
		final width:Int = FlxG.width;
		final height:Int = FlxG.height;
		final halfWidth:Int = width >> 1;
		final halfHeight:Int = height >> 1;
		for (name in ['bg', 'bgping', 'bgsoft', 'half', 'rays', 'ping', 'bloom', 'wide'])
			scene.renderTargets.set(name, FoxFramebuffer.create2D(halfWidth, halfHeight));
		scene.renderTargets.set('world', FoxFramebuffer.create3D(width, height));
		scene.renderTargets.set('final', FoxFramebuffer.create2D(width, height));

		// post/ladder_fx.json, also without the blue part
		scene.renderTargets.set('lit', FoxFramebuffer.create3D(width, height));
		flash = add('ladder_fx', 'default', 'lit', [
			'DepthSampler' => scene.renderTargets.get('default').depthBuffer,
			'CookieSampler' => Files.effect('flashlight_beam')
		]);
		flash.setParam('FlashColor', [1.0, 0.96, 0.88]);
		flash.setParam('FlashRange', FLASH_RANGE);
		flash.setParam('FlashCosOuter', FLASH_OUTER);
		flash.setParam('FlashCosInner', FLASH_INNER);
		passes.pop().enabled = true;

		group = scene.addDrawGroup();
		frontGroup = scene.addDrawGroup();
		for (over in [group, frontGroup])
		{
			final pass:FoxRenderPass = new FoxRenderPass([over], 'lit', {clear: false, clearDepthAndStencil: true});
			darkPasses.push(pass);
			camera.passes.push(pass);
		}
		scene.renderTargets.set('shown', FoxFramebuffer.create2D(width, height));
		distortions.push(distortion('lit'));
		final pass:FoxRenderPass = passes.pop();
		pass.enabled = true;
		darkPasses.push(pass);
		scene.setOutputDisplay('shown');

		scene.renderTargets.set('vines', FoxFramebuffer.create2D(Hud.VINES_WIDTH, Hud.VINES_HEIGHT));
		vinesMaterial = add('hotbar_vines', null, 'vines');
		vinesMaterial.setParam('Size', [Hud.VINES_WIDTH, Hud.VINES_HEIGHT]);
		vinesMaterial.setParam('Fade', 1.0);
		final vinesPass:FoxRenderPass = passes.pop();
		vinesPass.clearColor = [0, 0, 0, 0];
		vinesPass.enabled = true;
		vines = BitmapData.fromTexture(target('vines').glTexture);

		// post/ladder_peak.json
		background = add('ladder_peak_bg', null, 'bg', [
			'CloudSampler' => clouds,
			'CurtainSampler' => Files.effect('ladder_peak_curtain'),
			'WispSampler' => wisps,
			'FlameSampler' => Files.effect('chain_fire_cloud')
		]);
		background.setParam('Axis', [Tower.AXIS, Tower.AXIS]);
		for (spread in [1.0, 2.0])
		{
			blur(spread == 1 ? 'bg' : 'bgsoft', 'bgping', 1, 0, spread);
			blur('bgping', 'bgsoft', 0, 1, spread);
		}
		world = add('ladder_peak_world', 'lit', 'world', [
			'DepthSampler' => scene.renderTargets.get('default').depthBuffer,
			'CloudSampler' => clouds,
			'WispSampler' => wisps,
			'BgSampler' => target('bgsoft')
		]);
		world.setParam('FogStart', 0.0);
		world.setParam('FogEnd', 40.0);

		// The ladders, the lights and the water
		for (over in [group, frontGroup])
			addPass(new FoxRenderPass([over], 'world', {clear: false, clearDepthAndStencil: true}));
		ladderMaterial = FoxMaterial.create(ladderShader(), [
			'Sampler0' => Files.block('belowland:steel_ladder'),
			'Sampler1' => clouds,
			'DepthSampler' => scene.renderTargets.get('default').depthBuffer
		]);
		ladderMaterial.blendMode = FoxBlendMode.PREMULTIPLIED_ALPHA;
		ladderMaterial.depthWrite = false;
		ladderMaterial.renderPriority = 1;
		ladder = new Batch(4 * (BELOW + Std.int(COARSE_AFTER) + Std.int((ABOVE - COARSE_AFTER) / 2) + 4), ladderMaterial);
		motes = new Batch(MOTES, ladderMaterial);
		dropsMaterial = FoxMaterial.create(dropsShader(), [
			'Sampler0' => Files.effect('ladder_drops'),
			'DepthSampler' => scene.renderTargets.get('default').depthBuffer
		]);
		dropsMaterial.blendMode = FoxBlendMode.PREMULTIPLIED_ALPHA;
		dropsMaterial.depthWrite = false;
		dropsMaterial.renderPriority = 2;
		dropsMaterial.setParam('uWalls', 1.0);
		drops = new Drops(dropsMaterial, y);
		for (batch in [ladder, motes, drops])
		{
			batch.groups = [group];
			scene.add(batch);
		}
		for (_ in 0...MOTES)
			moteData.push([
				FlxG.random.float(0, Math.PI * 2),
				FlxG.random.float(1.2, 16.2),
				FlxG.random.float(),
				FlxG.random.float(0.03, 0.1),
				FlxG.random.float()
			]);

		distortions.push(distortion('world'));

		// post/ladder_peak_glow.json
		final bright:FoxMaterial = add('ladder_peak_bright', 'shown', 'half');
		bright.setParam('InSize', [width, height]);
		bright.setParam('Threshold', 0.62);
		rays = add('ladder_peak_rays', 'half', 'rays');
		blur('half', 'ping', 1, 0, 1.5);
		blur('ping', 'bloom', 0, 1, 1.5);
		blur('bloom', 'ping', 1, 0, 4.5);
		blur('ping', 'wide', 0, 1, 4.5);
		composite = add('ladder_peak_final', 'shown', 'final', [
			'BloomSampler' => target('bloom'),
			'WideSampler' => target('wide'),
			'RaySampler' => target('rays')
		]);
	}

	inline function target(name:String):FoxTexture
		return scene.renderTargets.get(name).colorBuffers[0];

	function addPass(pass:FoxRenderPass):Void
	{
		pass.enabled = false;
		passes.push(pass);
		camera.passes.push(pass);
	}

	function add(shader:String, from:Null<String>, to:String, ?samplers:Map<String, FoxTexture>):FoxMaterial
	{
		final process:FoxPostProcess = new FoxPostProcess(screenShader(shader));
		final own:Int = scene.addDrawGroup();
		process.groups = [own];
		if (from != null)
			process.samplers.set('DiffuseSampler', target(from));
		if (samplers != null)
			for (name => texture in samplers)
				process.samplers.set(name, texture);
		scene.add(process);
		addPass(new FoxRenderPass([own], to));
		return process.material;
	}

	/** The mod has this in all of its dimensions. **/
	function distortion(from:String):FoxMaterial
	{
		final material:FoxMaterial = add('belowland_distortion', from, 'shown');
		material.setParam('InSize', [FlxG.width, FlxG.height]);
		return material;
	}

	function blur(from:String, to:String, x:Float, y:Float, spread:Float):Void
	{
		final material:FoxMaterial = add('flamethrower_blur', from, to);
		material.setParam('InSize', [FlxG.width >> 1, FlxG.height >> 1]);
		material.setParam('BlurDir', [x, y]);
		material.setParam('Spread', spread);
	}

	// ---- Shaders ----

	static final screenShaders:Map<String, FoxShader> = [];

	static function read(file:String):String
	{
		final code:String = Files.shader(file);
		return ~/\btexture\(/g.replace(~/^(#version|in |out |uniform mat4|uniform vec3 CamPos).*$/gm.replace(code, ''), 'texture2D(');
	}

	/** From Minecraft's names to the ones of foxlite. **/
	static function screenShader(name:String):FoxShader
	{
		var shader:Null<FoxShader> = screenShaders.get(name);
		if (shader != null)
			return shader;

		var code:String = read(name);
		for (change in [
			['TAU', 'FULL_TURN'],
			['view', 'seen'],
			['far', 'farAway'],
			['texCoord', 'foxlite_TexCoordv'],
			['fragColor', 'gl_FragColor'],
			['InvProjMat', 'invProjection']
		])
			code = new EReg('\\b${change[0]}\\b', 'g').replace(code, change[1]);
		// Its view only turns, and the position of the camera is added after it
		code = StringTools.replace(code, '(InvViewMat * vec4(seen, 1.0)).xyz + CamPos', '(vec4(seen, 1.0) * invView).xyz');
		code = StringTools.replace(code, 'InvViewMat * vec4(normalize(clip.xyz / clip.w), 0.0)', 'vec4(normalize(clip.xyz / clip.w), 0.0) * invView');
		code = StringTools.replace(code, 'CamPos', 'eyePosition()');
		// What isn't solid has to be multiplied by how solid it is
		code = StringTools.replace(code, 'vec4(halo, alpha)', 'vec4(halo * alpha, alpha)');

		shader = FoxShader.fromSources('#pragma opengl\n#include "foxlite/inc/composite.vert"\n', '#pragma opengl
			#include "foxlite/inc/foxlite.glsl"
			vec3 eyePosition() { return (vec4(0.0, 0.0, 0.0, 1.0) * invView).xyz; }
			' + code);
		screenShaders.set(name, shader);
		return shader;
	}

	// Things that go over the world, which hides them where it's closer
	static final OVER:String = 'uniform sampler2D DepthSampler;
		uniform float uWalls;
		float away() {
			vec4 seen = invProjection * vec4(ScreenUV * 2.0 - 1.0, gl_FragCoord.z * 2.0 - 1.0, 1.0);
			return length(seen.xyz / seen.w);
		}
		bool hidden() { return uWalls > 0.5 && gl_FragCoord.z > texture2D(DepthSampler, ScreenUV).r + 0.0001; }
		';

	static function overShader(file:String):FoxShader
	{
		var code:String = ~/\bfar\b/g.replace(read(file), 'farAway');
		// What is thrown away is only left empty, Direct3D's compiler fails with `discard` in there
		code = StringTools.replace(code, 'discard;', 'return;');
		code = StringTools.replace(code, 'void main() {', 'void peak(vec2 uv, vec4 tint, float dist, out vec4 fragColor) {\n	fragColor = vec4(0.0);');
		return FoxShader.fromCode(OVER + code + '
			void fragment(inout FoxSurface s) {
				vec4 result = vec4(0.0);
				peak(s.uv, foxlite_Colorv, away(), result);
				s.color = hidden() ? vec4(0.0) : result;
			}', ['SOLID', 'VERTEX_COLORS'], FoxShader.MINIMAL);
	}

	static function ladderShader():FoxShader
		return overShader('ladder');

	static function dropsShader():FoxShader
		return overShader('ladder_drops');

	/** Nothing in the shaft has light, this is how bright the mod still draws it with falloff = 0.8 and full gamma. **/
	static inline final DARKNESS:Float = 0.0886;

	public static function blockShader():FoxShader
		return FoxShader.fromCode('$OVER
			void fragment(inout FoxSurface s) {
				if (s.color.a < 0.5) discard;
				s.color = vec4(s.color.rgb * $DARKNESS * (1.0 - smoothstep(0.0, 40.0, away())), 1.0);
			}', ['VERTEX_COLORS'], FoxShader.MINIMAL);

	/** The player turns blue like the world does. **/
	public static function playerShader():FoxShader
	{
		final code:String = read('ladder_peak_world');
		final colors:String = code.substring(code.indexOf('const vec3 DEEP'), code.indexOf('void main()'));
		return FoxShader.fromCode('$OVER
			uniform float uBleed;\nuniform float uLight;\nuniform float uRed;\n$colors
			void fragment(inout FoxSurface s) {
				if (s.color.a < 0.5) discard;
				if (hidden()) discard;
				vec3 lit = mix(s.color.rgb, vec3(1.0, 0.0, 0.0), uRed * 0.302) * uLight;
				s.color = vec4(mix(lit, ramp(dot(lit, vec3(0.299, 0.587, 0.114)) * 1.7 + 0.05), uBleed * 0.9), 1.0);
			}', ['VERTEX_COLORS'], FoxShader.MINIMAL);
	}

	// ---- Timing ----

	public static function smooth(from:Float, to:Float, at:Float):Float
	{
		final t:Float = FlxMath.bound((at - from) / (to - from), 0, 1);
		return t * t * (3 - 2 * t);
	}

	public static inline function bleed(ticks:Float):Float
		return smooth(0, 300, ticks);

	public static inline function reveal(ticks:Float):Float
		return smooth(40, 280, ticks);

	public static inline function dissolve(ticks:Float):Float
		return smooth(120, 340, ticks);

	public static inline function lift(ticks:Float):Float
		return smooth(LIFT, LIFT + 80, ticks);

	public static inline function progress(ticks:Float):Float
		return FlxMath.bound((ticks - LIFT) / 3200, 0, 1);

	static inline function rift(ticks:Float):Float
		return RIFT_FAR * (1 - Math.pow(progress(ticks), 1.7));

	// Blocks per tick
	static inline function speed(ticks:Float):Float
		return lift(ticks) * (0.06 + 1.4 * Math.pow(progress(ticks), 5));

	public static function songLevel(ticks:Float):Float
		return smooth(0, 40, ticks) * (1 - 0.4 * smooth(3530, 3600, ticks));

	/** How much is added to the field of view. **/
	public static function fov(ticks:Float):Float
		return 22 * Math.pow(progress(ticks), 3) + 6 * smooth(360, 375, ticks) * (1 - smooth(375, 430, ticks));

	public static function roll(ticks:Float, clock:Float):Float
		return lift(ticks) * (1.4 * Math.sin(clock * 0.55) + 0.5 * Math.sin(clock * 1.3 + 1));

	/** Near the end the view is pulled up to the light, this is how much. **/
	public static inline function pull(ticks:Float):Float
		return smooth(3360, 3500, ticks);

	/** How strong the shake is, from the last seconds of the way up. **/
	public static function shake(ticks:Float):Float
	{
		if (ticks >= ARRIVE)
			return 0.6 * Math.exp(-3.2 * (ticks - ARRIVE) / 20);
		final near:Float = smooth(3320, ARRIVE, ticks);
		return 0.3 * near * near;
	}

	// ---- Drawing ----

	public function tick(y:Float, clock:Float):Void
		drops.tick(y + scroll, clock);

	/** How bright something is there, compared to white. **/
	public function lightAt(x:Float, y:Float, z:Float, ticks:Float):Float
		return Math.min(1, DARKNESS * (1 + 11 * flashAt(x, y, z)) + 0.35 * bleed(ticks));

	function flashAt(x:Float, y:Float, z:Float):Float
	{
		x -= camera.x;
		y -= camera.y;
		z -= camera.z;
		final distance:Float = Math.sqrt(x * x + y * y + z * z);
		if (flashTo == null || distance < 0.0001)
			return 0;
		final range:Float = 1 - smooth(0, FLASH_RANGE, distance);
		return smooth(FLASH_OUTER, FLASH_INNER, (x * flashTo.x + y * flashTo.y + z * flashTo.z) / distance) * range * range * flashPower;
	}

	function moveFlash(look:Vector3D, elapsed:Float):Void
	{
		if (flashTo == null)
			flashTo = look.clone();
		final follow:Float = 1 - Math.exp(-Math.min(elapsed, 0.1) / FLASH_LAG);
		mixFlash(look, follow);
		final angle:Float = Math.acos(FlxMath.bound(flashTo.dotProduct(look), -1, 1));
		final most:Float = FLASH_MAX_LAG * Math.PI / 180;
		if (angle > most)
			mixFlash(look, 1 - most / angle);

		final seen:Vector3D = camera.viewMatrix.deltaTransformVector(flashTo);
		seen.normalize();
		flash.setParam('FlashDir', [seen.x, seen.y, seen.z]);
	}

	function mixFlash(look:Vector3D, amount:Float):Void
	{
		flashTo.setTo(FlxMath.lerp(flashTo.x, look.x, amount), FlxMath.lerp(flashTo.y, look.y, amount), FlxMath.lerp(flashTo.z, look.z, amount));
		flashTo.normalize();
	}

	/**
		@param ticks Since it turned blue, or less than 0
		@param part How much of the next tick has passed
	**/
	public function update(ticks:Float, clock:Float, elapsed:Float, look:Vector3D, part:Float):Void
	{
		final color:Float = bleed(ticks);
		flashPower = 1 - color;
		moveFlash(look, elapsed);
		flash.setParam('WarpStrength', 1.5 * flashPower);
		flash.setParam('FlashStrength', flashPower);
		flash.setParam('LadderTime', clock);
		vinesMaterial.setParam('VineTime', clock);
		for (material in distortions)
			material.setParam('BelowlandTime', clock);

		final visible:Bool = ticks >= 0;
		if (passes[0].enabled != visible)
		{
			for (pass in passes)
				pass.enabled = visible;
			for (pass in darkPasses)
				pass.enabled = !visible;
			scene.setOutputDisplay(visible ? 'final' : 'shown');
		}
		ladder.visible = motes.visible = visible;
		dropsMaterial.setParam('FadeEnd', 40 + 50 * color);
		if (visible)
			updateBlue(ticks, clock, elapsed, look.y);
		drops.show(camera, part, scroll, color, (x, y, z) -> flashAt(x, y, z) * 1.2);
	}

	function updateBlue(ticks:Float, clock:Float, elapsed:Float, lookY:Float):Void
	{
		scroll += speed(ticks) * 20 * elapsed;
		final far:Float = progress(ticks);
		final color:Float = bleed(ticks);
		final up:Float = lift(ticks);

		for (material in [background, world])
		{
			material.setParam('Clock', clock);
			material.setParam('Climb', camera.y + scroll);
			material.setParam('Bleed', color);
			material.setParam('Dissolve', dissolve(ticks));
			material.setParam('Reveal', reveal(ticks));
			material.setParam('RiftDist', rift(ticks));
			material.setParam('Speed', speed(ticks) * 20 / 3);
		}

		var rayStrength:Float = 0;
		final light:Null<Array<Float>> = riftOnScreen(ticks);
		if (light != null)
			rayStrength = reveal(ticks) * (0.35 + 0.9 * far) * (1 - 0.7 * Math.pow(far, 6)) * smooth(-0.2, 0.6, lookY) * 1.6;
		rays.setParam('RiftUv', light ?? [0.5, 1.5]);
		rays.setParam('RayStrength', rayStrength);

		composite.setParam('Bloom', 0.25 + 0.55 * color + 0.3 * far * (1 - Math.pow(far, 6)));
		composite.setParam('Aberration', up * (0.3 + 2.5 * Math.pow(far, 4)));
		composite.setParam('Vignette', color * 0.8);
		composite.setParam('Flash', smooth(3530, ARRIVE, ticks));
		composite.setParam('Grade', color);
		composite.setParam('Clock', clock);

		ladderMaterial.setParam('PeakTime', clock);
		ladderMaterial.setParam('Glow', up);
		ladderMaterial.setParam('uWalls', dissolve(ticks) < 0.999 ? 1.0 : 0.0);
		drawLadder(ticks, clock);
		drawMotes(ticks, clock);
	}

	function riftOnScreen(ticks:Float):Null<Array<Float>>
	{
		final point:Vector3D = camera.viewMatrix.transformVector(new Vector3D(Tower.AXIS, camera.y + rift(ticks), Tower.AXIS));
		final depth:Float = -point.z;
		if (depth <= 0.05)
			return null;
		final projection:openfl.Vector<Float> = camera.projectionMatrix.rawData;
		return [point.x * projection[0] / depth * 0.5 + 0.5, point.y * projection[5] / depth * 0.5 + 0.5];
	}

	// Far rows wave, and twist together at the rift
	static function row(ladder:Array<Int>, height:Float, rift:Float, lift:Float, clock:Float, result:Array<Float>):Void
	{
		final twist:Float = lift * smooth(10, rift * 0.95, height);
		final scale:Float = 1 - 0.9 * Math.pow(twist, 1.2);
		final away:Float = Math.abs(height);
		final angle:Float = lift * (1.7 * Math.pow(twist, 1.4) + 0.08 * Math.sin(clock * 0.3) * smooth(6, 30, away));
		final wave:Float = lift * 2.6 * smooth(8, 90, away) * (1 - twist);
		final cos:Float = Math.cos(angle);
		final sin:Float = Math.sin(angle);
		final x:Float = ladder[2] * LADDER_AWAY * scale;
		final z:Float = ladder[3] * LADDER_AWAY * scale;
		result[0] = cos * x - sin * z + Math.sin(height * 0.045 - clock * 0.7) * wave;
		result[1] = sin * x + cos * z + Math.cos(height * 0.038 - clock * 0.55) * wave;
		result[2] = (cos * ladder[3] + sin * ladder[2]) * 0.5;
		result[3] = (sin * ladder[3] - cos * ladder[2]) * 0.5;
	}

	function drawLadder(ticks:Float, clock:Float):Void
	{
		final fade:Float = smooth(0, 60, ticks);
		final riftDistance:Float = Math.max(rift(ticks), 1);
		final up:Float = lift(ticks);
		final top:Float = Math.max(12, Math.min(riftDistance, ABOVE));
		for (at in Tower.LADDERS)
		{
			var y:Int = Math.floor(camera.y - BELOW);
			while (y - camera.y <= top)
			{
				final from:Float = y - camera.y;
				final size:Int = from > COARSE_AFTER ? 2 : 1;
				row(at, from, riftDistance, up, clock, low);
				row(at, from + size, riftDistance, up, clock, high);
				final lowNear:Float = FlxMath.bound(from / riftDistance, 0, 1);
				final highNear:Float = FlxMath.bound((from + size) / riftDistance, 0, 1);
				inline function corner(row:Array<Float>, side:Int, height:Float, u:Float, v:Float, near:Float):Void
					ladder.vertex(Tower.AXIS + row[0] + row[2] * side, height, Tower.AXIS + row[1] + row[3] * side, u, v, 0, 1, near, fade);
				corner(low, -1, y, 0, y + size, lowNear);
				corner(low, 1, y, 1, y + size, lowNear);
				corner(high, 1, y + size, 1, y, highNear);
				corner(high, -1, y + size, 0, y, highNear);
				y += size;
			}
		}
		ladder.send();
	}

	function drawMotes(ticks:Float, clock:Float):Void
	{
		final color:Float = bleed(ticks);
		final stretch:Float = 1 + speed(ticks) * 20 * 0.5;
		final base:Float = camera.y + scroll + clock * 0.6;
		for (mote in moteData)
		{
			final angle:Float = mote[0] + clock * 0.12 / (0.5 + mote[1] * 0.15);
			final height:Float = ((mote[2] * MOTE_SPAN - base) % MOTE_SPAN + MOTE_SPAN) % MOTE_SPAN - MOTE_SPAN / 2;
			final x:Float = Tower.AXIS + Math.cos(angle) * mote[1] - camera.x;
			final z:Float = Tower.AXIS + Math.sin(angle) * mote[1] - camera.z;
			final distance:Float = Math.sqrt(x * x + z * z);
			if (distance < 0.0001)
				continue;
			// It faces the camera, but always stands
			final rightX:Float = -z / distance * mote[3];
			final rightZ:Float = x / distance * mote[3];
			final tall:Float = mote[3] * stretch;
			final light:Float = (0.5 + 0.5 * Math.sin(clock * 2 + mote[4] * 30)) * color;
			inline function corner(side:Int, up:Int):Void
				motes.vertex(camera.x + x + rightX * side, camera.y + height + tall * up, camera.z + z + rightZ * side, (side + 1) / 2, (up + 1) / 2, 1, light, 0, 1);
			corner(-1, -1);
			corner(1, -1);
			corner(1, 1);
			corner(-1, 1);
		}
		motes.send();
	}
}
