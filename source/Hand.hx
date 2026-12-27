package;

import foxlite.FoxModel;
import foxlite.material.FoxMaterial;
import foxlite.math.EulerOrder;

/** The right arm in first person, put where Minecraft puts it. It has to be moved and turned like the camera. **/
class Hand extends FoxModel
{
	public function new(material:FoxMaterial)
	{
		super();
		rotationOrder = EulerOrder.ZXY; // The one of cameras
		final data:MeshData = new MeshData();
		box(data, 40, 16, 0);
		box(data, 40, 32, 0.25);
		addMesh(data.build(material));
		frustumCulling = castShadows = false;
	}

	// Its corners and sides are in the order of Minecraft's models, where Y goes down
	static function box(data:MeshData, u:Int, v:Int, bigger:Float):Void
	{
		final corners:Array<Array<Float>> = [
			for (z in [-2 - bigger, 2 + bigger])
				for (at in [[-3 - bigger, -2 - bigger], [1 + bigger, -2 - bigger], [1 + bigger, 10 + bigger], [-3 - bigger, 10 + bigger]])
					place(at[0], at[1], z)
		];
		final sides:Array<Array<Int>> = [
			[5, 4, 0, 1, 4, 0, 8, 4],
			[2, 3, 7, 6, 8, 4, 12, 0],
			[0, 4, 7, 3, 0, 4, 4, 16],
			[1, 0, 3, 2, 4, 4, 8, 16],
			[5, 1, 2, 6, 8, 4, 12, 16],
			[4, 5, 6, 7, 12, 4, 16, 16]
		];
		for (side in sides)
		{
			final a:Array<Float> = corners[side[0]];
			final b:Array<Float> = corners[side[1]];
			final c:Array<Float> = corners[side[2]];
			final d:Array<Float> = corners[side[3]];
			final shade:Float = light(a, b, c);
			data.quad([b, a, d, c], [0, 0, 1], [(u + side[4]) / 64, (v + side[5]) / 64, (u + side[6]) / 64, (v + side[7]) / 64], [shade, shade, shade, shade]);
		}
	}

	/** What ItemInHandRenderer does with an arm that rests. **/
	static function place(x:Float, y:Float, z:Float):Array<Float>
	{
		var p:Array<Float> = turn([x / 16, y / 16, z / 16], 0, 1, 0.1 * 180 / Math.PI);
		p = [p[0] - 5 / 16 + 5.6, p[1] + 2 / 16, p[2]];
		p = turn(p, 2, 0, -135);
		p = turn(p, 1, 2, 200);
		p = turn(p, 0, 1, 120);
		p = [p[0] - 1, p[1] + 3.6, p[2] + 3.5];
		p = turn(p, 2, 0, 45);
		return [p[0] + 0.64, p[1] - 0.6, p[2] - 0.72];
	}

	static function turn(p:Array<Float>, from:Int, to:Int, degrees:Float):Array<Float>
	{
		final cos:Float = Math.cos(degrees * Math.PI / 180);
		final sin:Float = Math.sin(degrees * Math.PI / 180);
		final result:Array<Float> = p.copy();
		result[from] = p[from] * cos - p[to] * sin;
		result[to] = p[from] * sin + p[to] * cos;
		return result;
	}

	// The two lights that Minecraft has for entities
	static function light(a:Array<Float>, b:Array<Float>, c:Array<Float>):Float
	{
		final one:Array<Float> = [for (i in 0...3) b[i] - a[i]];
		final two:Array<Float> = [for (i in 0...3) c[i] - b[i]];
		final normal:Array<Float> = [
			one[1] * two[2] - one[2] * two[1],
			one[2] * two[0] - one[0] * two[2],
			one[0] * two[1] - one[1] * two[0]
		];
		final length:Float = Math.sqrt(normal[0] * normal[0] + normal[1] * normal[1] + normal[2] * normal[2]);
		var sum:Float = 0;
		for (from in [[0.2, 1, -0.7], [-0.2, 1, 0.7]])
			sum += Math.max(0, (normal[0] * from[0] + normal[1] * from[1] + normal[2] * from[2]) / length / 1.2369);
		return Math.min(1, 0.4 + 0.6 * sum);
	}
}
