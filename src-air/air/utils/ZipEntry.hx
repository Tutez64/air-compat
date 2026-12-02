package air.utils;

import aircompat._internal.Errors;
import haxe.io.Bytes;
import openfl.utils.ByteArray;
#if sys
import openfl.filesystem.File;
#end

/**
	An entry of a zip archive (`air.utils.ZipEntry`, AIR 51): its name, its data, whether it is
	compressed, its flags (a Unix mode and type in the high 16 bits, DOS attributes in the low ones)
	and when it was modified. It behaves as AIR 51.4's does, as tests/conformance records it.

	`clone()` copies the entry: AIR's returns null.
**/
class ZipEntry
{
	public static inline var FILE:UInt = 0x80000000;
	public static inline var DIRECTORY:UInt = 0x40000000;
	public static inline var LINK:UInt = 0x20000000;
	public static inline var OWNER_READ:UInt = 0x01000000;
	public static inline var OWNER_WRITE:UInt = 0x00800000;
	public static inline var OWNER_EXECUTE:UInt = 0x00400000;
	public static inline var GROUP_READ:UInt = 0x00200000;
	public static inline var GROUP_WRITE:UInt = 0x00100000;
	public static inline var GROUP_EXECUTE:UInt = 0x00080000;
	public static inline var OTHER_READ:UInt = 0x00040000;
	public static inline var OTHER_WRITE:UInt = 0x00020000;
	public static inline var OTHER_EXECUTE:UInt = 0x00010000;

	/** The path in the archive, folders separated by `/`; a folder's ends with `/`. */
	public var name:String;

	/** Whether the data is deflated in the archive, or stored. */
	public var compress:Bool;

	/** The data, the same ByteArray each time: writing to it changes the entry's. */
	public var data(get, set):ByteArray;

	public var flags:UInt;

	/** When the entry was modified, null for a new entry. */
	public var modified:Date;

	@:noCompletion private var __data:ByteArray;

	// An entry loaded from an archive keeps its data as it was there until it is read
	@:noCompletion private var __raw:Bytes;
	@:noCompletion private var __method:Int;
	@:noCompletion private var __crc:Int;
	@:noCompletion private var __size:Int;

	// Bool arguments with a default are Null<Bool> here: hxcpp passes a plain Bool's as hx::Null<bool>,
	// which leaves its value unset when it is left out, and GCC at -O2 can read that value as the result
	public function new(name:String, compress:Null<Bool> = true)
	{
		this.name = name;
		this.compress = compress;
		this.flags = FILE | OWNER_READ | OWNER_WRITE | GROUP_READ | OTHER_READ;
	}

	#if sys
	/**
		An entry with the content of `file`, named after it (its name alone, not its path), with
		its modification date and its permissions. A folder gives an empty entry, as in AIR.
	**/
	public static function createFromFile(file:File, compress:Bool):ZipEntry
	{
		if (file == null) throw Errors.nonNull("file");
		if (!file.exists) throw Errors.io(3003);
		var entry = new ZipEntry(file.name, compress);
		entry.flags = FILE | (__permissions(file.nativePath, false) << 16);
		entry.modified = file.modificationDate;
		var data = new ByteArray();
		if (!file.isDirectory)
		{
			var bytes = sys.io.File.getBytes(file.nativePath);
			data.writeBytes(ByteArray.fromBytes(bytes));
		}
		entry.__data = data;
		return entry;
	}

	/**
		A file's or a folder's Unix permissions: on Windows, which has none, those AIR gives, 644
		for a file and 755 for a folder.
	**/
	@:noCompletion private static function __permissions(path:String, folder:Bool):Int
	{
		if (Sys.systemName() == "Windows") return folder ? 493 : 420;
		try
		{
			return sys.FileSystem.stat(path).mode & 511;
		}
		catch (e:Dynamic)
		{
			return folder ? 493 : 420;
		}
	}
	#end

	/**
		A copy of the entry, with a copy of its data.
	**/
	public function clone():ZipEntry
	{
		var entry = new ZipEntry(name, compress);
		entry.flags = flags;
		entry.modified = modified != null ? Date.fromTime(modified.getTime()) : null;
		var source = data;
		var copy = new ByteArray();
		var length:Int = source.length;
		if (length > 0) copy.writeBytes(source, 0, length);
		copy.position = source.position;
		entry.__data = copy;
		return entry;
	}

	@:noCompletion private function get_data():ByteArray
	{
		if (__data == null)
		{
			__data = new ByteArray();
			if (__raw != null)
			{
				if (__method == 8)
				{
					// An entry deflated without any data, as AIR writes an empty one, is empty
					if (__raw.length > 0)
					{
						var inflated = ByteArray.fromBytes(__raw);
						inflated.uncompress(DEFLATE);
						__data = inflated;
					}
					__data.position = 0;
				}
				else
				{
					// A stored entry, and one compressed some other way, comes as it is, as AIR
					// leaves it: at its end
					__data.writeBytes(ByteArray.fromBytes(__raw));
				}
				__raw = null;
			}
		}
		return __data;
	}

	@:noCompletion private function set_data(value:ByteArray):ByteArray
	{
		__raw = null;
		__data = value != null ? value : new ByteArray();
		return value;
	}
}
