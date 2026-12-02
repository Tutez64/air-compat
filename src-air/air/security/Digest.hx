package air.security;

import aircompat._internal.Errors;
import aircompat._internal.Sha512;
import haxe.crypto.Md5;
import haxe.crypto.Sha1;
import haxe.crypto.Sha256;
import openfl.net.ObjectEncoding;
import openfl.utils.ByteArray;
import openfl.utils.Endian;
import openfl.utils.IDataOutput;

/**
	AIR's message digest (`air.security.Digest`, AIR 50): MD5, SHA-1, SHA-256 or SHA-512 of what
	is written to it, as AIR 51.4 computes it, as tests/conformance records it.

	As in AIR, what is written goes to a ByteArray, which `digest()` hashes whole and leaves as it
	is: writing more and calling `digest()` again hashes everything written since `reset()`.
**/
class Digest implements IDataOutput
{
	public static inline var MD5:String = "MD5";
	public static inline var SHA1:String = "SHA-1";
	public static inline var SHA256:String = "SHA-256";
	public static inline var SHA512:String = "SHA-512";

	public var endian(get, set):Endian;

	/** The AMF version `writeObject()` writes, 3 by default. */
	public var objectEncoding:ObjectEncoding;

	@:noCompletion private var __algorithm:String;
	@:noCompletion private var __data:ByteArray;

	public function new(algorithm:String)
	{
		if (algorithm == null) throw Errors.nonNull("algorithm");
		if (algorithm != MD5 && algorithm != SHA1 && algorithm != SHA256 && algorithm != SHA512) throw Errors.invalidArgument("algorithm");
		__algorithm = algorithm;
		// AIR's ByteArray defaults, which OpenFL's are not
		__data = new ByteArray();
		__data.endian = BIG_ENDIAN;
		objectEncoding = AMF3;
	}

	/**
		The digest of `data`, all of it whatever its position.
	**/
	public static function hash(algorithm:String, data:ByteArray):ByteArray
	{
		var digest = new Digest(algorithm);
		digest.writeBytes(data);
		return digest.digest();
	}

	/**
		The digest of everything written since the digest was made or reset, at position 0.
	**/
	public function digest():ByteArray
	{
		var length:Int = __data.length;
		var bytes = haxe.io.Bytes.alloc(length);
		if (length > 0) bytes.blit(0, (__data : ByteArrayData), 0, length);
		var result = switch (__algorithm)
		{
			case MD5: Md5.make(bytes);
			case SHA1: Sha1.make(bytes);
			case SHA256: Sha256.make(bytes);
			default: Sha512.make(bytes);
		}
		return ByteArray.fromBytes(result);
	}

	public function reset():Void
	{
		__data.length = 0;
	}

	/**
		Writes `length` bytes of `bytes` from `offset`, all those after `offset` when `length` is 0.
		As AIR's ByteArray does, an offset or a length past the end throws RangeError #2006.
	**/
	public function writeBytes(bytes:ByteArray, offset:Int = 0, length:Int = 0):Void
	{
		if (bytes == null) throw Errors.nonNull("bytes");
		var available:Int = bytes.length;
		if (offset < 0 || offset > available) throw Errors.outOfBounds();
		if (length == 0) length = available - offset;
		if (length < 0 || offset + length > available) throw Errors.outOfBounds();
		if (length > 0) __data.writeBytes(bytes, offset, length);
	}

	public function writeBoolean(value:Bool):Void
	{
		__data.writeBoolean(value);
	}

	public function writeByte(value:Int):Void
	{
		__data.writeByte(value);
	}

	public function writeShort(value:Int):Void
	{
		__data.writeShort(value);
	}

	public function writeInt(value:Int):Void
	{
		__data.writeInt(value);
	}

	public function writeUnsignedInt(value:Int):Void
	{
		__data.writeUnsignedInt(value);
	}

	public function writeFloat(value:Float):Void
	{
		__data.writeFloat(value);
	}

	public function writeDouble(value:Float):Void
	{
		__data.writeDouble(value);
	}

	/**
		As OpenFL's ByteArray does, whatever `charSet`, the text is written in UTF-8.
	**/
	public function writeMultiByte(value:String, charSet:String):Void
	{
		if (value == null) throw Errors.nonNull("value");
		__data.writeMultiByte(value, charSet);
	}

	public function writeUTF(value:String):Void
	{
		if (value == null) throw Errors.nonNull("value");
		__data.writeUTF(value);
	}

	public function writeUTFBytes(value:String):Void
	{
		if (value == null) throw Errors.nonNull("value");
		__data.writeUTFBytes(value);
	}

	public function writeObject(object:Dynamic):Void
	{
		__data.objectEncoding = objectEncoding;
		__data.writeObject(object);
	}

	@:noCompletion private function get_endian():Endian
	{
		return __data.endian;
	}

	@:noCompletion private function set_endian(value:Endian):Endian
	{
		return __data.endian = value;
	}
}

@:noCompletion private typedef ByteArrayData = openfl.utils.ByteArray.ByteArrayData;
