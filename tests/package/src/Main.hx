package;

import air.security.Digest;
import air.security.Encryption;
import air.utils.ZipArchive;
import air.utils.ZipEntry;
import openfl.display.Sprite;
import openfl.utils.ByteArray;

/**
	A project that takes air-compat from haxelib, as its package installs it: every class is
	reached through the library's include.xml, and used once.
**/
class Main extends Sprite
{
	public function new()
	{
		super();

		var text = new ByteArray();
		text.writeUTFBytes("abc");

		var archive = new ZipArchive();
		var entry = new ZipEntry("abc.txt");
		entry.data = text;
		archive.entries.push(entry);
		var zip = new ByteArray();
		archive.saveToByteArray(zip);
		var read = ZipArchive.loadFromByteArray(zip).findEntry("abc.txt").data;

		var key = Encryption.getRandomBytes(32), vector = Encryption.getRandomBytes(16);
		var block = new ByteArray();
		block.writeUTFBytes("sixteen bytes...");
		var opened = Encryption.decrypt(Encryption.encrypt(block, key, vector), key, vector);

		// lime.net.WebSocket, which air.net.WebSocket is over, came with Lime 8.4
		#if (lime >= version("8.4.0"))
		var socket = new air.net.WebSocket();
		var event = aircompat.WebSocketEvent.DATA;
		#else
		var event = "websocketData";
		#end

		Sys.println("package ok: " + hex(Digest.hash(Digest.SHA256, read)) + " " + opened.readUTFBytes(16) + " " + event);
		Sys.exit(0);
	}

	static function hex(bytes:ByteArray):String
	{
		var out = new StringBuf();
		for (i in 0...bytes.length) out.add(StringTools.hex(bytes[i], 2).toLowerCase());
		return out.toString();
	}
}
