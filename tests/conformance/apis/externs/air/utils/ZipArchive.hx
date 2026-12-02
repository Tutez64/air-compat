package air.utils;

/** AIR 51's ZipArchive, for the AIR build of the tests: Lime has no extern for it. **/
extern class ZipArchive extends flash.events.EventDispatcher
{
	var entries(default, never):flash.Vector<ZipEntry>;
	function new():Void;
	static function load(file:flash.filesystem.File):ZipArchive;
	static function loadFromByteArray(data:flash.utils.ByteArray):ZipArchive;
	static function createFromFolder(folder:flash.filesystem.File, recurse:Bool = true, compress:Bool = true, includeFolderEntries:Bool = false,
		followLinks:Bool = false):ZipArchive;
	function save(file:flash.filesystem.File):UInt;
	function saveToByteArray(bytes:flash.utils.ByteArray):UInt;
	function extractFiles(folder:flash.filesystem.File):UInt;
	function removeEntry(entry:String):Bool;
	function findEntry(entry:String):ZipEntry;
	function addFilesAsync(folder:flash.filesystem.File, recurse:Bool = true, compress:Bool = true, includeFolderEntries:Bool = false,
		followLinks:Bool = false):Void;
	function extractFilesAsync(folder:flash.filesystem.File):Void;
}
