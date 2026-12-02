package air.utils;

/** AIR 51's ZipEntry, for the AIR build of the tests: Lime has no extern for it. **/
extern class ZipEntry
{
	static var FILE(default, never):UInt;
	static var DIRECTORY(default, never):UInt;
	static var LINK(default, never):UInt;
	static var OWNER_READ(default, never):UInt;
	static var OWNER_WRITE(default, never):UInt;
	static var OWNER_EXECUTE(default, never):UInt;
	static var GROUP_READ(default, never):UInt;
	static var GROUP_WRITE(default, never):UInt;
	static var GROUP_EXECUTE(default, never):UInt;
	static var OTHER_READ(default, never):UInt;
	static var OTHER_WRITE(default, never):UInt;
	static var OTHER_EXECUTE(default, never):UInt;
	var name:String;
	var compress:Bool;
	var data:flash.utils.ByteArray;
	var flags:UInt;
	var modified:Date;
	function new(name:String, compress:Bool = true):Void;
	static function createFromFile(file:flash.filesystem.File, compress:Bool):ZipEntry;
	function clone():ZipEntry;
}
