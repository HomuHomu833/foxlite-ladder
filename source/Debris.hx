package;

import flixel.FlxG;
import flixel.math.FlxMath;
import foxlite.FoxCamera;
import foxlite.FoxShader;
import foxlite.material.FoxMaterial;

private typedef Piece =
{
	var x:Float;
	var y:Float;
	var z:Float;
	var lastX:Float;
	var lastY:Float;
	var lastZ:Float;
	var speedX:Float;
	var speedY:Float;
	var speedZ:Float;
	var u:Float;
	var v:Float;
	var size:Float;
	var left:Int;
}

/** The pieces of a block that fly around after a hard landing, as in Minecraft's TerrainParticle. **/
class Debris extends Batch
{
	static inline final MOST:Int = 375;

	final tower:Tower;
	final look:FoxMaterial;
	final pieces:Array<Piece> = [];

	public function new(tower:Tower, shader:FoxShader)
	{
		look = FoxMaterial.create(shader, ['bitmap' => Files.block('belowland:concrete_light')]);
		super(MOST, look);
		this.tower = tower;
	}

	/** @param damage How many blocks it fell more than what is safe **/
	public function burst(block:String, x:Float, y:Float, z:Float, damage:Int):Void
	{
		look.textures.set('bitmap', Files.block(block));
		for (_ in 0...Std.int(150 * Math.min(0.2 + damage / 15, 2.5)))
		{
			final speedX:Float = FlxG.random.floatNormal(0, 0.15) + FlxG.random.float(-0.4, 0.4);
			final speedY:Float = FlxG.random.floatNormal(0, 0.15) + FlxG.random.float(-0.4, 0.4);
			final speedZ:Float = FlxG.random.floatNormal(0, 0.15) + FlxG.random.float(-0.4, 0.4);
			final faster:Float = (FlxG.random.float() + FlxG.random.float() + 1) * 0.15 * 0.4 / Math.sqrt(speedX * speedX + speedY * speedY + speedZ * speedZ);
			if (pieces.length < MOST)
				pieces.push({
					x: x, y: y, z: z, lastX: x, lastY: y, lastZ: z,
					speedX: speedX * faster,
					speedY: speedY * faster + 0.1,
					speedZ: speedZ * faster,
					u: FlxG.random.float(0, 3),
					v: FlxG.random.float(0, 3),
					size: 0.1 * (FlxG.random.float() * 0.5 + 0.5),
					left: Std.int(4 / (FlxG.random.float() * 0.9 + 0.1))
				});
		}
	}

	public function tick():Void
	{
		var i:Int = pieces.length;
		while (i-- > 0)
		{
			final piece:Piece = pieces[i];
			if (piece.left-- <= 0)
			{
				pieces.splice(i, 1);
				continue;
			}
			piece.lastX = piece.x;
			piece.lastY = piece.y;
			piece.lastZ = piece.z;
			piece.speedY -= 0.04;
			if (!tower.isInside(piece.x + piece.speedX, piece.y, piece.z))
				piece.x += piece.speedX;
			if (!tower.isInside(piece.x, piece.y, piece.z + piece.speedZ))
				piece.z += piece.speedZ;
			var slower:Float = 0.98;
			if (tower.isInside(piece.x, piece.y + piece.speedY, piece.z))
			{
				if (piece.speedY < 0)
					slower *= 0.7;
				piece.speedY = 0;
			}
			else
				piece.y += piece.speedY;
			piece.speedX *= slower;
			piece.speedY *= 0.98;
			piece.speedZ *= slower;
		}
	}

	public function show(camera:FoxCamera, pitch:Float, yaw:Float, part:Float):Void
	{
		visible = pieces.length > 0;
		if (!visible)
			return;
		final rightX:Float = Math.cos(yaw);
		final rightZ:Float = -Math.sin(yaw);
		final upX:Float = Math.sin(yaw) * Math.sin(pitch);
		final upY:Float = Math.cos(pitch);
		final upZ:Float = Math.cos(yaw) * Math.sin(pitch);
		for (piece in pieces)
		{
			final x:Float = FlxMath.lerp(piece.lastX, piece.x, part);
			final y:Float = FlxMath.lerp(piece.lastY, piece.y, part);
			final z:Float = FlxMath.lerp(piece.lastZ, piece.z, part);
			inline function corner(side:Int, up:Int):Void
				vertex(x + (rightX * side + upX * up) * piece.size, y + upY * up * piece.size, z + (rightZ * side + upZ * up) * piece.size,
					(piece.u + (side + 1) / 2) / 4, (piece.v + (1 - up) / 2) / 4, 0.6, 0.6, 0.6, 1);
			corner(-1, -1);
			corner(1, -1);
			corner(1, 1);
			corner(-1, 1);
		}
		send();
	}
}
