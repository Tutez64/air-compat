package air.security;

import aircompat._internal.Aes;
import aircompat._internal.Errors;
import aircompat._internal.SecureRandom;
import openfl.utils.ByteArray;

/**
	AIR's encryption (`air.security.Encryption`, AIR 51): AES in CBC mode, with a key of 16, 24
	or 32 bytes and an initialization vector of 16, as AIR 51.4 does it, as tests/conformance
	records it.

	As in AIR, there is no padding: the data must be a multiple of 16 bytes long, or
	ArgumentError #1508 is thrown. The data, the key and the vector are read whole, whatever
	their positions, which are left as they were.
**/
class Encryption
{
	/** As in AIR, the class cannot be instantiated: its functions are static. */
	public function new()
	{
		throw Errors.withID(new openfl.errors.ArgumentError("Error #2012: Encryption$ class cannot be instantiated."), 2012);
	}

	public static function encrypt(data:ByteArray, key:ByteArray, iv:ByteArray):ByteArray
	{
		return __run(data, key, iv, true);
	}

	public static function decrypt(data:ByteArray, key:ByteArray, iv:ByteArray):ByteArray
	{
		return __run(data, key, iv, false);
	}

	/**
		`size` bytes from the system's cryptographically secure generator.
	**/
	public static function getRandomBytes(size:UInt):ByteArray
	{
		// AIR runs out of memory past what a ByteArray holds
		if ((size : Int) < 0) throw new aircompat._internal.Errors.MemoryError();
		return ByteArray.fromBytes(SecureRandom.bytes(size));
	}

	@:noCompletion private static function __run(data:ByteArray, key:ByteArray, iv:ByteArray, encrypt:Bool):ByteArray
	{
		if (data == null) throw Errors.nonNull("data");
		if (key == null) throw Errors.nonNull("key");
		if (iv == null) throw Errors.nonNull("iv");
		var keyLength:Int = key.length, ivLength:Int = iv.length, dataLength:Int = data.length;
		if (keyLength != 16 && keyLength != 24 && keyLength != 32) throw Errors.invalidArgument("key.length");
		if (ivLength != 16) throw Errors.invalidArgument("iv.length");
		if (dataLength % 16 != 0) throw Errors.invalidArgument("data.length");
		var result = ByteArray.fromBytes(Aes.cbc(__bytes(data), __bytes(key), __bytes(iv), encrypt));
		// AIR reads the vector through, which leaves it at its end
		iv.position = 16;
		return result;
	}

	@:noCompletion private static function __bytes(array:ByteArray):haxe.io.Bytes
	{
		var length:Int = array.length;
		var bytes = haxe.io.Bytes.alloc(length);
		if (length > 0) bytes.blit(0, (array : ByteArrayData), 0, length);
		return bytes;
	}
}

@:noCompletion private typedef ByteArrayData = openfl.utils.ByteArray.ByteArrayData;
