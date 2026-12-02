package;

import air.security.Digest;
import air.security.Encryption;
import air.utils.ZipArchive;
import air.utils.ZipEntry;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.utils.ByteArray;
#if (air || sys)
import openfl.filesystem.File;
import openfl.filesystem.FileMode;
import openfl.filesystem.FileStream;
#end

/**
	One scenario: what it does, and for one that waits on events, `done` to call when it is over.
**/
typedef Scenario =
{
	name:String,
	?run:Void->Void,
	?async:(Void->Void)->Void,
	/** Only where there is a file system: AIR and the sys targets. */
	?files:Bool,
	/** Why AIR itself crashes on this scenario: it is skipped there, and played on the other targets. */
	?crashesAir:String
}

/**
	The client of the conformance scenarios for AIR's APIs that are not network ones: Digest,
	Encryption, ZipArchive and ZipEntry.

	The same source runs in AIR, where the classes are the runtime's, and on Lime's targets with
	air-compat. Each scenario logs what it gets and every exception as one line,
	`CLI|scenario|...`, and compare.py compares the lines with AIR's.
**/
class Main extends Sprite
{
	/** A zip Python's zipfile wrote: a deflated file, a stored one, a folder, a file with a name that is not ASCII, and a comment. */
	static inline var REFERENCE_ZIP = "504b03041400000008002541c75a95a9e79a110000001f0000000c0000006465666c617465642e747874cb48cdc9c957c8c0205352d372124b5201504b0304140000000000831822583c2ea60d28000000280000000a00000073746f7265642e62696e000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f2021222324252627504b03041400000000007dbf9f5700000000000000000000000007000000666f6c6465722f504b0304140000080800a3204354d46cd144070000000500000010000000666f6c6465722f636166c3a92e7478743bbcb2e4f04a00504b010214031400000008002541c75a95a9e79a110000001f0000000c0000000000000000000000a481000000006465666c617465642e747874504b01021403140000000000831822583c2ea60d28000000280000000a0000000000000000000000ed813b00000073746f7265642e62696e504b010214031400000000007dbf9f57000000000000000000000000070000000000000000001000ed418b000000666f6c6465722f504b01021403140000080800a3204354d46cd14407000000050000001000000000000000000000008001b0000000666f6c6465722f636166c3a92e747874504b05060000000004000400e5000000e500000009006120636f6d6d656e74";

	/** Entries of each kind of system and attributes, a symbolic link, a backslash in a name, an odd second. */
	static inline var FLAGS_ZIP = "504b03041400000000008318225043beb7e8010000000100000007000000756e697836303061504b030414000000000083182250fc2f6f460600000006000000040000006c696e6b746172676574504b030414000000000083182250f9efbe71010000000100000007000000646f7366696c6562504b0304140000000000831822506fdfb90601000000010000000b000000646f73726561646f6e6c7963504b03041400000000008318225000000000000000000000000007000000646f736469722f504b030414000000000083182250cc4add98010000000100000008000000756e69787a65726f64504b0304140000000000831822505a7adaef010000000100000007000000646f737a65726f65504b030414000000000083182250e02bd3760100000001000000040000006578656366504b030414000000000083182250761bd40101000000010000000c00000077696e5c706174682e74787467504b030414000000000083182250e7066b910100000001000000040000006e74667368504b0304140000000000831822500000000000000000000000000e000000756e69786469726e6f736c617368504b03041400000000008318225071366ce60100000001000000090000006f64647365636f6e6469504b010214031400000000008318225043beb7e80100000001000000070000000000000000000000808100000000756e6978363030504b0102140314000000000083182250fc2f6f460600000006000000040000000000000000000000ffa1260000006c696e6b504b0102140014000000000083182250f9efbe71010000000100000007000000000000000000200000004e000000646f7366696c65504b01021400140000000000831822506fdfb90601000000010000000b0000000000000000002100000074000000646f73726561646f6e6c79504b010214001400000000008318225000000000000000000000000007000000000000000000100000009e000000646f736469722f504b0102140314000000000083182250cc4add9801000000010000000800000000000000000000008001c3000000756e69787a65726f504b01021400140000000000831822505a7adaef01000000010000000700000000000000000000008001ea000000646f737a65726f504b0102140314000000000083182250e02bd3760100000001000000040000000000000000000000ff811001000065786563504b0102140014000000000083182250761bd40101000000010000000c000000000000000000200000003301000077696e5c706174682e747874504b0102140b14000000000083182250e7066b91010000000100000004000000000000000000200000005e0100006e746673504b01021403140000000000831822500000000000000000000000000e0000000000000000000000ed4181010000756e69786469726e6f736c617368504b010214031400000000008318225071366ce60100000001000000090000000000000000000000a481ad0100006f64647365636f6e64504b0506000000000c000c0086020000d50100000000";

	/** A name in CP437, without the UTF-8 flag. */
	static inline var CP437_ZIP = "504b030414000000000083182250cb67657f01000000010000000b00000063703433372d822e7478746a504b0102140014000000000083182250cb67657f01000000010000000b000000000000000000200000000000000063703433372d822e747874504b05060000000001000100390000002a0000000000";

	/** An entry written to a stream: sizes and CRC in a data descriptor after the data. */
	static inline var DESCRIPTOR_ZIP = "504b0304140008000800831822500000000000000000000000000c00000073747265616d65642e7478742b2e294a4dcc4d4d5128a6360300504b07085c62ad8a0e0000005a000000504b01021403140008000800831822505c62ad8a0e0000005a0000000c0000000000000000000000a4810000000073747265616d65642e747874504b050600000000010001003a000000480000000000";

	/** A stored entry, and one compressed with bzip2. */
	static inline var BZIP_ZIP = "504b03041400000000008318225047dddc79020000000200000009000000706c61696e2e7478746f6b504b03042e0000000c0083182250a85b64d2310000003200000008000000627a69702e747874425a68393141592653591741886b0000099180400010204010200020a543d419a0f2713264c9f1772453850901741886b0504b010214031400000000008318225047dddc790200000002000000090000000000000000000000a48100000000706c61696e2e747874504b01022e032e0000000c0083182250a85b64d23100000032000000080000000000000000000000a48129000000627a69702e747874504b050600000000020002006d000000800000000000";

	/** DOS attributes alone and together, and Unix modes with DOS bits. */
	static inline var ATTRS_ZIP = "504b0304140000000000831822505d576208010000000100000005000000646f7330316b504b0304140000000000831822505d576208010000000100000005000000646f7330326b504b0304140000000000831822505d576208010000000100000005000000646f7330346b504b0304140000000000831822505d576208010000000100000005000000646f7333306b504b0304140000000000831822505d576208010000000100000005000000646f7331316b504b0304140000000000831822505d576208010000000100000005000000646f7338306b504b0304140000000000831822505d576208010000000100000005000000646f7333316b504b0304140000000000831822505d576208010000000100000005000000646f7330386b504b030414000000000083182250fec2069601000000010000000a000000646f73756e69783630306c504b03041400000000008318225068f201e101000000010000000b000000756e6978646f73626974736d504b030414000000000083182250d2a3087801000000010000000b000000756e69786c6f776f6e6c796e504b01021400140000000000831822505d5762080100000001000000050000000000000000000100000000000000646f733031504b01021400140000000000831822505d5762080100000001000000050000000000000000000200000024000000646f733032504b01021400140000000000831822505d5762080100000001000000050000000000000000000400000048000000646f733034504b01021400140000000000831822505d576208010000000100000005000000000000000000300000006c000000646f733330504b01021400140000000000831822505d5762080100000001000000050000000000000000001100000090000000646f733131504b01021400140000000000831822505d57620801000000010000000500000000000000000080000000b4000000646f733830504b01021400140000000000831822505d57620801000000010000000500000000000000000031000000d8000000646f733331504b01021400140000000000831822505d57620801000000010000000500000000000000000008000000fc000000646f733038504b0102140014000000000083182250fec2069601000000010000000a0000000000000000002000808120010000646f73756e6978363030504b010214031400000000008318225068f201e101000000010000000b0000000000000000002100000049010000756e6978646f7362697473504b0102140314000000000083182250d2a3087801000000010000000b0000000000000000000000a40173010000756e69786c6f776f6e6c79504b0506000000000b000b00420200009d0100000000";

	/** A name in UTF-8 without the UTF-8 flag. */
	static inline var NOFLAG_ZIP = "504b03041400000000008318225044930f0f01000000010000000b000000757466382dc3a92e7478746f504b010214001400000000008318225044930f0f01000000010000000b0000000000000000002000000000000000757466382dc3a92e747874504b05060000000001000100390000002a0000000000";

	var scenarios:Array<Scenario>;
	var index = 0;
	var current = "RUN";
	#if (air || sys)
	var temp:File;
	#end

	public function new()
	{
		super();
		haxe.Timer.delay(start, 100);
	}

	function start():Void
	{
		#if flash
		flash.Lib.current.loaderInfo.uncaughtErrorEvents.addEventListener(flash.events.UncaughtErrorEvent.UNCAUGHT_ERROR, function(e:flash.events.UncaughtErrorEvent)
		{
			e.preventDefault();
			line(current, "uncaught " + describeError(e.error));
		});
		#end

		scenarios = makeScenarios();
		line("RUN", "scenarios=" + scenarios.length);
		next();
	}

	function next():Void
	{
		if (index >= scenarios.length)
		{
			#if (air || sys)
			if (temp != null) try temp.deleteDirectory(true) catch (e:Dynamic) {}
			#end
			line("RUN", "done");
			haxe.Timer.delay(quit, 300);
			return;
		}

		var s = scenarios[index++];
		current = s.name;
		#if !(air || sys)
		if (s.files)
		{
			line(s.name, "skipped: no file system");
			next();
			return;
		}
		#end
		#if air
		if (s.crashesAir != null)
		{
			line(s.name, "skipped: crashes AIR (" + s.crashesAir + ")");
			next();
			return;
		}
		#end
		var finished = false;
		function done()
		{
			if (finished) return;
			finished = true;
			line(s.name, "end");
			haxe.Timer.delay(next, 10);
		}
		try
		{
			if (s.async != null)
			{
				s.async(done);
				// A scenario whose events never come ends anyway
				haxe.Timer.delay(function()
				{
					if (!finished) line(s.name, "timeout");
					done();
				}, 10000);
			}
			else
			{
				s.run();
				done();
			}
		}
		catch (e:Dynamic)
		{
			line(s.name, "throws " + describeError(e));
			done();
		}
	}

	// Neko refuses a function as big as all the scenarios together: they come in parts
	var list:Array<Scenario> = [];

	function add(name:String, run:Void->Void) list.push({name: name, run: run});

	function addFiles(name:String, run:Void->Void) list.push({name: name, run: run, files: true});

	function addRisky(name:String, crashesAir:String, run:Void->Void)
		list.push({name: name, run: run, crashesAir: crashesAir, files: StringTools.startsWith(name, "zip-files-")});

	function addAsync(name:String, async:(Void->Void)->Void) list.push({name: name, async: async, files: true});

	function makeScenarios():Array<Scenario>
	{
		digestScenarios();
		encryptionScenarios();
		zipScenarios();
		zipSaveScenarios();
		fileScenarios();
		asyncScenarios();
		riskyScenarios();
		return list;
	}

	function digestScenarios():Void
	{
		// --- Digest

		add("digest-constants", function()
		{
			log("MD5=" + quote(Digest.MD5) + " SHA1=" + quote(Digest.SHA1) + " SHA256=" + quote(Digest.SHA256) + " SHA512=" + quote(Digest.SHA512));
		});

		for (algorithm in ["MD5", "SHA-1", "SHA-256", "SHA-512"])
		{
			add("digest-hash-" + algorithm, function()
			{
				for (input in [textBytes(""), textBytes("abc"), pattern(1000), pattern(200000)])
				{
					var hash = Digest.hash(algorithm, input);
					log("in=" + input.length + " out=" + hex(hash) + " position=" + hash.position + " input.position=" + input.position);
				}
			});
		}

		add("digest-names", function()
		{
			for (name in ["sha-256", "SHA256", "Sha-1", "SHA-384", "SHA-224", "md5", "", null])
			{
				call("new " + quote(name), function()
				{
					var d = new Digest(name);
					d.writeUTFBytes("abc");
					return hex(d.digest());
				});
			}
			call("hash " + quote("SHA-384"), function() return hex(Digest.hash("SHA-384", textBytes("abc"))));
			call("hash null data", function() return hex(Digest.hash("SHA-1", null)));
		});

		add("digest-incremental", function()
		{
			var d = new Digest(Digest.SHA256);
			log("empty " + hex(d.digest()));
			d.writeUTFBytes("ab");
			d.writeUTFBytes("c");
			log("abc " + hex(d.digest()));
			log("again " + hex(d.digest()));
			d.writeUTFBytes("d");
			log("then d " + hex(d.digest()));
			d.reset();
			log("reset " + hex(d.digest()));
			d.writeUTFBytes("abc");
			log("abc after reset " + hex(d.digest()));
		});

		add("digest-write-types", function()
		{
			var writes:Array<{name:String, f:Digest->Void}> = [
				{name: "writeBoolean(true)", f: function(d) d.writeBoolean(true)},
				{name: "writeByte(300)", f: function(d) d.writeByte(300)},
				{name: "writeByte(-1)", f: function(d) d.writeByte(-1)},
				{name: "writeShort(0x12345)", f: function(d) d.writeShort(0x12345)},
				{name: "writeInt(-2)", f: function(d) d.writeInt(-2)},
				{name: "writeUnsignedInt(0xFFFFFFFE)", f: function(d) d.writeUnsignedInt(0xFFFFFFFE)},
				{name: "writeFloat(1.5)", f: function(d) d.writeFloat(1.5)},
				{name: "writeDouble(-0.1)", f: function(d) d.writeDouble(-0.1)},
				{name: "writeUTF(été)", f: function(d) d.writeUTF("été")},
				{name: "writeUTFBytes(été)", f: function(d) d.writeUTFBytes("été")},
				{name: "writeMultiByte(été, iso-8859-1)", f: function(d) d.writeMultiByte("été", "iso-8859-1")},
				{name: "writeMultiByte(été, utf-8)", f: function(d) d.writeMultiByte("été", "utf-8")},
				{name: "writeBytes(0..9, 2, 3)", f: function(d) d.writeBytes(pattern(10), 2, 3)},
				{name: "writeBytes(0..9, 7)", f: function(d) d.writeBytes(pattern(10), 7)},
				{name: "writeBytes(0..9, 10)", f: function(d) d.writeBytes(pattern(10), 10)},
				{name: "writeBytes(0..9, 11)", f: function(d) d.writeBytes(pattern(10), 11)},
				{name: "writeBytes(0..9, 5, 6)", f: function(d) d.writeBytes(pattern(10), 5, 6)},
				{name: "writeBytes(null)", f: function(d) d.writeBytes(null)},
				{name: "writeUTF(null)", f: function(d) d.writeUTF(null)},
				{name: "writeUTFBytes(null)", f: function(d) d.writeUTFBytes(null)},
			];
			for (w in writes)
			{
				call(w.name, function()
				{
					var d = new Digest(Digest.SHA1);
					w.f(d);
					return hex(d.digest());
				});
			}
		});

		add("digest-endian", function()
		{
			var d = new Digest(Digest.SHA1);
			log("endian=" + endianName(d.endian) + " objectEncoding=" + d.objectEncoding);
			d.endian = LITTLE_ENDIAN;
			d.writeInt(1);
			d.writeDouble(2.5);
			log("little " + hex(d.digest()) + " endian=" + endianName(d.endian));
			call("objectEncoding=0", function()
			{
				d.objectEncoding = 0;
				return Std.string(d.objectEncoding);
			});
		});

		add("digest-object", function()
		{
			for (encoding in [3, 0])
			{
				for (value in ([1, "x", true, null, [1, 2]] : Array<Dynamic>))
				{
					call("objectEncoding=" + encoding + " writeObject(" + Std.string(value) + ")", function()
					{
						var d = new Digest(Digest.SHA1);
						d.objectEncoding = encoding;
						d.writeObject(value);
						return hex(d.digest());
					});
				}
			}
		});
	}

	function encryptionScenarios():Void
	{
		// --- Encryption

		add("encryption-new", function()
		{
			call("new Encryption()", function() return describeValue(new Encryption()));
		});

		add("encryption-sizes", function()
		{
			for (n in [0, 1, 15, 16, 17, 32, 33])
			{
				call("key16 data=" + n, function() return full(Encryption.encrypt(pattern(n), pattern(16, 1), pattern(16, 101))));
			}
			call("key16 data=48", function() return full(Encryption.encrypt(pattern(48), pattern(16, 1), pattern(16, 101))));
			call("key24 data=16", function() return full(Encryption.encrypt(pattern(16), pattern(24, 1), pattern(16, 101))));
			call("key32 data=16", function() return full(Encryption.encrypt(pattern(16), pattern(32, 1), pattern(16, 101))));
			call("key32 data=48", function() return full(Encryption.encrypt(pattern(48), pattern(32, 1), pattern(16, 101))));
			call("key32 data=1024", function() return full(Encryption.encrypt(pattern(1024), pattern(32, 1), pattern(16, 101))));
		});

		add("encryption-bad-arguments", function()
		{
			for (k in [0, 8, 15, 17, 31, 33, 64])
			{
				call("key" + k, function() return full(Encryption.encrypt(pattern(5), pattern(k, 1), pattern(16, 101))));
			}
			for (v in [0, 8, 15, 17, 32])
			{
				call("iv" + v, function() return full(Encryption.encrypt(pattern(5), pattern(16, 1), pattern(v, 101))));
			}
			call("data 5 key 8 iv 8", function() return full(Encryption.encrypt(pattern(5), pattern(8, 1), pattern(8, 101))));
			call("data 5 key 16 iv 8", function() return full(Encryption.encrypt(pattern(5), pattern(16, 1), pattern(8, 101))));
			call("data null key 8", function() return full(Encryption.encrypt(null, pattern(8, 1), pattern(16, 101))));
			call("data 16 key null iv null", function() return full(Encryption.encrypt(pattern(16), null, null)));
			call("data null", function() return full(Encryption.encrypt(null, pattern(16, 1), pattern(16, 101))));
			call("key null", function() return full(Encryption.encrypt(pattern(5), null, pattern(16, 101))));
			call("iv null", function() return full(Encryption.encrypt(pattern(5), pattern(16, 1), null)));
			call("decrypt data null", function() return full(Encryption.decrypt(null, pattern(16, 1), pattern(16, 101))));
			call("decrypt key8", function() return full(Encryption.decrypt(pattern(16), pattern(8, 1), pattern(16, 101))));
			call("decrypt iv8", function() return full(Encryption.decrypt(pattern(16), pattern(16, 1), pattern(8, 101))));
		});

		add("encryption-positions", function()
		{
			var data = pattern(32);
			data.position = 7;
			var key = pattern(16, 1);
			key.position = 3;
			var iv = pattern(16, 101);
			iv.position = 9;
			var out = Encryption.encrypt(data, key, iv);
			log("out=" + full(out) + " out.position=" + out.position + " data.position=" + data.position + " key.position=" + key.position
				+ " iv.position=" + iv.position);
		});

		add("encryption-decrypt", function()
		{
			for (n in [0, 1, 16, 48])
			{
				call("roundtrip data=" + n, function()
				{
					var out = Encryption.decrypt(Encryption.encrypt(pattern(n), pattern(32, 1), pattern(16, 101)), pattern(32, 1), pattern(16, 101));
					return full(out) + " position=" + out.position;
				});
			}
			var sealed = Encryption.encrypt(pattern(32), pattern(16, 1), pattern(16, 101));
			call("wrong key", function() return full(Encryption.decrypt(sealed, pattern(16, 2), pattern(16, 101))));
			call("wrong iv", function() return full(Encryption.decrypt(sealed, pattern(16, 1), pattern(16, 102))));
			call("empty", function() return full(Encryption.decrypt(new ByteArray(), pattern(16, 1), pattern(16, 101))));
			call("length 15", function() return full(Encryption.decrypt(pattern(15), pattern(16, 1), pattern(16, 101))));
			call("length 17", function() return full(Encryption.decrypt(pattern(17), pattern(16, 1), pattern(16, 101))));
			call("garbage 16", function() return full(Encryption.decrypt(pattern(16), pattern(16, 1), pattern(16, 101))));
			call("garbage 32", function() return full(Encryption.decrypt(pattern(32), pattern(16, 1), pattern(16, 101))));
		});

		add("encryption-random", function()
		{
			for (n in [0, 1, 16, 1000, 65536, 1048576])
			{
				call("getRandomBytes(" + n + ")", function()
				{
					var a = Encryption.getRandomBytes(n);
					var b = Encryption.getRandomBytes(n);
					// Two draws are compared from 16 bytes: one byte comes out the same once in 256
					var same = a.length == b.length;
					if (same) for (i in 0...a.length) if (a[i] != b[i]) { same = false; break; }
					return "length=" + a.length + " position=" + a.position + (n >= 16 ? " twiceSame=" + same : "");
				});
			}
			call("getRandomBytes(-1)", function() return "length=" + Encryption.getRandomBytes(cast -1).length);
		});
	}

	function zipScenarios():Void
	{
		// --- ZipArchive from bytes

		add("zip-load", function()
		{
			var data = fromHex(REFERENCE_ZIP);
			var archive = ZipArchive.loadFromByteArray(data);
			log("data.position=" + data.position);
			describeArchive(archive);
		});

		add("zip-load-position", function()
		{
			var data = fromHex(REFERENCE_ZIP);
			data.position = 10;
			call("position 10", function() return "entries=" + ZipArchive.loadFromByteArray(data).entries.length + " position=" + data.position);
			var prefixed = new ByteArray();
			prefixed.writeUTFBytes("junk");
			prefixed.writeBytes(fromHex(REFERENCE_ZIP));
			prefixed.position = 0;
			call("junk before", function() return "entries=" + ZipArchive.loadFromByteArray(prefixed).entries.length);
			prefixed.position = 4;
			call("junk before, position 4", function() return "entries=" + ZipArchive.loadFromByteArray(prefixed).entries.length);
		});

		add("zip-load-variants", function()
		{
			for (zip in [["flags", FLAGS_ZIP], ["cp437", CP437_ZIP], ["descriptor", DESCRIPTOR_ZIP], ["attrs", ATTRS_ZIP], ["noflag", NOFLAG_ZIP]])
			{
				call(zip[0], function()
				{
					describeArchive(ZipArchive.loadFromByteArray(fromHex(zip[1])));
					return "ok";
				});
			}
		});

		add("zip-find-remove", function()
		{
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			var entries = archive.entries;
			log("find stored.bin same as entries[1]=" + (archive.findEntry("stored.bin") == entries[1]) + " twice same="
				+ (archive.findEntry("stored.bin") == archive.findEntry("stored.bin")));
			log("entries twice same vector=" + (archive.entries == entries) + " same entry=" + (archive.entries[0] == entries[0]));
			for (name in ["missing", "STORED.BIN", "folder", "folder/", "/stored.bin", "folder\\café.txt", "folder/café.txt", ""])
			{
				call("find " + quote(name), function()
				{
					var e = archive.findEntry(name);
					return e == null ? "null" : quote(e.name);
				});
			}
			call("remove folder/", function() return Std.string(archive.removeEntry("folder/")));
			call("remove folder/ again", function() return Std.string(archive.removeEntry("folder/")));
			call("remove STORED.BIN", function() return Std.string(archive.removeEntry("STORED.BIN")));
			log("after removes entries=" + archive.entries.length + " old vector=" + entries.length + " names=" + names(archive));
		});

		add("zip-entries-vector", function()
		{
			var archive = new ZipArchive();
			log("new entries=" + archive.entries.length + " fixed=" + archive.entries.fixed);
			call("push", function()
			{
				archive.entries.push(new ZipEntry("pushed.txt"));
				return "entries=" + archive.entries.length;
			});
			var loaded = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			call("splice", function()
			{
				loaded.entries.splice(0, 1);
				return "entries=" + loaded.entries.length;
			});
			call("rename through entries", function()
			{
				loaded.entries[0].name = "renamed.txt";
				return names(loaded);
			});
		});

		add("zip-entry-new", function()
		{
			var e = new ZipEntry("a.txt");
			log("name=" + quote(e.name) + " compress=" + e.compress + " flags=" + flags(e.flags) + " data=" + safe(function() return hex(e.data)));
			log("modified " + describeNow(e.modified));
			var stored = new ZipEntry("b.txt", false);
			log("compress false: compress=" + stored.compress);
			for (name in ["", null, "dir/", "a\\b.txt", "/abs.txt", "../up.txt", "été.txt"])
			{
				call("new " + quote(name), function()
				{
					var x = new ZipEntry(name);
					return "name=" + safe(function() return x.name);
				});
			}
			log("constants FILE=" + flags(ZipEntry.FILE) + " DIRECTORY=" + flags(ZipEntry.DIRECTORY) + " LINK=" + flags(ZipEntry.LINK)
				+ " OWNER_READ=" + flags(ZipEntry.OWNER_READ) + " OTHER_EXECUTE=" + flags(ZipEntry.OTHER_EXECUTE));
		});

		add("zip-entry-set", function()
		{
			var e = new ZipEntry("a.txt");
			var data = textBytes("hello");
			data.position = 2;
			e.data = data;
			log("data same=" + (e.data == data) + " data=" + hex(e.data) + " position=" + e.data.position + " source position=" + data.position);
			data.writeUTFBytes("XY");
			log("after writing to the source: " + hex(e.data));
			call("data = null", function()
			{
				e.data = null;
				return safe(function() return hex(e.data));
			});
			call("flags = 0", function()
			{
				e.flags = 0;
				return flags(e.flags);
			});
			call("flags = DIRECTORY|0x1ED0000", function()
			{
				e.flags = ZipEntry.DIRECTORY | 0x1ED0000;
				return flags(e.flags);
			});
			call("flags = 0xFFFFFFFF", function()
			{
				e.flags = 0xFFFFFFFF;
				return flags(e.flags);
			});
			call("modified = 2020-01-02 03:04:05.678", function()
			{
				e.modified = new Date(2020, 0, 2, 3, 4, 5);
				return describeDate(e.modified);
			});
			call("modified = 1970", function()
			{
				e.modified = new Date(1970, 0, 1, 0, 0, 0);
				return describeDate(e.modified);
			});
			call("modified = 2150", function()
			{
				e.modified = new Date(2150, 0, 1, 0, 0, 0);
				return describeDate(e.modified);
			});
			call("modified = null", function()
			{
				e.modified = null;
				return safe(function() return describeDate(e.modified));
			});
			var m = new Date(2021, 5, 6, 7, 8, 9);
			e.modified = m;
			log("modified same object=" + (e.modified == m));
			call("name = null", function()
			{
				e.name = null;
				return safe(function() return e.name);
			});
		});

		add("zip-entry-clone", function()
		{
			var e = new ZipEntry("a.txt", false);
			e.data = textBytes("hello");
			e.flags = ZipEntry.FILE | ZipEntry.OWNER_READ;
			e.modified = new Date(2020, 0, 2, 3, 4, 6);
			var c = e.clone();
			log("clone=" + describeValue(c));
			var blank = new ZipEntry("blank.txt");
			log("clone of a new entry=" + describeValue(blank.clone()));
			if (c == null) return;
			log("name=" + quote(c.name) + " compress=" + c.compress + " flags=" + flags(c.flags) + " modified=" + describeDate(c.modified)
				+ " data=" + hex(c.data) + " same data=" + (c.data == e.data));
			e.data.position = e.data.length;
			e.data.writeUTFBytes("!");
			log("after writing to the original's data: clone=" + hex(c.data));
			var loaded = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP)).entries[0].clone();
			log("clone of a loaded entry: " + describeEntry(loaded));
		});

		add("zip-loaded-entry-data", function()
		{
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			var e = archive.entries[0];
			var a = e.data;
			log("twice same=" + (e.data == a) + " position=" + a.position);
			a.position = a.length;
			a.writeUTFBytes("!");
			log("after writing to it: " + hex(e.data));
			e.compress = false;
			log("compress false: " + describeEntry(e));
		});
	}

	function zipSaveScenarios():Void
	{
		add("zip-save-loaded", function()
		{
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			var out = new ByteArray();
			var n = archive.saveToByteArray(out);
			log("returned=" + n + " length=" + out.length + " position=" + out.position);
			dump(out);
			describeArchive(ZipArchive.loadFromByteArray(out), false);
		});

		add("zip-save-new", function()
		{
			var archive = new ZipArchive();
			var entries = archive.entries;
			var date = new Date(2020, 0, 2, 3, 4, 6);
			var a = new ZipEntry("deflated.txt");
			a.data = textBytes(repeat("hello ", 20));
			a.modified = date;
			var b = new ZipEntry("stored.txt", false);
			b.data = textBytes("stored");
			b.modified = date;
			var c = new ZipEntry("dir/", false);
			c.flags = ZipEntry.DIRECTORY | 0x1ED0000;
			c.modified = date;
			var d = new ZipEntry("été.txt");
			d.data = textBytes("x");
			d.modified = new Date(2020, 0, 2, 3, 4, 7);
			var nodata = new ZipEntry("nodata.txt", false);
			nodata.modified = date;
			for (e in [a, b, c, d, nodata]) entries.push(e);
			var out = new ByteArray();
			call("save", function() return "returned=" + archive.saveToByteArray(out) + " length=" + out.length + " position=" + out.position);
			dump(out);
		});

		add("zip-save-empty-deflated", function()
		{
			// A deflated entry without data: a folder made with compress, an empty file
			var archive = new ZipArchive();
			for (name in ["dir/", "empty.txt"])
			{
				var e = new ZipEntry(name);
				e.modified = new Date(2020, 0, 2, 3, 4, 6);
				archive.entries.push(e);
			}
			var out = new ByteArray();
			archive.saveToByteArray(out);
			dump(out);
		});

		add("zip-save-no-date", function()
		{
			// A new entry has no modification date: what is written for it
			var archive = new ZipArchive();
			var e = new ZipEntry("x.txt", false);
			e.data = textBytes("x");
			archive.entries.push(e);
			var out = new ByteArray();
			archive.saveToByteArray(out);
			out.endian = LITTLE_ENDIAN;
			out.position = 10;
			var time = out.readUnsignedShort(), date = out.readUnsignedShort();
			if (date == 0 || ((date >> 5) & 15) == 0)
			{
				log("written time=" + StringTools.hex(time, 4) + " date=" + StringTools.hex(date, 4) + " modified after="
					+ describeNow(ZipArchive.loadFromByteArray(out).entries[0].modified));
				return;
			}
			var written = new Date((date >> 9) + 1980, ((date >> 5) & 15) - 1, date & 31, time >> 11, (time >> 5) & 63, (time & 31) * 2).getTime();
			var now = Date.now().getTime();
			var offset = Math.round((now - written) / 60000);
			log("written " + (Math.abs(offset) <= 2 ? "now in local time" : "the UTC offset before now (" + Math.round(offset / 60) + " h)") + " modified after="
				+ describeNow(ZipArchive.loadFromByteArray(out).entries[0].modified));
		});

		add("zip-save-time", function()
		{
			// AIR reads a DOS time as local time and writes it in UTC: what was written, and what comes back
			var archive = new ZipArchive();
			for (date in [new Date(2020, 0, 2, 3, 4, 6), new Date(2025, 6, 7, 8, 9, 11), new Date(2020, 0, 1, 0, 30, 0)])
			{
				var e = new ZipEntry("t" + archive.entries.length, false);
				e.data = textBytes("t");
				e.modified = date;
				archive.entries.push(e);
			}
			var out = new ByteArray();
			archive.saveToByteArray(out);
			dumpTimes(out);
			for (e in ZipArchive.loadFromByteArray(out).entries) log("read back " + describeDate(e.modified));
		});

		add("zip-save-into", function()
		{
			var archive = new ZipArchive();
			var e = new ZipEntry("a.txt", false);
			e.data = textBytes("abc");
			e.modified = new Date(2020, 0, 2, 3, 4, 6);
			archive.entries.push(e);
			var out = textBytes("0123456789");
			out.position = 4;
			call("into a ByteArray at 4 of 10", function()
				return "returned=" + archive.saveToByteArray(out) + " length=" + out.length + " position=" + out.position + " head=" + hex(slice(out, 0, 8)));
			dump(slice(out, 4, out.length - 4));
		});

		add("zip-compression", function()
		{
			// Whether a deflated entry comes out byte for byte as zlib's
			for (text in ["a", repeat("abcdefgh", 100), patternText(3000)])
			{
				var archive = new ZipArchive();
				var e = new ZipEntry("x");
				e.data = textBytes(text);
				e.modified = new Date(2020, 0, 2, 3, 4, 6);
				archive.entries.push(e);
				var out = new ByteArray();
				archive.saveToByteArray(out);
				log("text=" + text.length);
				dump(out);
			}
		});
	}

	function fileScenarios():Void
	{
		// --- Files

		addFiles("zip-files-setup", function()
		{
			#if (air || sys)
			temp = File.createTempDirectory();
			var source = temp.resolvePath("source");
			source.createDirectory();
			write(source.resolvePath("a.txt"), "hello hello hello");
			source.resolvePath("sub").createDirectory();
			write(source.resolvePath("sub/b.bin"), "bbb");
			source.resolvePath("sub/deeper").createDirectory();
			write(source.resolvePath("sub/deeper/c.txt"), "");
			source.resolvePath("emptydir").createDirectory();
			write(source.resolvePath("été.txt"), "é");
			log("ok");
			#end
		});

		addFiles("zip-create-from-folder", function()
		{
			#if (air || sys)
			var source = temp.resolvePath("source");
			for (args in [[true, true, false], [false, true, false], [true, false, false], [true, true, true], [false, true, true]])
			{
				call("recurse=" + args[0] + " compress=" + args[1] + " includeFolderEntries=" + args[2], function()
				{
					var archive = ZipArchive.createFromFolder(source, args[0], args[1], args[2]);
					var parts = [];
					for (e in archive.entries)
					{
						parts.push(quote(e.name) + " compress=" + e.compress + " type=" + flags(e.flags & 0xF0000000) + " data="
							+ safe(function() return e.data == null ? "null" : Std.string(e.data.length)) + " modifiedMatches="
							+ modifiedMatches(e, source.resolvePath(e.name)));
					}
					return parts.join(", ");
				});
			}
			call("a file", function() return describeArchiveShort(ZipArchive.createFromFolder(source.resolvePath("a.txt"))));
			call("missing", function() return describeArchiveShort(ZipArchive.createFromFolder(source.resolvePath("missing"))));
			#end
		});

		addFiles("zip-entry-from-file", function()
		{
			#if (air || sys)
			var source = temp.resolvePath("source");
			for (path in ["a.txt", "sub/b.bin", "sub", "missing", "été.txt"])
			{
				call(path, function()
				{
					var e = ZipEntry.createFromFile(source.resolvePath(path), true);
					return e == null ? "null" : describeEntry(e, true) + " modifiedMatches=" + modifiedMatches(e, source.resolvePath(path));
				});
			}
			call("compress false", function() return "compress=" + ZipEntry.createFromFile(source.resolvePath("a.txt"), false).compress);
			#end
		});

		addFiles("zip-save-load-file", function()
		{
			#if (air || sys)
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			var file = temp.resolvePath("saved.zip");
			call("save", function() return "returned=" + archive.save(file) + " size=" + file.size);
			call("load", function()
			{
				describeArchive(ZipArchive.load(file), false);
				return "ok";
			});
			call("save into a missing folder", function() return "returned=" + archive.save(temp.resolvePath("nofolder/x.zip")));
			call("save to a folder", function() return "returned=" + archive.save(temp.resolvePath("source")));
			call("load missing", function() return describeArchiveShort(ZipArchive.load(temp.resolvePath("missing.zip"))));
			call("load a folder", function() return describeArchiveShort(ZipArchive.load(temp.resolvePath("source"))));
			#end
		});

		addFiles("zip-extract", function()
		{
			#if (air || sys)
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			archive.removeEntry("folder/café.txt");
			call("into a missing folder", function() return "returned=" + archive.extractFiles(temp.resolvePath("extract-missing")) + " "
				+ listing(temp.resolvePath("extract-missing")));
			var target = temp.resolvePath("extracted");
			target.createDirectory();
			call("into a folder", function() return "returned=" + archive.extractFiles(target) + " " + listing(target));
			call("modified", function()
			{
				var parts = [];
				for (e in archive.entries) parts.push(quote(e.name) + " " + modifiedMatches(e, target.resolvePath(e.name)));
				return parts.join(", ");
			});
			write(target.resolvePath("stored.bin"), "old");
			write(target.resolvePath("other.txt"), "other");
			call("again, over the files", function() return "returned=" + archive.extractFiles(target) + " " + listing(target));
			call("onto a file", function() return "returned=" + archive.extractFiles(target.resolvePath("other.txt")));
			var flagged = ZipArchive.loadFromByteArray(fromHex(FLAGS_ZIP));
			flagged.removeEntry("win\\path.txt");
			var flaggedTarget = temp.resolvePath("flagged");
			flaggedTarget.createDirectory();
			call("each kind of entry", function() return "returned=" + flagged.extractFiles(flaggedTarget) + " " + listing(flaggedTarget));
			#end
		});

		addFiles("zip-extract-unsafe-names", function()
		{
			#if (air || sys)
			var unsafe = new ZipArchive();
			for (name in ["../escaped.txt", "a/../../escaped2.txt", "ok/../inside.txt", "./dot.txt"])
			{
				var e = new ZipEntry(name, false);
				e.data = textBytes(name);
				unsafe.entries.push(e);
			}
			var jail = temp.resolvePath("jail/inner");
			jail.createDirectory();
			call("names that leave the folder", function()
				return "returned=" + unsafe.extractFiles(jail) + " " + listing(temp.resolvePath("jail")) + " escaped2 outside="
					+ temp.resolvePath("escaped2.txt").exists);
			#end
		});

		addFiles("zip-extract-non-ascii", function()
		{
			#if (air || sys)
			var archive = new ZipArchive();
			var e = new ZipEntry("été.txt", false);
			e.data = textBytes("é");
			archive.entries.push(e);
			var target = temp.resolvePath("non-ascii");
			target.createDirectory();
			call("été.txt", function() return "returned=" + archive.extractFiles(target) + " " + listing(target));
			#end
		});
	}

	function asyncScenarios():Void
	{
		addAsync("zip-add-files-async", function(done)
		{
			#if (air || sys)
			var archive = new ZipArchive();
			var existing = new ZipEntry("existing.txt");
			existing.data = textBytes("x");
			archive.entries.push(existing);
			listen(archive, function()
			{
				log("entries " + names(archive));
				done();
			});
			call("addFilesAsync", function()
			{
				archive.addFilesAsync(temp.resolvePath("source"), true, true, true);
				return "entries=" + archive.entries.length;
			});
			#end
		});

		addAsync("zip-add-files-async-flat", function(done)
		{
			#if (air || sys)
			var archive = new ZipArchive();
			listen(archive, function()
			{
				log("entries " + names(archive));
				done();
			});
			call("addFilesAsync", function()
			{
				archive.addFilesAsync(temp.resolvePath("source"), false, false, false);
				return "entries=" + archive.entries.length;
			});
			#end
		});

		addAsync("zip-add-files-async-missing", function(done)
		{
			#if (air || sys)
			var archive = new ZipArchive();
			listen(archive, function()
			{
				log("entries " + names(archive));
				done();
			});
			call("addFilesAsync", function()
			{
				archive.addFilesAsync(temp.resolvePath("missing"));
				return "entries=" + archive.entries.length;
			});
			#end
		});

		addAsync("zip-extract-files-async", function(done)
		{
			#if (air || sys)
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			archive.removeEntry("folder/café.txt");
			var target = temp.resolvePath("extracted-async");
			target.createDirectory();
			listen(archive, function()
			{
				log(listing(target));
				done();
			});
			call("extractFilesAsync", function()
			{
				archive.extractFilesAsync(target);
				return listing(target);
			});
			#end
		});

		addAsync("zip-extract-files-async-missing", function(done)
		{
			#if (air || sys)
			var archive = ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP));
			var target = temp.resolvePath("extracted-async-missing");
			listen(archive, function()
			{
				log(listing(target));
				done();
			});
			call("extractFilesAsync", function()
			{
				archive.extractFilesAsync(target);
				return listing(target);
			});
			#end
		});
	}

	function riskyScenarios():Void
	{
		// --- What may crash AIR, last: a crash ends the run

		addRisky("zip-load-null", null, function() call("null", function() return describeArchiveShort(ZipArchive.loadFromByteArray(null))));
		addRisky("zip-load-empty", "an empty ByteArray", function() call("empty", function() return describeArchiveShort(ZipArchive.loadFromByteArray(new ByteArray()))));
		addRisky("zip-load-garbage", null, function() call("garbage", function() return describeArchiveShort(ZipArchive.loadFromByteArray(pattern(100)))));
		addRisky("zip-load-truncated", null, function()
		{
			var truncated = fromHex(REFERENCE_ZIP);
			truncated.length = truncated.length - 30;
			call("truncated", function() return describeArchiveShort(ZipArchive.loadFromByteArray(truncated)));
		});
		addRisky("zip-load-cut", null, function()
		{
			var headerOnly = fromHex(REFERENCE_ZIP);
			headerOnly.length = 200;
			call("cut after the files", function() return describeArchiveShort(ZipArchive.loadFromByteArray(headerOnly)));
		});
		addRisky("zip-load-bad-crc", null, function()
		{
			// The CRC of deflated.txt broken, in its local header and in the central directory
			var badCrc = fromHex(REFERENCE_ZIP);
			badCrc[14] = badCrc[14] ^ 0xFF;
			badCrc[0xE5 + 16] = badCrc[0xE5 + 16] ^ 0xFF;
			call("bad crc", function()
			{
				var archive = ZipArchive.loadFromByteArray(badCrc);
				return describeArchiveShort(archive) + " data0=" + safe(function() return hex(archive.entries[0].data));
			});
		});
		addRisky("zip-load-bzip", null, function()
		{
			call("bzip2", function()
			{
				var archive = ZipArchive.loadFromByteArray(fromHex(BZIP_ZIP));
				return describeArchiveShort(archive) + " data1=" + safe(function() return hex(archive.entries[1].data));
			});
		});
		addRisky("zip-load-empty-deflated", "an entry saved deflated without data: AIR writes no deflate data for it", function()
		{
			var archive = new ZipArchive();
			var e = new ZipEntry("empty.txt");
			e.modified = new Date(2020, 0, 2, 3, 4, 6);
			archive.entries.push(e);
			var out = new ByteArray();
			archive.saveToByteArray(out);
			call("reload", function()
			{
				describeArchive(ZipArchive.loadFromByteArray(out));
				return "ok";
			});
		});
		addRisky("zip-save-empty", "saving an archive without entries", function()
		{
			var empty = new ByteArray();
			call("an empty archive", function() return "returned=" + new ZipArchive().saveToByteArray(empty) + " " + hex(empty));
		});
		addRisky("zip-files-null-folder", "createFromFolder(null)", function()
		{
			#if (air || sys)
			call("createFromFolder(null)", function() return describeArchiveShort(ZipArchive.createFromFolder(null)));
			#end
		});
		addRisky("zip-files-null-entry", "ZipEntry.createFromFile(null)", function()
		{
			#if (air || sys)
			call("createFromFile(null)", function() return describeValue(ZipEntry.createFromFile(null, true)));
			#end
		});
		addRisky("zip-files-load-null", null, function()
		{
			#if (air || sys)
			call("load(null)", function() return describeArchiveShort(ZipArchive.load(null)));
			#end
		});
		addRisky("zip-files-save-null", null, function()
		{
			#if (air || sys)
			call("save(null)", function() return "returned=" + ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP)).save(null));
			#end
		});
		addRisky("zip-files-extract-null", null, function()
		{
			#if (air || sys)
			call("extractFiles(null)", function() return "returned=" + ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP)).extractFiles(null));
			#end
		});
		addRisky("zip-files-save-empty", "saving an archive without entries", function()
		{
			#if (air || sys)
			var file = temp.resolvePath("empty.zip");
			call("save an empty archive", function() return "returned=" + new ZipArchive().save(file) + " size=" + file.size);
			#end
		});
		addRisky("zip-find-null", "findEntry(null)", function() call("find null", function() return describeValue(ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP)).findEntry(null))));
		addRisky("zip-remove-null", "removeEntry(null)", function() call("remove null", function() return Std.string(ZipArchive.loadFromByteArray(fromHex(REFERENCE_ZIP)).removeEntry(null))));
		addRisky("zip-save-null", null, function() call("into null", function() return "returned=" + new ZipArchive().saveToByteArray(null)));
	}


	// --- Helpers

	#if (air || sys)
	function listen(archive:ZipArchive, onComplete:Void->Void):Void
	{
		var progress = 0;
		archive.addEventListener("progress", function(e:openfl.events.ProgressEvent)
		{
			// The number of progress events depends on the sizes, so only the first and the totals are logged
			if (progress++ == 0) log("first progress loaded=" + e.bytesLoaded + " total=" + e.bytesTotal);
		});
		for (type in ["complete", "ioError", "error", "securityError", "cancel"])
		{
			archive.addEventListener(type, function(e:Event)
			{
				log("event " + e.type + " " + shortClass(e) + " progress events=" + (progress > 0 ? "some" : "none")
					+ (Std.isOfType(e, openfl.events.ErrorEvent) ? " text=" + quote((cast e : openfl.events.ErrorEvent).text) : ""));
				if (type == "complete" || type == "ioError" || type == "error") onComplete();
			});
		}
	}

	static function write(file:File, text:String):Void
	{
		var stream = new FileStream();
		stream.open(file, FileMode.WRITE);
		stream.writeUTFBytes(text);
		stream.close();
	}

	static function listing(folder:File):String
	{
		if (!folder.exists) return "(missing)";
		var found = [];
		function walk(dir:File, prefix:String)
		{
			var children = dir.getDirectoryListing();
			children.sort(function(a, b) return a.name < b.name ? -1 : (a.name > b.name ? 1 : 0));
			for (f in children)
			{
				if (f.isDirectory)
				{
					found.push(prefix + f.name + "/");
					walk(f, prefix + f.name + "/");
				}
				else
				{
					found.push(prefix + f.name + "(" + f.size + ")");
				}
			}
		}
		walk(folder, "");
		return "[" + found.join(" ") + "]";
	}

	static function modifiedMatches(e:ZipEntry, file:File):String
	{
		if (!file.exists) return "nofile";
		var a = e.modified.getTime(), b = file.modificationDate.getTime();
		var seconds = Math.abs(a - b) / 1000;
		return seconds < 2.5 ? "yes" : "no";
	}
	#end

	/** The entries, with their dates unless `dates` is false: AIR writes them in UTC, which zip-save-time checks. */
	function describeArchive(archive:ZipArchive, dates:Bool = true):Void
	{
		log("entries=" + archive.entries.length);
		for (e in archive.entries) log("  " + describeEntry(e, false, dates));
	}

	static function describeArchiveShort(archive:ZipArchive):String
	{
		return archive == null ? "null" : "entries=" + archive.entries.length + " " + names(archive);
	}

	static function names(archive:ZipArchive):String
	{
		return "[" + [for (e in archive.entries) quote(e.name)].join(",") + "]";
	}

	static function describeEntry(e:ZipEntry, ?fromFile:Bool, dates:Bool = true):String
	{
		return quote(e.name) + " compress=" + e.compress + " flags=" + (fromFile ? flags(e.flags & 0xF0000000) + "+perm" : flags(e.flags))
			+ (fromFile || !dates ? "" : " modified=" + safe(function() return describeDate(e.modified))) + " data="
			+ safe(function() return e.data == null ? "null" : hex(e.data) + " position=" + e.data.position);
	}

	static function describeDate(d:Date):String
	{
		if (d == null) return "null";
		return d.getFullYear() + "-" + (d.getMonth() + 1) + "-" + d.getDate() + " " + d.getHours() + ":" + d.getMinutes() + ":" + d.getSeconds();
	}

	static function describeNow(d:Date):String
	{
		if (d == null) return "null";
		var seconds = Math.abs(d.getTime() - Date.now().getTime()) / 1000;
		return seconds < 5 ? "now" : describeDate(d);
	}

	/** An endianness as AIR names it: on OpenFL's targets, Endian is a number. */
	static function endianName(e:openfl.utils.Endian):String
	{
		return e == BIG_ENDIAN ? '"bigEndian"' : (e == LITTLE_ENDIAN ? '"littleEndian"' : "other");
	}

	static function flags(v:UInt):String
	{
		return "0x" + StringTools.hex(v, 8);
	}

	/**
		A zip's records one by one, each field by name, without the DOS times, which zip-save-time
		checks apart: AIR writes them in UTC.
	**/
	function dump(b:ByteArray):Void
	{
		var position = b.position;
		var endian = b.endian;
		b.endian = LITTLE_ENDIAN;
		var i = 0, length:Int = b.length;
		while (i + 4 <= length)
		{
			b.position = i;
			var signature = b.readUnsignedInt();
			if (signature == 0x04034b50)
			{
				var version = b.readUnsignedShort(), flag = b.readUnsignedShort(), method = b.readUnsignedShort();
				b.readUnsignedInt();
				var crc = b.readUnsignedInt(), compressed = b.readUnsignedInt(), size = b.readUnsignedInt();
				var nameLength = b.readUnsignedShort(), extraLength = b.readUnsignedShort();
				var name = slice(b, i + 30, nameLength), extra = slice(b, i + 30 + nameLength, extraLength);
				var data = slice(b, i + 30 + nameLength + extraLength, compressed);
				log("local @" + i + " version=" + version + " flag=" + flag + " method=" + method + " crc=" + StringTools.hex(crc, 8) + " compressed="
					+ compressed + " size=" + size + " name=" + hex(name) + " extra=" + hex(extra) + " data=" + hex(data, 64));
				i += 30 + nameLength + extraLength + compressed;
			}
			else if (signature == 0x02014b50)
			{
				var made = b.readUnsignedShort(), version = b.readUnsignedShort(), flag = b.readUnsignedShort(), method = b.readUnsignedShort();
				b.readUnsignedInt();
				var crc = b.readUnsignedInt(), compressed = b.readUnsignedInt(), size = b.readUnsignedInt();
				var nameLength = b.readUnsignedShort(), extraLength = b.readUnsignedShort(), commentLength = b.readUnsignedShort();
				var disk = b.readUnsignedShort(), internal = b.readUnsignedShort(), external = b.readUnsignedInt(), offset = b.readUnsignedInt();
				var name = slice(b, i + 46, nameLength), extra = slice(b, i + 46 + nameLength, extraLength);
				var comment = slice(b, i + 46 + nameLength + extraLength, commentLength);
				log("central @" + i + " made=" + StringTools.hex(made, 4) + " version=" + version + " flag=" + flag + " method=" + method + " crc="
					+ StringTools.hex(crc, 8) + " compressed=" + compressed + " size=" + size + " disk=" + disk + " internal=" + internal + " external="
					+ flags(external) + " offset=" + offset + " name=" + hex(name) + " extra=" + hex(extra) + " comment=" + hex(comment));
				i += 46 + nameLength + extraLength + commentLength;
			}
			else if (signature == 0x06054b50)
			{
				var rest = slice(b, i + 4, length - i - 4);
				log("end @" + i + " " + hex(rest, 64));
				i = length;
			}
			else
			{
				log("unknown @" + i + " " + hex(slice(b, i, length - i)));
				i = length;
			}
		}
		b.endian = endian;
		b.position = position;
	}

	/** The DOS time and date of each local header, as written. */
	function dumpTimes(b:ByteArray):Void
	{
		var position = b.position;
		var endian = b.endian;
		b.endian = LITTLE_ENDIAN;
		var i = 0, length:Int = b.length;
		while (i + 30 <= length)
		{
			b.position = i;
			if (b.readUnsignedInt() != 0x04034b50) break;
			b.position = i + 10;
			var time = b.readUnsignedShort(), date = b.readUnsignedShort();
			b.position = i + 18;
			var compressed = b.readUnsignedInt();
			b.position = i + 26;
			var nameLength = b.readUnsignedShort(), extraLength = b.readUnsignedShort();
			log("written " + ((date >> 9) + 1980) + "-" + ((date >> 5) & 15) + "-" + (date & 31) + " " + (time >> 11) + ":" + ((time >> 5) & 63) + ":"
				+ ((time & 31) * 2));
			i += 30 + nameLength + extraLength + compressed;
		}
		b.endian = endian;
		b.position = position;
	}

	static function slice(b:ByteArray, offset:Int, length:Int):ByteArray
	{
		var out = new ByteArray();
		var available:Int = b.length;
		if (length > available - offset) length = available - offset;
		if (length > 0) out.writeBytes(b, offset, length);
		out.position = 0;
		return out;
	}

	function call(what:String, f:Void->Dynamic):Void
	{
		try
		{
			var v = f();
			log(what + " -> " + (v == null ? "null" : Std.string(v)));
		}
		catch (e:Dynamic)
		{
			log(what + " throws " + describeError(e));
		}
	}

	function log(text:String):Void
	{
		line(current, text);
	}

	static function safe(f:Void->Dynamic):String
	{
		try
		{
			var v = f();
			return v == null ? "null" : Std.string(v);
		}
		catch (e:Dynamic)
		{
			return "throws(" + describeError(e) + ")";
		}
	}

	static function describeError(e:Dynamic):String
	{
		#if flash
		if (Std.isOfType(e, flash.errors.Error))
		{
			var err:flash.errors.Error = e;
			return shortClass(e) + " errorID=" + err.errorID + " message=" + quote(err.message);
		}
		#else
		if (Std.isOfType(e, openfl.errors.Error))
		{
			var err:openfl.errors.Error = e;
			return shortClass(e) + " errorID=" + err.errorID + " message=" + quote(err.message);
		}
		#end
		return shortClass(e) + " " + quote(Std.string(e));
	}

	static function describeValue(v:Dynamic):String
	{
		if (v == null) return "null";
		return shortClass(v);
	}

	/** Bytes as hex: all of them up to `limit`, then the length and an Adler-32 of the rest. */
	static function hex(b:ByteArray, limit:Int = 40):String
	{
		if (b == null) return "null";
		var position = b.position;
		var s = new StringBuf();
		var adler = 1, sum = 0, length:Int = b.length;
		for (i in 0...length)
		{
			var v = b[i];
			if (i < limit) s.add(StringTools.hex(v, 2).toLowerCase());
			adler = (adler + v) % 65521;
			sum = (sum + adler) % 65521;
		}
		b.position = position;
		return length > limit ? "len=" + b.length + " " + s.toString() + "… adler=" + StringTools.hex((sum << 16) | adler, 8).toLowerCase() : s.toString();
	}

	static function full(b:ByteArray):String
	{
		return b == null ? "null" : "len=" + b.length + " " + hex(b, 64);
	}

	static function shortClass(v:Dynamic):String
	{
		var c = Type.getClass(v);
		if (c == null) return Std.string(Type.typeof(v));
		var n = Type.getClassName(c);
		return n.substr(n.lastIndexOf(".") + 1);
	}

	static function quote(s:String):String
	{
		if (s == null) return "null";
		if (s.length > 120) s = s.substr(0, 120) + "…(" + s.length + ")";
		return '"' + StringTools.replace(StringTools.replace(s, "\n", "\\n"), '"', '\\"') + '"';
	}

	static function pattern(n:Int, start:Int = 0):ByteArray
	{
		var b = new ByteArray();
		for (i in 0...n) b.writeByte((start + i) % 251);
		b.position = 0;
		return b;
	}

	static function patternText(n:Int):String
	{
		var s = new StringBuf();
		// Small enough numbers for JavaScript, where a product is a double
		var x = 7;
		for (i in 0...n)
		{
			x = (x * 75 + 74) % 65537;
			s.addChar(97 + x % 26);
		}
		return s.toString();
	}

	static function fromHex(s:String):ByteArray
	{
		var b = new ByteArray();
		var i = 0;
		while (i < s.length)
		{
			b.writeByte(Std.parseInt("0x" + s.substr(i, 2)));
			i += 2;
		}
		b.position = 0;
		return b;
	}

	static function textBytes(s:String):ByteArray
	{
		var b = new ByteArray();
		b.writeUTFBytes(s);
		b.position = 0;
		return b;
	}

	static function repeat(s:String, n:Int):String
	{
		var b = new StringBuf();
		for (i in 0...n) b.add(s);
		return b.toString();
	}

	static function line(name:String, text:String):Void
	{
		var l = "CLI|" + name + "|" + text;
		#if flash
		flash.Lib.trace(l);
		#elseif js
		js.Browser.console.log(l);
		#else
		Sys.println(l);
		#end
	}

	function quit():Void
	{
		#if air
		flash.desktop.NativeApplication.nativeApplication.exit(0);
		#elseif sys
		Sys.exit(0);
		#end
	}
}
