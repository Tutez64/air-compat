package air.security;

/** AIR 50's Digest, for the AIR build of the tests: Lime has no extern for it. **/
extern class Digest
{
	static var MD5(default, never):String;
	static var SHA1(default, never):String;
	static var SHA256(default, never):String;
	static var SHA512(default, never):String;
	var endian:flash.utils.Endian;
	var objectEncoding:UInt;
	function new(algorithm:String):Void;
	static function hash(algorithm:String, data:flash.utils.ByteArray):flash.utils.ByteArray;
	function digest():flash.utils.ByteArray;
	function reset():Void;
	function writeBoolean(value:Bool):Void;
	function writeByte(value:Int):Void;
	function writeBytes(bytes:flash.utils.ByteArray, offset:UInt = 0, length:UInt = 0):Void;
	function writeDouble(value:Float):Void;
	function writeFloat(value:Float):Void;
	function writeInt(value:Int):Void;
	function writeMultiByte(value:String, charSet:String):Void;
	function writeObject(object:Dynamic):Void;
	function writeShort(value:Int):Void;
	function writeUTF(value:String):Void;
	function writeUTFBytes(value:String):Void;
	function writeUnsignedInt(value:UInt):Void;
}
