package;

import haxe.io.Bytes;
import haxe.io.BytesInput;

/** Reads Minecraft's structure files. **/
class Nbt
{
	public static function parse(data:Bytes):Dynamic
	{
		final input:BytesInput = new BytesInput(data);
		input.bigEndian = true;
		input.readByte();
		string(input);
		return value(input, 10);
	}

	static function string(input:BytesInput):String
		return input.readString(input.readUInt16());

	static function value(input:BytesInput, type:Int):Dynamic
	{
		switch (type)
		{
			case 1:
				return input.readInt8();
			case 2:
				return input.readInt16();
			case 3:
				return input.readInt32();
			case 4:
				return input.read(8);
			case 5:
				return input.readFloat();
			case 6:
				return input.readDouble();
			case 7:
				return input.read(input.readInt32());
			case 8:
				return string(input);
			case 9:
				final item:Int = input.readByte();
				return [for (_ in 0...input.readInt32()) value(input, item)];
			case 10:
				final object:Dynamic = {};
				var next:Int = input.readByte();
				while (next != 0)
				{
					final name:String = string(input);
					Reflect.setField(object, name, value(input, next));
					next = input.readByte();
				}
				return object;
			case 11:
				return [for (_ in 0...input.readInt32()) input.readInt32()];
			case 12:
				return input.read(input.readInt32() * 8);
			default:
				throw 'Unknown NBT type $type';
		}
	}
}
