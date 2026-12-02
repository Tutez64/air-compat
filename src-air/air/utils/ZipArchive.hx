package air.utils;

import aircompat._internal.Errors;
import haxe.crypto.Crc32;
import haxe.io.Bytes;
import openfl.events.Event;
import openfl.events.EventDispatcher;
import openfl.utils.ByteArray;
import openfl.utils.CompressionAlgorithm;
import openfl.Vector;
#if sys
import openfl.filesystem.File;
#end

/**
	A zip archive (`air.utils.ZipArchive`, AIR 51), loaded from a ByteArray or a file, made from
	a folder, or built entry by entry in `entries`. It behaves as AIR 51.4's does, as
	tests/conformance records it: the same entries, flags and dates from an archive, the same
	bytes written, the same errors thrown with the same numbers.

	Where AIR fails, this does what the zip format has it instead, as
	tests/conformance/divergences.txt lists: AIR writes a modification time in UTC and reads it
	back as local time, writes an empty deflated entry without its final block, crashes on an
	archive without entries, and on Windows extracts no file whose name is not ASCII. And
	`addFilesAsync` does not throw IllegalOperationError #2014, which AIR does although it goes
	on and completes.

	The functions that take a `File` are only on targets with a file system. Their Bool arguments
	with a default are Null<Bool>, as ZipEntry's constructor says why.
**/
@:access(air.utils.ZipEntry)
#if cpp
@:cppFileCode('#include <sys/types.h>\n#include <sys/stat.h>\n#ifdef HX_WINDOWS\n#include <sys/utime.h>\n#else\n#include <utime.h>\n#endif')
#end
class ZipArchive extends EventDispatcher
{
	/** The entries, in the order they are written: the same Vector each time, which may be changed. */
	public var entries(get, never):Vector<ZipEntry>;

	@:noCompletion private var __entries:Vector<ZipEntry>;

	public function new()
	{
		super();
		__entries = new Vector<ZipEntry>();
	}

	/**
		The archive `data` holds, all of it whatever its position, which is left as it was.
		Data that is not a zip archive throws IOError #3000, as in AIR.
	**/
	public static function loadFromByteArray(data:ByteArray):ZipArchive
	{
		if (data == null) throw Errors.nonNull("bytes");
		var length:Int = data.length;
		var bytes = Bytes.alloc(length);
		if (length > 0) bytes.blit(0, (data : ByteArrayData), 0, length);
		return __read(bytes);
	}

	/**
		The entry named `entry` exactly, or null.
	**/
	public function findEntry(entry:String):ZipEntry
	{
		for (e in __entries)
		{
			if (e.name == entry) return e;
		}
		return null;
	}

	/**
		Removes the entry named `entry` exactly, and says whether there was one.
	**/
	public function removeEntry(entry:String):Bool
	{
		for (i in 0...__entries.length)
		{
			if (__entries[i].name == entry)
			{
				__entries.splice(i, 1);
				return true;
			}
		}
		return false;
	}

	/**
		Writes the archive into `bytes` at its position, over what is there, and returns the
		number of bytes written; the position ends after them.
	**/
	public function saveToByteArray(bytes:ByteArray):UInt
	{
		if (bytes == null) throw Errors.nonNull("bytes");
		var written = __write();
		bytes.writeBytes(ByteArray.fromBytes(written), 0, written.length);
		return written.length;
	}

	#if sys
	/**
		The archive in `file`. A file that does not exist, a folder, or a file that is not a zip
		archive throws IOError #3000, as in AIR.
	**/
	public static function load(file:File):ZipArchive
	{
		if (file == null) throw Errors.nonNull("file");
		if (!file.exists || file.isDirectory) throw Errors.io(3000);
		return __read(sys.io.File.getBytes(file.nativePath));
	}

	/**
		An archive of the files in `folder`, and of those in its folders when `recurse` is true,
		named by their paths in it, folder after folder as they come. `includeFolderEntries` adds
		an entry for each folder. Links are followed whatever `followLinks` says.
	**/
	public static function createFromFolder(folder:File, recurse:Null<Bool> = true, compress:Null<Bool> = true,
			includeFolderEntries:Null<Bool> = false, followLinks:Null<Bool> = false):ZipArchive
	{
		if (folder == null) throw Errors.nonNull("folder");
		if (!folder.exists) throw Errors.io(3003);
		if (!folder.isDirectory) throw Errors.io(3007);
		var archive = new ZipArchive();
		__collect(archive.__entries, folder, "", recurse, compress, includeFolderEntries, false);
		return archive;
	}

	/**
		Adds the files of `folder` to the entries, as `createFromFolder` makes them but level after
		level, and dispatches `complete` when they are in. A folder that does not exist throws
		IllegalOperationError #2014, as in AIR.
	**/
	public function addFilesAsync(folder:File, recurse:Null<Bool> = true, compress:Null<Bool> = true, includeFolderEntries:Null<Bool> = false,
			followLinks:Null<Bool> = false):Void
	{
		if (folder == null) throw Errors.nonNull("folder");
		if (!folder.exists || !folder.isDirectory) throw Errors.notAvailable();
		haxe.Timer.delay(function()
		{
			__collect(__entries, folder, "", recurse, compress, includeFolderEntries, true);
			dispatchEvent(new Event(Event.COMPLETE));
		}, 0);
	}

	/**
		Writes the archive to `file`, making its folder if it has none, and returns the number of
		bytes written. A folder throws IOError #3006, as in AIR.
	**/
	public function save(file:File):UInt
	{
		if (file == null) throw Errors.nonNull("file");
		if (file.exists && file.isDirectory) throw Errors.io(3006);
		var written = __write();
		var parent = haxe.io.Path.directory(file.nativePath);
		if (parent != "" && !sys.FileSystem.exists(parent)) sys.FileSystem.createDirectory(parent);
		sys.io.File.saveBytes(file.nativePath, written);
		// OpenFL's File keeps its size and dates until it changes the file itself
		@:privateAccess file.__fileStatsDirty = true;
		return written.length;
	}

	/**
		Writes the entries as files and folders into `folder`, which must exist (or AIR throws
		IllegalOperationError #2014), with their modification dates where the target can set them
		(C++). An entry whose name has a `.` or `..` part is left out, as in AIR. Returns the
		number of entries written.
	**/
	public function extractFiles(folder:File):UInt
	{
		if (folder == null) throw Errors.nonNull("folder");
		if (!folder.exists || !folder.isDirectory) throw Errors.notAvailable();
		return __extract(folder.nativePath);
	}

	/**
		`extractFiles`, then the `complete` event.
	**/
	public function extractFilesAsync(folder:File):Void
	{
		if (folder == null) throw Errors.nonNull("folder");
		if (!folder.exists || !folder.isDirectory) throw Errors.notAvailable();
		var path = folder.nativePath;
		haxe.Timer.delay(function()
		{
			__extract(path);
			dispatchEvent(new Event(Event.COMPLETE));
		}, 0);
	}

	@:noCompletion private static function __collect(entries:Vector<ZipEntry>, folder:File, prefix:String, recurse:Bool, compress:Bool,
			includeFolderEntries:Bool, levelByLevel:Bool):Void
	{
		var pending:Array<{folder:File, prefix:String}> = [];
		for (child in __listing(folder))
		{
			var name = prefix + child.name;
			if (child.isDirectory)
			{
				if (includeFolderEntries)
				{
					var entry = new ZipEntry(name + "/", compress);
					entry.flags = ZipEntry.DIRECTORY | (ZipEntry.__permissions(child.nativePath, true) << 16);
					entry.modified = child.modificationDate;
					entry.__data = new ByteArray();
					entries.push(entry);
				}
				if (recurse)
				{
					if (levelByLevel) pending.push({folder: child, prefix: name + "/"});
					else __collect(entries, child, name + "/", recurse, compress, includeFolderEntries, false);
				}
			}
			else
			{
				var entry = ZipEntry.createFromFile(child, compress);
				entry.name = name;
				entries.push(entry);
			}
		}
		// Level after level: what a folder holds comes after all of its level
		var i = 0;
		while (i < pending.length)
		{
			var next = pending[i++];
			for (child in __listing(next.folder))
			{
				var name = next.prefix + child.name;
				if (child.isDirectory)
				{
					if (includeFolderEntries)
					{
						var entry = new ZipEntry(name + "/", compress);
						entry.flags = ZipEntry.DIRECTORY | (ZipEntry.__permissions(child.nativePath, true) << 16);
						entry.modified = child.modificationDate;
						entry.__data = new ByteArray();
						entries.push(entry);
					}
					if (recurse) pending.push({folder: child, prefix: name + "/"});
				}
				else
				{
					var entry = ZipEntry.createFromFile(child, compress);
					entry.name = name;
					entries.push(entry);
				}
			}
		}
	}

	/**
		A folder's files and folders in the order Windows lists them, which AIR follows there:
		by name, letters of either case together.
	**/
	@:noCompletion private static function __listing(folder:File):Array<File>
	{
		var children = folder.getDirectoryListing();
		children.sort(function(a, b)
		{
			var x = a.name.toUpperCase(), y = b.name.toUpperCase();
			return x < y ? -1 : (x > y ? 1 : 0);
		});
		return children;
	}

	@:noCompletion private function __extract(root:String):Int
	{
		var count = 0;
		for (entry in __entries)
		{
			var name = entry.name != null ? entry.name : "";
			var folder = StringTools.endsWith(name, "/") || (entry.flags & ZipEntry.DIRECTORY) != 0;
			var parts = name.split("/");
			if (parts.length > 1 && parts[parts.length - 1] == "") parts.pop();
			var path = root;
			var safe = parts.length > 0;
			for (i in 0...parts.length)
			{
				var part = parts[i];
				if (part == "" || part == "." || part == "..")
				{
					safe = false;
					break;
				}
				path = haxe.io.Path.join([path, part]);
				// AIR makes the folders of a path as far as the part it refuses
				if (i < parts.length - 1 && !sys.FileSystem.exists(path)) sys.FileSystem.createDirectory(path);
			}
			if (!safe) continue;

			if (folder)
			{
				if (!sys.FileSystem.exists(path)) sys.FileSystem.createDirectory(path);
			}
			else
			{
				var data = entry.data;
				var length:Int = data.length;
				var bytes = Bytes.alloc(length);
				if (length > 0) bytes.blit(0, (data : ByteArrayData), 0, length);
				sys.io.File.saveBytes(path, bytes);
				if (entry.modified != null) __setModified(path, entry.modified.getTime() / 1000);
			}
			count++;
		}
		return count;
	}

	/** Sets a file's modification time: Haxe's standard library cannot, so only C++ does. */
	#if cpp
	@:functionCode('
		#ifdef HX_WINDOWS
		struct _utimbuf times;
		times.actime = times.modtime = (time_t)seconds;
		_wutime(path.wchar_str(), &times);
		#else
		struct utimbuf times;
		times.actime = times.modtime = (time_t)seconds;
		utime(path.utf8_str(), &times);
		#endif
	')
	#end
	@:noCompletion private static function __setModified(path:String, seconds:Float):Void {}
	#end

	@:noCompletion private function get_entries():Vector<ZipEntry>
	{
		return __entries;
	}

	// --- The zip format

	@:noCompletion private static function __read(bytes:Bytes):ZipArchive
	{
		var archive = new ZipArchive();
		var length = bytes.length;

		// The end of central directory record, its comment last
		var end = length - 22;
		while (end >= 0 && end >= length - 22 - 65535)
		{
			if (bytes.getInt32(end) == 0x06054b50) break;
			end--;
		}
		if (end < 0 || end < length - 22 - 65535) throw Errors.io(3000);

		var count = bytes.getUInt16(end + 10);
		var offset = bytes.getInt32(end + 16);
		for (i in 0...count)
		{
			if (offset < 0 || offset + 46 > length || bytes.getInt32(offset) != 0x02014b50) throw Errors.io(3000);
			var flag = bytes.getUInt16(offset + 8);
			var method = bytes.getUInt16(offset + 10);
			var time = bytes.getUInt16(offset + 12);
			var date = bytes.getUInt16(offset + 14);
			var crc = bytes.getInt32(offset + 16);
			var compressed = bytes.getInt32(offset + 20);
			var size = bytes.getInt32(offset + 24);
			var nameLength = bytes.getUInt16(offset + 28);
			var extraLength = bytes.getUInt16(offset + 30);
			var commentLength = bytes.getUInt16(offset + 32);
			var external = bytes.getInt32(offset + 38);
			var local = bytes.getInt32(offset + 42);
			if (offset + 46 + nameLength > length) throw Errors.io(3000);
			var name = __name(bytes.sub(offset + 46, nameLength), (flag & 0x800) != 0);

			if (local < 0 || local + 30 > length || bytes.getInt32(local) != 0x04034b50) throw Errors.io(3000);
			var start = local + 30 + bytes.getUInt16(local + 26) + bytes.getUInt16(local + 28);
			if (compressed < 0 || start + compressed > length) throw Errors.io(3000);

			var entry = new ZipEntry(name, method == 8);
			entry.flags = __flags(external);
			// No date at all, as AIR writes an entry without one, reads back as none
			entry.modified = date == 0 ? null : new Date((date >> 9) + 1980, ((date >> 5) & 15) - 1, date & 31, time >> 11, (time >> 5) & 63, (time & 31) * 2);
			entry.__raw = bytes.sub(start, compressed);
			entry.__method = method;
			entry.__crc = crc;
			entry.__size = size;
			archive.__entries.push(entry);

			offset += 46 + nameLength + extraLength + commentLength;
		}
		return archive;
	}

	/**
		An entry's flags from its external attributes as AIR reads them: as they are when they
		have a Unix mode, or from the DOS attributes alone, a folder 755, a file 644, read-only
		without the write bits, no attributes at all 600.
	**/
	@:noCompletion private static function __flags(external:Int):UInt
	{
		if ((external >>> 16) != 0) return external;
		var dos = external & 0xFF;
		var mode = if ((dos & 0x10) != 0) 0x41ED else if (dos == 0) 0x0180 else 0x81A4;
		if ((dos & 0x01) != 0) mode &= ~0x92;
		return (mode << 16) | dos;
	}

	/**
		A name in UTF-8 when it is flagged so or reads as UTF-8, as AIR reads it, byte by byte
		(ISO 8859-1) otherwise.
	**/
	@:noCompletion private static function __name(bytes:Bytes, utf8:Bool):String
	{
		if (utf8 || __isUtf8(bytes)) return bytes.getString(0, bytes.length, UTF8);
		// Each byte a character, through UTF-8: Neko's strings are bytes
		var latin1 = new haxe.io.BytesBuffer();
		for (i in 0...bytes.length)
		{
			var c = bytes.get(i);
			if (c < 0x80)
			{
				latin1.addByte(c);
			}
			else
			{
				latin1.addByte(0xC0 | (c >> 6));
				latin1.addByte(0x80 | (c & 0x3F));
			}
		}
		var utf8 = latin1.getBytes();
		return utf8.getString(0, utf8.length, UTF8);
	}

	@:noCompletion private static function __isUtf8(bytes:Bytes):Bool
	{
		var i = 0, length = bytes.length;
		while (i < length)
		{
			var c = bytes.get(i);
			var follow = if (c < 0x80) 0 else if (c >= 0xC2 && c < 0xE0) 1 else if (c >= 0xE0 && c < 0xF0) 2 else if (c >= 0xF0 && c < 0xF5) 3 else -1;
			if (follow < 0 || i + follow >= length) return false;
			for (j in 1...follow + 1)
			{
				if ((bytes.get(i + j) & 0xC0) != 0x80) return false;
			}
			i += follow + 1;
		}
		return true;
	}

	@:noCompletion private function __write():Bytes
	{
		var output = new haxe.io.BytesOutput();
		var central = new haxe.io.BytesOutput();
		var count = 0;
		for (entry in __entries)
		{
			var nameBytes = Bytes.ofString(entry.name != null ? entry.name : "");
			var method = entry.compress ? 8 : 0;
			var data:Bytes, crc:Int, size:Int;

			if (entry.__raw != null && entry.__method == method && (method == 8 || method == 0))
			{
				// Untouched since it was read, and written as it was there
				data = entry.__raw;
				crc = entry.__crc;
				size = entry.__size;
			}
			else
			{
				var source = entry.data;
				var length:Int = source.length;
				var raw = Bytes.alloc(length);
				if (length > 0) raw.blit(0, (source : ByteArrayData), 0, length);
				crc = Crc32.make(raw);
				size = length;
				data = method == 8 ? __deflate(raw) : raw;
			}

			var dos = __dosTime(entry.modified);
			var offset = output.length;

			output.writeInt32(0x04034b50);
			output.writeUInt16(20);
			output.writeUInt16(0);
			output.writeUInt16(method);
			output.writeUInt16(dos.time);
			output.writeUInt16(dos.date);
			output.writeInt32(crc);
			output.writeInt32(data.length);
			output.writeInt32(size);
			output.writeUInt16(nameBytes.length);
			output.writeUInt16(0);
			output.write(nameBytes);
			output.write(data);

			central.writeInt32(0x02014b50);
			// Made by MS-DOS, version 2.0, as AIR writes it
			central.writeUInt16(20);
			central.writeUInt16(20);
			central.writeUInt16(0);
			central.writeUInt16(method);
			central.writeUInt16(dos.time);
			central.writeUInt16(dos.date);
			central.writeInt32(crc);
			central.writeInt32(data.length);
			central.writeInt32(size);
			central.writeUInt16(nameBytes.length);
			central.writeUInt16(0);
			central.writeUInt16(0);
			central.writeUInt16(0);
			central.writeUInt16(0);
			central.writeInt32(entry.flags);
			central.writeInt32(offset);
			central.write(nameBytes);
			count++;
		}

		var directory = central.getBytes();
		var start = output.length;
		output.write(directory);
		output.writeInt32(0x06054b50);
		output.writeUInt16(0);
		output.writeUInt16(0);
		output.writeUInt16(count);
		output.writeUInt16(count);
		output.writeInt32(directory.length);
		output.writeInt32(start);
		output.writeUInt16(0);
		return output.getBytes();
	}

	/**
		Raw deflate, as zlib's default level makes it, which AIR's matches. An empty entry gets
		its final block, which AIR leaves out.
	**/
	@:noCompletion private static function __deflate(raw:Bytes):Bytes
	{
		if (raw.length == 0)
		{
			var empty = Bytes.alloc(2);
			empty.set(0, 0x03);
			empty.set(1, 0x00);
			return empty;
		}
		var array = ByteArray.fromBytes(raw);
		array.compress(CompressionAlgorithm.DEFLATE);
		var length:Int = array.length;
		var out = Bytes.alloc(length);
		out.blit(0, (array : ByteArrayData), 0, length);
		return out;
	}

	/**
		A date as the DOS time and date a zip holds, in local time; one before 1980 as 1980-01-01,
		and none as zeros, as AIR writes it.
	**/
	@:noCompletion private static function __dosTime(date:Date):{time:Int, date:Int}
	{
		if (date == null) return {time: 0, date: 0};
		if (date.getFullYear() < 1980) return {time: 0, date: (1 << 5) | 1};
		return {
			time: (date.getHours() << 11) | (date.getMinutes() << 5) | (date.getSeconds() >> 1),
			date: ((date.getFullYear() - 1980) << 9) | ((date.getMonth() + 1) << 5) | date.getDate()
		};
	}
}

@:noCompletion private typedef ByteArrayData = openfl.utils.ByteArray.ByteArrayData;
