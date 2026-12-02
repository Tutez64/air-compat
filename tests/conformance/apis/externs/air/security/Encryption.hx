package air.security;

/** AIR 51's Encryption, for the AIR build of the tests: Lime has no extern for it. **/
extern class Encryption
{
	function new():Void;
	static function encrypt(data:flash.utils.ByteArray, key:flash.utils.ByteArray, iv:flash.utils.ByteArray):flash.utils.ByteArray;
	static function decrypt(data:flash.utils.ByteArray, key:flash.utils.ByteArray, iv:flash.utils.ByteArray):flash.utils.ByteArray;
	static function getRandomBytes(size:UInt):flash.utils.ByteArray;
}
