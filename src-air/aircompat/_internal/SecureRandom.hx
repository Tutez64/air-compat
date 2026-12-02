package aircompat._internal;

import haxe.io.Bytes;

/**
	Bytes from the system's cryptographically secure generator: crypto.getRandomValues in a
	browser, /dev/urandom on Linux and macOS, BCryptGenRandom on Windows (C++ only).
**/
#if (cpp && windows)
@:cppFileCode('#include <windows.h>\n#include <bcrypt.h>\n#pragma comment(lib, "bcrypt.lib")')
#end
@:noCompletion class SecureRandom
{
	public static function bytes(size:Int):Bytes
	{
		var out = Bytes.alloc(size);
		if (size == 0) return out;
		#if js
		var crypto:Dynamic = js.Syntax.code("(typeof globalThis !== 'undefined' ? globalThis : window).crypto");
		var view = new js.lib.Uint8Array(out.getData());
		var offset = 0;
		// getRandomValues fills at most 65536 bytes at a time
		while (offset < size)
		{
			var length = size - offset > 65536 ? 65536 : size - offset;
			crypto.getRandomValues(view.subarray(offset, offset + length));
			offset += length;
		}
		#elseif (cpp && windows)
		var data = out.getData();
		var status:Int = untyped __cpp__("(int)BCryptGenRandom(NULL, (PUCHAR)&{0}[0], (ULONG){1}, BCRYPT_USE_SYSTEM_PREFERRED_RNG)", data, size);
		if (status != 0) throw new openfl.errors.IllegalOperationError("air-compat: BCryptGenRandom failed (" + status + ")");
		#elseif sys
		if (!sys.FileSystem.exists("/dev/urandom"))
		{
			throw new openfl.errors.IllegalOperationError("air-compat: no secure random source on this target (needs /dev/urandom, or C++ on Windows)");
		}
		var input = sys.io.File.read("/dev/urandom", true);
		input.readFullBytes(out, 0, size);
		input.close();
		#else
		throw new openfl.errors.IllegalOperationError("air-compat: no secure random source on this target");
		#end
		return out;
	}
}
