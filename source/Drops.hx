package;

import flixel.FlxG;
import flixel.math.FlxMath;
import foxlite.FoxCamera;
import foxlite.material.FoxMaterial;

private class Drop
{
	public var at:Array<Float> = [0, 0, 0];
	public var last:Array<Float> = [0, 0, 0];
	public var turned:Array<Float> = [0, 0, 0, 1];
	public var lastTurned:Array<Float> = [0, 0, 0, 1];
	public var spin:Array<Float> = [0, 0, 0];
	public var offset:Float = 0;
	public var life:Float = 0;
	public var age:Float = 0;
	public var size:Float = 0;
	public var alive:Bool = false;

	public function new() {}
}

/** The water that sprays down the shaft, as in the mod's LadderDrops. **/
class Drops extends Batch
{
	static inline final COUNT:Int = 260;
	static inline final STEP:Float = 0.05;

	final drops:Array<Drop> = [for (_ in 0...COUNT) new Drop()];

	public function new(material:FoxMaterial, y:Float)
	{
		super(COUNT, material);
		for (drop in drops)
			spawn(drop, y, true);
	}

	static function spawn(drop:Drop, y:Float, anywhere:Bool):Void
	{
		drop.at = [
			Tower.AXIS + FlxG.random.float(-4.2, 4.2),
			anywhere ? y + FlxG.random.float(-14, 26) : y + FlxG.random.float(6, 26),
			Tower.AXIS + FlxG.random.float(-4.2, 4.2)
		];
		drop.last = drop.at.copy();
		drop.turned = turn(FlxG.random.float(-0.5, 0.5), FlxG.random.float(0, Math.PI * 2), FlxG.random.float(-0.5, 0.5));
		drop.lastTurned = drop.turned;
		drop.offset = FlxG.random.float();
		drop.spin = [
			FlxG.random.float(0, 0.5) * FlxG.random.sign(),
			FlxG.random.float(1, 2) * FlxG.random.sign(),
			FlxG.random.float(1, 2) * FlxG.random.sign()
		];
		drop.life = FlxG.random.int(60, 110);
		drop.age = anywhere ? FlxG.random.float(0, 0.8) * drop.life : 0;
		drop.size = FlxG.random.float(0.35, 0.75);
		drop.alive = true;
	}

	/** @param y Where the player is, with how far it was pulled up **/
	public function tick(y:Float, clock:Float):Void
	{
		var respawned:Int = 0;
		for (drop in drops)
		{
			if (!drop.alive)
			{
				if (respawned++ < 10)
					spawn(drop, y, false);
				continue;
			}
			step(drop, clock);
			if (drop.age >= drop.life || drop.at[1] < y - 14)
				drop.alive = false;
		}
	}

	static function step(drop:Drop, clock:Float):Void
	{
		drop.last = drop.at.copy();
		drop.lastTurned = drop.turned;
		drop.age++;

		final wind:Float = FlxMath.lerp(-0.4, 1.4, (Math.sin(clock * 0.123) * Math.sin(clock * 0.456) + 1) * 0.5);
		final wave:Float = (Math.sin(clock + drop.offset * 10) + 1) * 0.5;
		final forward:Float = FlxMath.lerp(0.3, 0.9, wave);
		final ahead:Array<Float> = rotate(drop.turned, 0, 0, -1);
		final x:Float = drop.at[0] - Tower.AXIS;
		final z:Float = drop.at[2] - Tower.AXIS;
		final radius:Float = Math.sqrt(x * x + z * z);
		final outX:Float = radius > 0.0001 ? x / radius : 0;
		final outZ:Float = radius > 0.0001 ? z / radius : 0;

		drop.at[0] = FlxMath.bound(drop.at[0] + (ahead[0] * forward + Math.cos(clock * 0.07) * wind - outX * 0.35 - outZ * 1.1) * STEP, 1.15, 9.85);
		drop.at[1] += (-5.5 + ahead[1] * forward) * STEP;
		drop.at[2] = FlxMath.bound(drop.at[2] + (ahead[2] * forward + Math.sin(clock * 0.07) * wind - outZ * 0.35 + outX * 1.1) * STEP, 1.15, 9.85);
		drop.turned = normalize(multiply(turn(drop.spin[0] * STEP * (1 - wave), drop.spin[1] * STEP * (1 - wave), drop.spin[2] * STEP * wave), drop.turned));
	}

	/**
		@param part How much of the next tick has passed
		@param calm How blue it is
		@param flashlight How much of the flashlight reaches somewhere
	**/
	public function show(camera:FoxCamera, part:Float, scroll:Float, calm:Float, flashlight:(x:Float, y:Float, z:Float) -> Float):Void
	{
		for (drop in drops)
		{
			if (!drop.alive)
				continue;
			final aged:Float = FlxMath.bound((drop.age - 1 + part) / drop.life, 0, 1);
			final fade:Float = Math.min(aged / 0.08, 1) * (1 - Peak.smooth(0.85, 1, aged));
			if (fade <= 0.01)
				continue;

			final x:Float = FlxMath.lerp(drop.last[0], drop.at[0], part);
			final y:Float = FlxMath.lerp(drop.last[1], drop.at[1], part) - scroll;
			final z:Float = FlxMath.lerp(drop.last[2], drop.at[2], part);
			final turned:Array<Float> = normalize([for (i in 0...4) FlxMath.lerp(drop.lastTurned[i], drop.turned[i], part)]);
			final right:Array<Float> = rotate(turned, drop.size, 0, 0);
			final up:Array<Float> = rotate(turned, 0, drop.size, 0);
			final front:Array<Float> = rotate(turned, 0, 0, 1);

			final toX:Float = x - camera.x;
			final toY:Float = y - camera.y;
			final toZ:Float = z - camera.z;
			final distance:Float = Math.sqrt(toX * toX + toY * toY + toZ * toZ);
			final facing:Float = distance > 0.0001 ? Math.abs(front[0] * toX + front[1] * toY + front[2] * toZ) / distance : 1;
			final light:Float = (0.16 + flashlight(x, y, z)) * (0.45 + 0.55 * facing);
			final glow:Float = calm * 0.55;
			final red:Float = Math.min(1, FlxMath.lerp(light, (light + glow) * 0.55, calm));
			final other:Float = Math.min(1, FlxMath.lerp(light, light + glow, calm));

			for (corner in CORNERS)
				vertex(x + right[0] * corner[0] + up[0] * corner[1], y + right[1] * corner[0] + up[1] * corner[1], z + right[2] * corner[0]
					+ up[2] * corner[1], (corner[0] + 1) / 2, (1 - corner[1]) / 2, red, other, other, fade);
		}
		send();
	}

	static final CORNERS:Array<Array<Int>> = [[-1, -1], [1, -1], [1, 1], [-1, 1]];

	// ---- Rotations, as X, Y, Z and W ----

	/** Turns around Z, then X, then Y. **/
	static function turn(x:Float, y:Float, z:Float):Array<Float>
	{
		final aroundX:Array<Float> = [Math.sin(x / 2), 0, 0, Math.cos(x / 2)];
		final aroundY:Array<Float> = [0, Math.sin(y / 2), 0, Math.cos(y / 2)];
		final aroundZ:Array<Float> = [0, 0, Math.sin(z / 2), Math.cos(z / 2)];
		return multiply(multiply(aroundY, aroundX), aroundZ);
	}

	static function multiply(a:Array<Float>, b:Array<Float>):Array<Float>
		return [
			a[3] * b[0] + a[0] * b[3] + a[1] * b[2] - a[2] * b[1],
			a[3] * b[1] - a[0] * b[2] + a[1] * b[3] + a[2] * b[0],
			a[3] * b[2] + a[0] * b[1] - a[1] * b[0] + a[2] * b[3],
			a[3] * b[3] - a[0] * b[0] - a[1] * b[1] - a[2] * b[2]
		];

	static function normalize(q:Array<Float>):Array<Float>
	{
		final length:Float = Math.sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]);
		return [for (value in q) value / length];
	}

	static function rotate(q:Array<Float>, x:Float, y:Float, z:Float):Array<Float>
	{
		final cx:Float = 2 * (q[1] * z - q[2] * y);
		final cy:Float = 2 * (q[2] * x - q[0] * z);
		final cz:Float = 2 * (q[0] * y - q[1] * x);
		return [
			x + q[3] * cx + q[1] * cz - q[2] * cy,
			y + q[3] * cy + q[2] * cx - q[0] * cz,
			z + q[3] * cz + q[0] * cy - q[1] * cx
		];
	}
}
