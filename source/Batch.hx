package;

import foxlite.FoxModel;
import foxlite.material.FoxMaterial;
import foxlite.mesh.FoxMesh;
import foxlite.mesh.buffer.FoxVertexBufferType;

/** Quads that change in every frame. **/
class Batch extends FoxModel
{
	final vertices:Array<Float>;
	final uvs:Array<Float>;
	final tints:Array<Float>;
	final mesh:FoxMesh;
	var count:Int = 0;

	public function new(quads:Int, material:FoxMaterial)
	{
		super();
		vertices = [for (_ in 0...quads * 12) 0.0];
		uvs = [for (_ in 0...quads * 8) 0.0];
		tints = [for (_ in 0...quads * 16) 0.0];
		mesh = new FoxMesh();
		mesh.bufferUsage = 0x88E8; // DYNAMIC_DRAW
		mesh.setArrays(vertices, uvs, [for (i in 0...quads) for (k in [0, 1, 2, 0, 2, 3]) i * 4 + k], material, null, tints);
		addMesh(mesh);
		frustumCulling = castShadows = false;
	}

	public function vertex(x:Float, y:Float, z:Float, u:Float, v:Float, r:Float, g:Float, b:Float, a:Float):Void
	{
		vertices[count * 3] = x;
		vertices[count * 3 + 1] = y;
		vertices[count * 3 + 2] = z;
		uvs[count * 2] = u;
		uvs[count * 2 + 1] = v;
		tints[count * 4] = r;
		tints[count * 4 + 1] = g;
		tints[count * 4 + 2] = b;
		tints[count * 4 + 3] = a;
		count++;
	}

	/** Sends them, what is left of the last frame isn't drawn. **/
	public function send():Void
	{
		for (i in count * 3...vertices.length)
			vertices[i] = 0;
		count = 0;
		mesh.updateBuffer(FoxVertexBufferType.VERTICES, vertices);
		mesh.updateBuffer(FoxVertexBufferType.UVS, uvs);
		mesh.updateBuffer(FoxVertexBufferType.COLORS, tints);
	}
}
